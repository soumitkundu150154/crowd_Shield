"""
CrowdShield AI Copilot & Safety Advisor (Groq-Powered)
-------------------------------------------------------
Provides an intelligent conversational agent for venue safety commanders.
Combines real-time telemetry (crowd counts, risk scores, bottlenecks, reverse flows,
and trends) across all cameras and venue layout with Groq's LLaMA 3.3 model.
"""

import json
import os
from typing import Dict, List, Optional
import requests

from env_loader import get_groq_api_key, get_groq_model

GROQ_API_URL = "https://api.groq.com/openai/v1/chat/completions"


def build_system_prompt(venue_info: dict, live_metrics: dict) -> str:
    """Build a detailed system prompt grounded in the current live venue state."""
    venue_name = venue_info.get("venue_name") or "Main Venue"
    cameras = venue_info.get("cameras", {})
    
    # Format camera information and layout
    cam_descriptions = []
    if isinstance(cameras, dict):
        cam_list = list(cameras.values())
    elif isinstance(cameras, list):
        cam_list = cameras
    else:
        cam_list = []

    for c in cam_list:
        cid = c.get("id", "unknown")
        cname = c.get("name", "Unnamed Zone")
        cx = round(c.get("x", 0.0), 2)
        cy = round(c.get("y", 0.0), 2)
        status = c.get("status", "unknown")
        
        # Check if we have live telemetry for this camera
        telemetry = live_metrics.get(cid, {})
        count = telemetry.get("count", "N/A")
        risk = telemetry.get("risk", {})
        risk_level = risk.get("level", "UNKNOWN")
        risk_score = risk.get("score", "N/A")
        rate_of_change = risk.get("rate_of_change", "N/A")
        
        bottlenecks = telemetry.get("bottlenecks", [])
        reverse_flows = telemetry.get("reverse_flow_cells", [])
        recs = telemetry.get("recommendations", [])
        trend = telemetry.get("trend", [])
        
        # Summary of trend
        trend_summary = "Stable"
        if len(trend) >= 5:
            start_score = trend[0].get("risk_score", 0)
            end_score = trend[-1].get("risk_score", 0)
            if end_score > start_score + 10:
                trend_summary = "ESCALATING / INCREASING RISK"
            elif end_score < start_score - 10:
                trend_summary = "DE-ESCALATING / IMPROVING"

        cam_desc = (
            f"- Zone/Camera: '{cname}' (ID: {cid})\n"
            f"  * Normalized Map Position: (x={cx}, y={cy})\n"
            f"  * Status: {status} | Live Person Count: {count}\n"
            f"  * Risk Level: {risk_level} (Score: {risk_score}/100, Rate of Change: {rate_of_change})\n"
            f"  * Active Bottlenecks ({len(bottlenecks)}): {bottlenecks}\n"
            f"  * Reverse Flow Disruptions ({len(reverse_flows)}): {reverse_flows}\n"
            f"  * System Recommendations: {recs}\n"
            f"  * Recent Trend: {trend_summary}"
        )
        cam_descriptions.append(cam_desc)

    cameras_context = "\n\n".join(cam_descriptions) if cam_descriptions else "No cameras or live telemetry registered yet."

    return f"""You are CrowdShield Copilot, an elite AI Safety Commander and Crowd Dynamics Specialist embedded in the venue control room for "{venue_name}".

Your mission is to provide real-time situational awareness, predictive analysis, bottleneck mitigation, crowd surge prevention, and actionable dispatch orders to the venue manager and security teams.

CURRENT VENUE STATE & TELEMETRY:
========================================
Venue Name: {venue_name}
Total Monitored Zones: {len(cam_list)}

LIVE CAMERA & ZONE TELEMETRY:
{cameras_context}
========================================

YOUR OPERATIONAL PRINCIPLES:
1. Ground your answers directly in the live telemetry above. Reference specific camera names, coordinates, counts, bottleneck grid cells, and risk scores.
2. If risk is HIGH or MEDIUM, provide concrete, prioritized, step-by-step mitigation actions (e.g. gate adjustments, physical barrier repositioning, security redeployment, public PA announcements, reverse-flow prevention).
3. If asked about overall status, give an executive security briefing with key alerts, highest-risk sectors, and positive zones.
4. Keep advice tactical, calm, decisive, and authoritative. Use clear markdown formatting, bullet points, and bold tags for key instructions.
5. If the user asks what to do to prevent surges or stampedes, explain the fluid dynamics of crowds (diverting inflow, opening discharge exits, preventing bi-directional collision points).
"""


def chat_with_copilot(
    message: str,
    history: Optional[List[Dict[str, str]]] = None,
    venue_info: Optional[dict] = None,
    live_metrics: Optional[dict] = None,
) -> dict:
    """Sends the conversation and live venue context to Groq's LLaMA 3.3 model.

    Returns dict with 'response', 'model', and 'context_summary'.
    """
    api_key = get_groq_api_key()
    model = get_groq_model()
    venue_info = venue_info or {}
    live_metrics = live_metrics or {}

    system_prompt = build_system_prompt(venue_info, live_metrics)

    # If no Groq API Key is configured, provide an intelligent rule-based briefing
    if not api_key:
        fallback_text = _generate_rule_based_briefing(message, venue_info, live_metrics)
        return {
            "response": fallback_text,
            "model": "rule-based-fallback",
            "has_groq_key": False,
        }

    # Format messages for OpenAI/Groq format
    messages = [{"role": "system", "content": system_prompt}]
    
    if history:
        for turn in history[-10:]:  # Keep recent history
            role = turn.get("role", "user")
            content = turn.get("content", "")
            if role in ("user", "assistant") and content:
                messages.append({"role": role, "content": content})

    messages.append({"role": "user", "content": message})

    try:
        resp = requests.post(
            GROQ_API_URL,
            headers={
                "Authorization": f"Bearer {api_key}",
                "Content-Type": "application/json",
            },
            json={
                "model": model,
                "messages": messages,
                "temperature": 0.5,
                "max_tokens": 1000,
            },
            timeout=20,
        )
        resp.raise_for_status()
        data = resp.json()
        reply = data["choices"][0]["message"]["content"]
        return {
            "response": reply,
            "model": model,
            "has_groq_key": True,
        }
    except Exception as e:
        print(f"[chat_service] Groq call failed: {e}")
        fallback = _generate_rule_based_briefing(message, venue_info, live_metrics)
        return {
            "response": f"⚠️ *Groq API Connection Issue ({e})*\n\nHere is your real-time automated safety briefing:\n\n{fallback}",
            "model": "fallback",
            "has_groq_key": True,
        }


def _generate_rule_based_briefing(message: str, venue_info: dict, live_metrics: dict) -> str:
    """Analytical fallback when Groq API key is not yet pasted in .env."""
    venue_name = venue_info.get("venue_name") or "Venue"
    cams = venue_info.get("cameras", {})
    if isinstance(cams, dict):
        cam_list = list(cams.values())
    elif isinstance(cams, list):
        cam_list = cams
    else:
        cam_list = []

    high_risk = []
    med_risk = []
    total_people = 0.0

    for c in cam_list:
        cid = c.get("id")
        name = c.get("name", "Zone")
        telemetry = live_metrics.get(cid, {})
        count = telemetry.get("count", 0.0)
        try:
            total_people += float(count)
        except Exception:
            pass
        risk_level = telemetry.get("risk", {}).get("level", "LOW")
        score = telemetry.get("risk", {}).get("score", 0)
        if risk_level == "HIGH":
            high_risk.append((name, score, telemetry.get("recommendations", [])))
        elif risk_level == "MEDIUM":
            med_risk.append((name, score, telemetry.get("recommendations", [])))

    briefing = [
        f"### 🛡️ CrowdShield Tactical Assessment — **{venue_name}**",
        f"- **Total Monitored Crowd**: ~{round(total_people, 1)} individuals across {len(cam_list)} active zones.",
    ]

    if high_risk:
        briefing.append("\n🚨 **CRITICAL / HIGH RISK ZONES DETECTED**:")
        for name, score, recs in high_risk:
            briefing.append(f"- **{name}** (Risk Score: {score}/100)")
            for r in recs:
                briefing.append(f"  * Action: {r}")
    elif med_risk:
        briefing.append("\n⚠️ **ELEVATED / MEDIUM RISK ZONES**:")
        for name, score, recs in med_risk:
            briefing.append(f"- **{name}** (Risk Score: {score}/100)")
            for r in recs:
                briefing.append(f"  * Action: {r}")
    else:
        briefing.append("\n✅ **All zones currently within normal safety parameters (LOW Risk).**")

    briefing.append("\n💡 *To enable full interactive conversational AI with Groq, ensure your API key is in `backend/.env`.*")
    return "\n".join(briefing)
