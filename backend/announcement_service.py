"""
Groq-powered multilingual announcement generator (Phase 4)
--------------------------------------------------------------
Takes the already-computed rule-based risk + recommendations for a camera
zone and turns them into a short incident summary plus a calm, multilingual
public-announcement script — using Groq's OpenAI-compatible chat
completions API.

--------------------------------------------------------------------------
 PUT YOUR GROQ API KEY HERE (or set the GROQ_API_KEY environment variable
 instead, which is safer if you'll ever commit/share this file):

 https://console.groq.com/keys  -> free tier is enough for a demo
--------------------------------------------------------------------------
"""

import json
import os

import requests

GROQ_API_KEY = os.environ.get("GROQ_API_KEY", "")  # <-- paste your key here if not using the env var
GROQ_API_URL = "https://api.groq.com/openai/v1/chat/completions"
GROQ_MODEL = "llama-3.3-70b-versatile"

# Languages generated per announcement. Add/remove based on your venue's audience.
ANNOUNCEMENT_LANGUAGES = ["English", "Hindi", "Bengali"]


def generate_announcement(camera_name: str, risk: dict, bottlenecks: list,
                           reverse_flow_cells: list, recommendations: list) -> dict:
    """Returns {"summary": str, "announcements": {lang: text}}.

    Falls back to a plain rule-based message (no API call) if no key is
    configured or the request fails, so the rest of the pipeline never
    depends on this succeeding.
    """
    if not GROQ_API_KEY:
        return _fallback(camera_name, risk, recommendations)

    lang_list = ", ".join(ANNOUNCEMENT_LANGUAGES)
    signals = []
    if bottlenecks:
        signals.append(f"{len(bottlenecks)} bottleneck zone(s)")
    if reverse_flow_cells:
        signals.append(f"{len(reverse_flow_cells)} reverse-flow zone(s)")
    signal_text = ", ".join(signals) if signals else "no active bottleneck/reverse-flow signals"

    prompt = f"""You are generating a short public safety announcement for a crowd
control room monitoring "{camera_name}".

Current status: risk level {risk['level']} (score {risk['score']}/100), {signal_text}.
Recommended actions from the system: {"; ".join(recommendations)}.

Write:
1. A one-sentence incident summary for the control room log (plain, factual, English only).
2. A short, calm public announcement (2 sentences max) suitable for broadcasting to
   the crowd at this location, in each of these languages: {lang_list}.

Keep announcements calm and non-alarming even at HIGH risk -- the goal is orderly
movement, not panic. Respond ONLY as JSON in this exact shape, no other text:
{{"summary": "...", "announcements": {{"English": "...", "Hindi": "...", "Bengali": "..."}}}}"""

    try:
        resp = requests.post(
            GROQ_API_URL,
            headers={"Authorization": f"Bearer {GROQ_API_KEY}", "Content-Type": "application/json"},
            json={
                "model": GROQ_MODEL,
                "messages": [{"role": "user", "content": prompt}],
                "temperature": 0.4,
                "max_tokens": 500,
                "response_format": {"type": "json_object"},
            },
            timeout=10,
        )
        resp.raise_for_status()
        content = resp.json()["choices"][0]["message"]["content"]
        parsed = json.loads(content)
        if "summary" in parsed and "announcements" in parsed:
            return parsed
        raise ValueError(f"Unexpected response shape from Groq: {parsed}")
    except Exception as e:
        print(f"[announcement_service] Groq call failed, using fallback: {e}")
        return _fallback(camera_name, risk, recommendations)


def _fallback(camera_name: str, risk: dict, recommendations: list) -> dict:
    """No-API-key / API-failure fallback -- keeps the system demoable even
    without Groq configured, and keeps it running if Groq is briefly down."""
    summary = f"{camera_name}: risk level {risk['level']} ({risk['score']}/100)."
    action = recommendations[0] if recommendations else "Monitor the area."
    text = f"Attention: {camera_name} is experiencing {risk['level'].lower()} crowd risk. {action}"
    return {"summary": summary, "announcements": {"English": text}}
