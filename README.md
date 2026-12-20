# CrowdShield

AI-assisted crowd safety monitoring — a live camera-driven risk backend, a
Flutter **desktop dashboard** for venue operators, and a Flutter **mobile app**
for citizens on the ground.

```
crowdshield/
├── backend/                  # FastAPI server — camera processing, risk scoring, WebSockets
├── crowd_desktop_dash/       # Flutter desktop app — the operator's control room
└── crowd_safty_mobile/       # Flutter mobile app — the citizen-facing app
```

This guide sets up all three, in order: **backend → desktop dashboard → mobile app.**

---

## Prerequisites

| Tool | Needed for |
|---|---|
| [Python 3.10+](https://www.python.org/downloads/) | Backend server |
| [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel) | Desktop dashboard & mobile app |
| Android Studio / Xcode | Mobile app device/emulator tooling |
| A [Groq API key](https://console.groq.com/keys) | AI features (chat/announcements) on the backend |
| The `csrnet_weights.pth` file (shared drive link) | Backend crowd-density model |

---

## 1. Clone the repository

```bash
git clone <https://github.com/soumitkundu150154/crowd_Shield.git>
cd crowdshield
```

---

## 2. Backend server (FastAPI)

The backend is the source of truth for both apps — camera ingestion, risk
scoring, and the WebSocket feeds they both connect to. Set this up first.

```bash
cd backend
```

**Create and activate a virtual environment**

```bash
python -m venv .venv

# Windows
.venv\Scripts\activate

# macOS / Linux
source .venv/bin/activate
```

**Install dependencies**

```bash
pip install -r requirements.txt
```

**Add the model weights**

Download `csrnet_weights.pth` from the shared drive link and place it directly
inside the `backend/` folder (next to `main.py`).

**Configure your API key**

Create a `.env` file inside `backend/`:

```env
GROQ_API_KEY=your_groq_api_key_here
```

This powers the AI-generated announcements and chat features.

**Run the server**

```bash
uvicorn main:app --host 0.0.0.0 --port 8000 --reload
```

✅ The backend is now running at `http://0.0.0.0:8000` (reachable on your LAN
at `http://<your-machine-IP>:8000`).

> Keep this terminal open — both the desktop dashboard and the mobile app
> depend on this server running.

---

## 3. Desktop dashboard (operator control room)

Open a **new terminal** in the repo root for this step.

**Scaffold a fresh Flutter desktop project**

```bash
flutter create crowd_desktop_dash
cd crowd_desktop_dash
```

**Bring in the app code**

Replace the generated `lib/` folder with the `lib/` folder from this
repository's `crowd_desktop_dash/` source, and copy the `backend/` folder in
alongside it (the dashboard project expects it in the same directory tree).

**Install dependencies**

```bash
flutter pub get http file_picker web_socket_channel
```

**Clean and re-fetch**

```bash
flutter clean
flutter pub get
```

**Run it**

```bash
flutter run -d windows   # or macos / linux, depending on your machine
```

✅ The desktop dashboard is now set up and ready to run, connected to your
locally running backend.

---

## 4. Mobile app (citizen-facing)

Open another terminal in the repo root.

**Scaffold a fresh Flutter project**

```bash
flutter create crowd_safety_mobile
cd crowd_safety_mobile
```

**Bring in the app code**

Copy all the folders from this repository's `crowd_safty_mobile/` source into
your new project (replacing the generated `lib/`, and adding the `assets/`
folder, etc.).

**Point the app at your backend**

Find your machine's local IPv4 address:

```bash
ipconfig          # Windows
# or
ifconfig / ip a    # macOS / Linux
```

Open `lib/config.dart` and replace the default `apiBaseUrl` with your
machine's IP and port:

```dart
static const String apiBaseUrl = String.fromEnvironment(
  'CROWDSHIELD_API_BASE',
  defaultValue: 'http://<your-ipv4-address>:8000',
);
```

> Your phone and your computer must be on the **same Wi-Fi network** for this
> to work — the phone connects to the backend directly over your LAN.

**Install dependencies and run**

```bash
flutter pub get
flutter run
```

✅ The mobile app is now set up and connected to your backend.

---

## Running everything together

Once all three pieces are set up, the normal workflow is:

1. **Terminal 1** — backend running (`uvicorn main:app --host 0.0.0.0 --port 8000 --reload`)
2. **Terminal 2** — desktop dashboard running (`flutter run -d windows`)
3. **Terminal 3** — mobile app running on a device/emulator on the same network

The operator uploads the venue map and starts cameras from the **desktop
dashboard**; the **mobile app** then shows citizens the live color-coded risk
zones and lets them report incidents straight back to the operator's map.

---

## Troubleshooting

- **`WARNING: A restricted method in java.lang.System...` during `flutter run`** —
  harmless. This comes from Gradle's internal native-platform library on newer
  JDKs, not from the app itself. Safe to ignore.
- **`SDK processing... This version only understands SDK XML versions up to 3`** —
  your Android Studio and command-line SDK tools are out of sync. In Android
  Studio: *Settings → Languages & Frameworks → Android SDK → SDK Tools*,
  uninstall and reinstall **Android SDK Command-line Tools**.
- **Mobile app can't reach the backend** — confirm the phone and computer are
  on the same network, the IP in `config.dart` matches your current `ipconfig`
  output (it can change between networks/reboots), and no firewall is
  blocking port `8000`.
- **AI/announcement features not working** — check `.env` in `backend/` has a
  valid `GROQ_API_KEY` and that the server was restarted after adding it.
- **Backend fails to start / model errors** — confirm `csrnet_weights.pth` is
  directly inside `backend/`, not in a subfolder.
