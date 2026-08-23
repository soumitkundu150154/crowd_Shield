"""
CrowdShield Backend — venue control-room API
----------------------------------------------
Responsibilities:
1. Store venue configuration (uploaded map image + plotted cameras)
2. Accept an uploaded "simulated feed" video per camera (stand-in for a
   real RTSP/live camera source, per the current project phase)
3. Run the perception + analytics + risk pipeline on each camera's video,
   looping it to simulate a continuous live feed
4. Broadcast per-camera results (annotated frame, count, risk, bottlenecks,
   reverse-flow flags, recommendations) to the dashboard over WebSocket

Run with:
    uvicorn main:app --host 0.0.0.0 --port 8000 --reload

See ../README.md for what's implemented vs. still stubbed.
"""

import asyncio
import base64
import json
import os
import threading
import time
import uuid
from collections import deque
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

import cv2
import numpy as np
from fastapi import FastAPI, File, Form, HTTPException, UploadFile, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel
from ultralytics import YOLO

from csrnet_model import load_csrnet, csrnet_density
from announcement_service import generate_announcement
from chat_service import chat_with_copilot
from env_loader import get_groq_api_key, get_groq_model

app = FastAPI(title="CrowdShield Control Room API")

# The Flutter desktop app talks to this API from a different origin during
# dev, so keep CORS open. Tighten this before any real deployment.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

BASE_DIR = Path(__file__).parent
STORAGE_DIR = BASE_DIR / "storage"
VIDEOS_DIR = STORAGE_DIR / "videos"
INCIDENT_PHOTOS_DIR = STORAGE_DIR / "incident_photos"
STORAGE_DIR.mkdir(exist_ok=True)
VIDEOS_DIR.mkdir(exist_ok=True)
INCIDENT_PHOTOS_DIR.mkdir(exist_ok=True)
VENUE_STATE_FILE = STORAGE_DIR / "venue.json"
INCIDENTS_FILE = STORAGE_DIR / "incidents.json"

# ---------------------------------------------------------------------------
# Models — loaded once at startup.
# YOLOv8n's built-in .track(tracker="bytetrack.yaml") gives detection +
# ByteTrack tracking in a single call, so no separate tracking library
# is needed.
# CSRNet is optional: if no pretrained weights are found at
# CSRNET_WEIGHTS_PATH, we fall back to the YOLO person count as a density
# proxy so the whole pipeline still runs for a demo without requiring the
# weight download first. Drop a .pth there to enable real density maps.
# ---------------------------------------------------------------------------
yolo_model = YOLO("yolov8n.pt")
PERSON_CLASS_ID = 0

CSRNET_WEIGHTS_PATH = BASE_DIR / "csrnet_weights.pth"
csrnet_model, csrnet_device = load_csrnet(CSRNET_WEIGHTS_PATH)
if csrnet_model is None:
    print(f"[startup] No CSRNet weights found at {CSRNET_WEIGHTS_PATH} — "
          f"falling back to YOLO count as the density proxy. Drop a "
          f"pretrained .pth there (see README) to enable real density maps.")

# ---------------------------------------------------------------------------
# In-memory + on-disk venue state. A JSON file is enough for a single-venue
# hackathon build; swap for a real DB if this needs to support multiple
# venues/operators later.
# ---------------------------------------------------------------------------
venue_lock = threading.Lock()
venue_state = {
    "venue_id": None,
    "venue_name": None,
    "map_image_url": None,
    "_map_path": None,
    "cameras": {},  # camera_id -> {id, name, x, y, video_path, status}
}

# Live cache of latest telemetry per camera for AI Copilot grounding
latest_camera_telemetry: dict = {}


def save_state():
    with open(VENUE_STATE_FILE, "w") as f:
        json.dump(venue_state, f, indent=2)


def load_state():
    global venue_state
    if VENUE_STATE_FILE.exists():
        with open(VENUE_STATE_FILE) as f:
            venue_state = json.load(f)


load_state()

# ---------------------------------------------------------------------------
# Incident reports — submitted by the mobile citizen app, reviewed by the
# operator in the control room. Same simple JSON-file persistence as the
# venue config.
# ---------------------------------------------------------------------------
incidents_lock = threading.Lock()
incidents: list = []


def save_incidents():
    with open(INCIDENTS_FILE, "w") as f:
        json.dump(incidents, f, indent=2)


def load_incidents():
    global incidents
    if INCIDENTS_FILE.exists():
        with open(INCIDENTS_FILE) as f:
            incidents = json.load(f)


load_incidents()

# ---------------------------------------------------------------------------
# Dashboard WebSocket clients
# ---------------------------------------------------------------------------
dashboard_clients: set[WebSocket] = set()
main_loop: Optional[asyncio.AbstractEventLoop] = None


async def broadcast(payload: dict):
    dead = []
    for ws in dashboard_clients:
        try:
            await ws.send_text(json.dumps(payload))
        except Exception:
            dead.append(ws)
    for ws in dead:
        dashboard_clients.discard(ws)


def broadcast_from_thread(payload: dict):
    """Camera processing runs in background threads; hop back onto the
    asyncio loop to actually push data over the websockets."""
    if main_loop is not None:
        asyncio.run_coroutine_threadsafe(broadcast(payload), main_loop)


# ---------------------------------------------------------------------------
# Public WebSocket clients — the mobile citizen app. Deliberately SEPARATE
# from /ws/dashboard: citizens should never receive raw camera frames or
# per-cell tracking detail, only a zone's risk level and any public-facing
# announcement. Reuses the existing latest_camera_telemetry cache (already
# populated for the AI Copilot) instead of a second duplicate cache.
# ---------------------------------------------------------------------------
public_clients: set[WebSocket] = set()


async def broadcast_public(payload: dict):
    dead = []
    for ws in public_clients:
        try:
            await ws.send_text(json.dumps(payload))
        except Exception:
            dead.append(ws)
    for ws in dead:
        public_clients.discard(ws)


def broadcast_public_from_thread(payload: dict):
    if main_loop is not None:
        asyncio.run_coroutine_threadsafe(broadcast_public(payload), main_loop)


@app.websocket("/ws/public")
async def public_ws(websocket: WebSocket):
    """The mobile app connects here for live zone risk + announcements."""
    global main_loop
    main_loop = asyncio.get_event_loop()
    await websocket.accept()
    public_clients.add(websocket)
    print(f"[public] connected ({len(public_clients)} total)")
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        public_clients.discard(websocket)
        print(f"[public] disconnected ({len(public_clients)} total)")


@app.get("/public/venue")
async def get_public_venue():
    """Lightweight venue snapshot for the mobile app: the map plus each
    zone's current risk level, pulled from the same telemetry cache the
    AI Copilot uses. No frames, no track/grid detail."""
    if not venue_state["venue_id"]:
        return JSONResponse({"exists": False})

    zones = []
    for cam in venue_state["cameras"].values():
        telemetry = latest_camera_telemetry.get(cam["id"], {})
        risk = telemetry.get("risk", {"level": "LOW", "score": 0})
        zones.append({
            "id": cam["id"],
            "name": cam["name"],
            "x": cam["x"],
            "y": cam["y"],
            "risk_level": risk["level"],
            "risk_score": risk["score"],
        })

    return {
        "exists": True,
        "venue_id": venue_state["venue_id"],
        "venue_name": venue_state["venue_name"],
        "map_image_url": venue_state["map_image_url"],
        "zones": zones,
    }


# ---------------------------------------------------------------------------
# Incident reports — citizen-submitted from the mobile app, surfaced to the
# operator's control room immediately over the existing /ws/dashboard
# channel so a new report shows up without a page refresh.
# ---------------------------------------------------------------------------
@app.post("/incidents")
async def report_incident(
    category: str = Form(...),          # e.g. "stampede_risk", "medical", "lost_person", "other"
    description: str = Form(""),
    x: float = Form(...),               # normalized 0-1 position on the venue map
    y: float = Form(...),
    photo: Optional[UploadFile] = File(None),
):
    if not venue_state["venue_id"]:
        raise HTTPException(400, "No venue configured yet")

    incident_id = str(uuid.uuid4())
    photo_url = None
    if photo is not None:
        ext = Path(photo.filename).suffix or ".jpg"
        dest = INCIDENT_PHOTOS_DIR / f"{incident_id}{ext}"
        with open(dest, "wb") as f:
            f.write(await photo.read())
        photo_url = f"/incidents/{incident_id}/photo"

    incident = {
        "id": incident_id,
        "category": category,
        "description": description,
        "x": x,
        "y": y,
        "photo_url": photo_url,
        "created_at": datetime.now(timezone.utc).isoformat(),
        "status": "new",
    }
    with incidents_lock:
        incidents.append(incident)
        save_incidents()

    await broadcast({"type": "incident_report", **incident})
    return incident


@app.get("/incidents")
async def list_incidents():
    """Newest first, for the control room to review."""
    return {"incidents": list(reversed(incidents))}


@app.get("/incidents/{incident_id}/photo")
async def get_incident_photo(incident_id: str):
    for f in INCIDENT_PHOTOS_DIR.glob(f"{incident_id}.*"):
        return FileResponse(f)
    raise HTTPException(404, "No photo for this incident")


class IncidentStatusUpdate(BaseModel):
    status: str


@app.patch("/incidents/{incident_id}")
async def update_incident_status(incident_id: str, body: IncidentStatusUpdate):
    with incidents_lock:
        found = None
        for inc in incidents:
            if inc["id"] == incident_id:
                inc["status"] = body.status
                found = inc
                break
        if not found:
            raise HTTPException(404, "Incident not found")
        save_incidents()

    await broadcast({"type": "incident_status_update", "id": incident_id, "status": body.status})
    return found



# ---------------------------------------------------------------------------
# Venue endpoints
# ---------------------------------------------------------------------------
@app.get("/venue")
async def get_venue():
    if not venue_state["venue_id"]:
        return JSONResponse({"exists": False})
    cameras = [
        {k: v for k, v in cam.items() if k != "video_path"}
        for cam in venue_state["cameras"].values()
    ]
    return {
        "exists": True,
        "venue_id": venue_state["venue_id"],
        "venue_name": venue_state["venue_name"],
        "map_image_url": venue_state["map_image_url"],
        "cameras": cameras,
    }


@app.post("/venue/map")
async def upload_venue_map(name: str = Form(...), map_image: UploadFile = File(...)):
    with venue_lock:
        ext = Path(map_image.filename).suffix or ".png"
        dest = STORAGE_DIR / f"venue_map{ext}"
        with open(dest, "wb") as f:
            f.write(await map_image.read())

        venue_state["venue_id"] = venue_state["venue_id"] or str(uuid.uuid4())
        venue_state["venue_name"] = name
        venue_state["map_image_url"] = "/venue/map/image"
        venue_state["_map_path"] = str(dest)
        venue_state.setdefault("cameras", {})
        save_state()
    return {"venue_id": venue_state["venue_id"], "map_image_url": venue_state["map_image_url"]}


@app.get("/venue/map/image")
async def get_venue_map_image():
    map_path = venue_state.get("_map_path")
    if not map_path or not os.path.exists(map_path):
        raise HTTPException(404, "No venue map uploaded yet")
    return FileResponse(map_path)


@app.post("/venue/cameras")
async def add_camera(
    name: str = Form(...),
    x: float = Form(...),
    y: float = Form(...),
    video: UploadFile = File(...),
):
    if not venue_state["venue_id"]:
        raise HTTPException(400, "Upload a venue map before adding cameras")

    camera_id = str(uuid.uuid4())
    video_path = VIDEOS_DIR / f"{camera_id}_{video.filename}"
    with open(video_path, "wb") as f:
        f.write(await video.read())

    camera = {
        "id": camera_id,
        "name": name,
        "x": x,  # normalized 0-1 position on the venue map image
        "y": y,
        "video_path": str(video_path),
        "status": "idle",
    }
    with venue_lock:
        venue_state["cameras"][camera_id] = camera
        save_state()
    return {k: v for k, v in camera.items() if k != "video_path"}


@app.delete("/venue/cameras/{camera_id}")
async def remove_camera(camera_id: str):
    with venue_lock:
        if camera_id in venue_state["cameras"]:
            venue_state["cameras"][camera_id]["status"] = "stopped"
            del venue_state["cameras"][camera_id]
            save_state()
    return {"ok": True}


@app.post("/venue/cameras/{camera_id}/start")
async def start_camera(camera_id: str):
    camera = venue_state["cameras"].get(camera_id)
    if not camera:
        raise HTTPException(404, "Unknown camera")
    if camera["status"] == "running":
        return {"ok": True, "already_running": True}

    camera["status"] = "running"
    save_state()
    threading.Thread(target=process_camera_feed, args=(camera_id,), daemon=True).start()
    return {"ok": True}


@app.post("/venue/cameras/start_all")
async def start_all_cameras():
    started = []
    for camera_id, camera in venue_state["cameras"].items():
        if camera["status"] != "running":
            camera["status"] = "running"
            threading.Thread(target=process_camera_feed, args=(camera_id,), daemon=True).start()
            started.append(camera_id)
    save_state()
    return {"started": started}


@app.delete("/venue")
async def delete_venue():
    """Resets the venue completely: stops all camera feeds and wipes config."""
    global venue_state, latest_camera_telemetry
    with venue_lock:
        for cam in venue_state.get("cameras", {}).values():
            cam["status"] = "stopped"
        venue_state = {
            "venue_id": None,
            "venue_name": None,
            "map_image_url": None,
            "_map_path": None,
            "cameras": {},
        }
        latest_camera_telemetry.clear()
        save_state()
    return {"ok": True, "message": "Venue reset successfully"}


class ChatRequest(BaseModel):
    message: str
    history: Optional[list] = None


@app.post("/venue/chat")
async def chat_endpoint(req: ChatRequest):
    """Sends user query + full live venue context to Groq AI Copilot."""
    res = chat_with_copilot(
        message=req.message,
        history=req.history,
        venue_info=venue_state,
        live_metrics=latest_camera_telemetry,
    )
    return res


@app.get("/venue/ai/status")
async def ai_status():
    """Returns AI status and whether a Groq API key is present."""
    key = get_groq_api_key()
    model = get_groq_model()
    return {
        "has_groq_key": bool(key),
        "model": model,
    }


# ---------------------------------------------------------------------------
# Dashboard websocket — pushes per-camera analysis results
# ---------------------------------------------------------------------------
@app.websocket("/ws/dashboard")
async def dashboard_ws(websocket: WebSocket):
    global main_loop
    main_loop = asyncio.get_event_loop()
    await websocket.accept()
    dashboard_clients.add(websocket)
    print(f"[dashboard] connected ({len(dashboard_clients)} total)")
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        dashboard_clients.discard(websocket)
        print(f"[dashboard] disconnected ({len(dashboard_clients)} total)")


# ---------------------------------------------------------------------------
# Analytics: bottleneck + reverse-flow, grid-based, from track centroids
# ---------------------------------------------------------------------------
GRID_ROWS, GRID_COLS = 3, 3
BOTTLENECK_COUNT_THRESHOLD = 6        # people in one grid cell
BOTTLENECK_VELOCITY_THRESHOLD = 2.0   # px/frame -> "not really moving"


def analyze_flow(track_history: dict, frame_shape) -> dict:
    """Grid-based bottleneck + reverse-flow detection from tracked centroids.

    track_history: {track_id: deque of (x, y) centroids, most recent last}
    """
    h, w = frame_shape[:2]
    cell_h, cell_w = h / GRID_ROWS, w / GRID_COLS

    cells = {}  # (row, col) -> {"count": int, "velocities": [(dx,dy), ...]}
    for pts in track_history.values():
        if len(pts) < 2:
            continue
        x, y = pts[-1]
        row = min(int(y // cell_h), GRID_ROWS - 1)
        col = min(int(x // cell_w), GRID_COLS - 1)
        prev_x, prev_y = pts[-2]
        dx, dy = x - prev_x, y - prev_y
        cell = cells.setdefault((row, col), {"count": 0, "velocities": []})
        cell["count"] += 1
        cell["velocities"].append((dx, dy))

    bottlenecks = []
    all_vecs = [v for c in cells.values() for v in c["velocities"]]
    avg_dx = float(np.mean([v[0] for v in all_vecs])) if all_vecs else 0.0
    avg_dy = float(np.mean([v[1] for v in all_vecs])) if all_vecs else 0.0
    avg_mag = (avg_dx ** 2 + avg_dy ** 2) ** 0.5

    reverse_flow_cells = []
    for (row, col), cell in cells.items():
        speeds = [((dx ** 2 + dy ** 2) ** 0.5) for dx, dy in cell["velocities"]]
        avg_speed = float(np.mean(speeds)) if speeds else 0.0

        if cell["count"] >= BOTTLENECK_COUNT_THRESHOLD and avg_speed <= BOTTLENECK_VELOCITY_THRESHOLD:
            bottlenecks.append({"row": row, "col": col, "count": cell["count"], "avg_speed": round(avg_speed, 2)})

        if avg_mag > 0.5:  # only meaningful once there's an overall flow direction to compare against
            opposing = sum(
                1 for dx, dy in cell["velocities"]
                if (dx * avg_dx + dy * avg_dy) < 0 and (dx ** 2 + dy ** 2) ** 0.5 > 1.0
            )
            if cell["velocities"] and opposing / len(cell["velocities"]) > 0.5:
                reverse_flow_cells.append({
                    "row": row, "col": col,
                    "opposing_fraction": round(opposing / len(cell["velocities"]), 2),
                })

    return {"bottlenecks": bottlenecks, "reverse_flow_cells": reverse_flow_cells, "grid": [GRID_ROWS, GRID_COLS]}


def draw_zone_overlays(frame: np.ndarray, bottlenecks: list, reverse_flow_cells: list,
                        grid_rows: int, grid_cols: int) -> np.ndarray:
    """Highlight bottleneck/reverse-flow grid cells directly on the frame,
    so a venue manager sees WHERE the problem is, not just a coordinate in
    a side-panel list."""
    h, w = frame.shape[:2]
    cell_h, cell_w = h / grid_rows, w / grid_cols
    overlay = frame.copy()

    for b in bottlenecks:
        y0, y1 = int(b["row"] * cell_h), int((b["row"] + 1) * cell_h)
        x0, x1 = int(b["col"] * cell_w), int((b["col"] + 1) * cell_w)
        cv2.rectangle(overlay, (x0, y0), (x1, y1), (0, 140, 255), -1)  # orange, BGR
        cv2.putText(overlay, "BOTTLENECK", (x0 + 6, y0 + 22),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 2)

    for r in reverse_flow_cells:
        y0, y1 = int(r["row"] * cell_h), int((r["row"] + 1) * cell_h)
        x0, x1 = int(r["col"] * cell_w), int((r["col"] + 1) * cell_w)
        cv2.rectangle(overlay, (x0, y0), (x1, y1), (200, 0, 200), -1)  # magenta, BGR
        cv2.putText(overlay, "REVERSE FLOW", (x0 + 6, y0 + 46),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 2)

    # Blend so the underlying YOLO boxes/frame are still visible under the tint.
    return cv2.addWeighted(overlay, 0.35, frame, 0.65, 0)


# ---------------------------------------------------------------------------
# Rule-based risk scoring — composite of density, rate-of-change, bottleneck
# presence, and reverse-flow presence, as scoped in the project discussion.
# ---------------------------------------------------------------------------
def compute_risk_score(count_history: deque, bottlenecks: list, reverse_flow_cells: list) -> dict:
    counts = list(count_history)
    current = counts[-1] if counts else 0
    baseline = float(np.mean(counts[:-1])) if len(counts) > 1 else current
    rate_of_change = (current - baseline) / max(baseline, 1)

    score = 0.0
    score += min(current / 20, 1.0) * 40             # raw density contribution, capped
    score += max(min(rate_of_change, 1.0), 0) * 25    # rising-density contribution
    score += min(len(bottlenecks) / 3, 1.0) * 20      # bottleneck contribution
    score += min(len(reverse_flow_cells) / 2, 1.0) * 15  # reverse-flow contribution
    score = round(min(score, 100), 1)

    if score >= 70:
        level = "HIGH"
    elif score >= 35:
        level = "MEDIUM"
    else:
        level = "LOW"

    return {"score": score, "level": level, "rate_of_change": round(rate_of_change, 2)}


# ---------------------------------------------------------------------------
# Recommendation engine — rule-based lookup from risk level + signals.
# ---------------------------------------------------------------------------
def recommend_actions(risk: dict, bottlenecks: list, reverse_flow_cells: list) -> list:
    actions = []
    if risk["level"] == "HIGH":
        actions.append("Trigger public announcement to slow incoming flow")
        actions.append("Deploy additional security personnel to this zone")
    if bottlenecks:
        actions.append("Open alternate exit / redirect entry away from congested cell(s)")
    if reverse_flow_cells:
        actions.append("Enforce one-way pedestrian flow — reverse movement detected")
    if risk["level"] == "MEDIUM" and not actions:
        actions.append("Monitor closely — no action required yet")
    if not actions:
        actions.append("No action needed")
    return actions


# ---------------------------------------------------------------------------
# Per-camera processing loop — runs in its own thread, loops the uploaded
# video to simulate a continuous live feed (stand-in until real RTSP/camera
# ingestion is wired up — see README).
# ---------------------------------------------------------------------------
def process_camera_feed(camera_id: str):
    camera = venue_state["cameras"][camera_id]
    video_path = camera["video_path"]
    cap = cv2.VideoCapture(video_path)
    if not cap.isOpened():
        print(f"[camera {camera_id}] failed to open {video_path}")
        camera["status"] = "error"
        return

    track_history: dict = {}
    count_history: deque = deque(maxlen=30)
    risk_history: deque = deque(maxlen=30)  # kept alongside count_history for the trend chart
    target_fps = 8  # throttle so two models per frame doesn't melt the CPU
    frame_interval = 1.0 / target_fps

    # Phase 4 throttling: an LLM call every frame at 8fps would be slow and
    # would burn through your Groq rate limit fast. Only regenerate when the
    # risk level changes, or every ANNOUNCEMENT_COOLDOWN_SECONDS while it
    # stays MEDIUM/HIGH. Never call it at all while LOW.
    ANNOUNCEMENT_COOLDOWN_SECONDS = 20
    last_announcement: Optional[dict] = None
    last_announcement_time = 0.0
    last_announcement_risk_level: Optional[str] = None

    # Public channel gets pushed far less often than the dashboard — only
    # when the risk level actually changes, so a phone isn't paying data/
    # battery for an update every 0.125s.
    last_public_risk_level: Optional[str] = None

    while camera.get("status") == "running":
        start = time.time()
        ret, frame = cap.read()
        if not ret:
            cap.set(cv2.CAP_PROP_POS_FRAMES, 0)  # loop the clip to simulate a live feed
            continue

        results = yolo_model.track(
            frame, persist=True, classes=[PERSON_CLASS_ID],
            tracker="bytetrack.yaml", verbose=False,
        )
        boxes = results[0].boxes
        count = len(boxes)

        if boxes.id is not None:
            for box, track_id in zip(boxes.xyxy.cpu().numpy(), boxes.id.cpu().numpy().astype(int)):
                cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
                hist = track_history.setdefault(track_id, deque(maxlen=10))
                hist.append((cx, cy))

        flow = analyze_flow(track_history, frame.shape)

        if csrnet_model is not None:
            density_estimate = csrnet_density(csrnet_model, csrnet_device, frame)
        else:
            density_estimate = float(count)  # fallback proxy until weights are added

        count_history.append(density_estimate)
        risk = compute_risk_score(count_history, flow["bottlenecks"], flow["reverse_flow_cells"])
        risk_history.append(risk["score"])
        actions = recommend_actions(risk, flow["bottlenecks"], flow["reverse_flow_cells"])

        # Phase 4: only hit Groq when risk just changed level, or the
        # cooldown has elapsed while still MEDIUM/HIGH. LOW risk clears
        # any standing announcement without calling the API at all.
        if risk["level"] == "LOW":
            last_announcement = None
            last_announcement_risk_level = "LOW"
        else:
            level_changed = risk["level"] != last_announcement_risk_level
            cooldown_elapsed = (time.time() - last_announcement_time) > ANNOUNCEMENT_COOLDOWN_SECONDS
            if level_changed or cooldown_elapsed:
                last_announcement = generate_announcement(
                    camera["name"], risk, flow["bottlenecks"], flow["reverse_flow_cells"], actions
                )
                last_announcement_time = time.time()
                last_announcement_risk_level = risk["level"]

        annotated = results[0].plot()
        annotated = draw_zone_overlays(
            annotated, flow["bottlenecks"], flow["reverse_flow_cells"], GRID_ROWS, GRID_COLS
        )
        ok, jpg = cv2.imencode(".jpg", annotated, [cv2.IMWRITE_JPEG_QUALITY, 60])
        if not ok:
            continue

        # Rolling trend the dashboard can chart — count + risk score over the
        # last `count_history.maxlen` processed frames for this camera.
        trend = [
            {"count": round(c, 1), "risk_score": r}
            for c, r in zip(count_history, risk_history)
        ]

        payload = {
            "type": "camera_update",
            "camera_id": camera_id,
            "camera_name": camera["name"],
            "count": round(density_estimate, 1),
            "risk": risk,
            "bottlenecks": flow["bottlenecks"],
            "reverse_flow_cells": flow["reverse_flow_cells"],
            "recommendations": actions,
            "trend": trend,
            "announcement": last_announcement,
            "image_b64": base64.b64encode(jpg.tobytes()).decode("utf-8"),
        }
        latest_camera_telemetry[camera_id] = {
            "camera_id": camera_id,
            "camera_name": camera["name"],
            "count": round(density_estimate, 1),
            "risk": risk,
            "bottlenecks": flow["bottlenecks"],
            "reverse_flow_cells": flow["reverse_flow_cells"],
            "recommendations": actions,
            "trend": trend,
            "announcement": last_announcement,
        }

        if risk["level"] != last_public_risk_level:
            broadcast_public_from_thread({
                "type": "zone_update",
                "camera_id": camera_id,
                "camera_name": camera["name"],
                "x": camera["x"],
                "y": camera["y"],
                "risk": risk,
                "announcement": last_announcement,
            })
            last_public_risk_level = risk["level"]

        broadcast_from_thread(payload)

        elapsed = time.time() - start
        if elapsed < frame_interval:
            time.sleep(frame_interval - elapsed)

    cap.release()
