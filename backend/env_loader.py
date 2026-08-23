"""
CrowdShield Environment Loader
--------------------------------
Loads environment variables from .env files located in backend/ or the project root.
Automatically parses key=value pairs into os.environ and supports dynamic key retrieval.
"""

import os
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = BACKEND_DIR.parent

ENV_CANDIDATES = [
    BACKEND_DIR / ".env",
    PROJECT_ROOT / ".env",
    BACKEND_DIR / ".env" / "api_keys.env",  # in case .env was created as a directory
]


def load_env():
    """Load variables from .env files into os.environ."""
    for env_path in ENV_CANDIDATES:
        if env_path.is_file():
            try:
                with open(env_path, "r", encoding="utf-8") as f:
                    for line in f:
                        line = line.strip()
                        if not line or line.startswith("#"):
                            continue
                        if "=" in line:
                            key, val = line.split("=", 1)
                            key = key.strip()
                            val = val.strip().strip('"').strip("'")
                            if val:
                                os.environ[key] = val
            except Exception as e:
                print(f"[env_loader] Failed reading {env_path}: {e}")


# Run initial load at import time
load_env()


def get_groq_api_key() -> str:
    """Retrieve GROQ_API_KEY, reloading .env dynamically so user changes take effect immediately."""
    load_env()
    key = os.environ.get("GROQ_API_KEY", "").strip()
    return key


def get_groq_model() -> str:
    """Retrieve GROQ_MODEL, reloading .env dynamically so user changes take effect immediately."""
    load_env()
    model = os.environ.get("GROQ_MODEL", "openai/gpt-oss-20b").strip()
    return model or "openai/gpt-oss-20b"
