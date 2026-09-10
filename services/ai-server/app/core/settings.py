"""Centralised runtime settings, loaded from the environment."""

from dataclasses import dataclass, field
from functools import lru_cache
from os import getenv
from pathlib import Path

from dotenv import load_dotenv

load_dotenv()

BASE_DIR = Path(__file__).resolve().parents[2]
MODELS_DIR = BASE_DIR / "models"


def _csv(name: str, default: str) -> list[str]:
    return [item.strip() for item in getenv(name, default).split(",") if item.strip()]


def _flag(name: str, default: str = "false") -> bool:
    return getenv(name, default).strip().lower() in {"1", "true", "yes", "on"}


@dataclass(frozen=True)
class Settings:
    host: str = getenv("APPLICATION_HOST", "0.0.0.0")
    port: int = int(getenv("PORT", "8000"))
    reload: bool = _flag("RELOAD")

    # Model artefacts.
    sperm_model_path: Path = MODELS_DIR / "sperm_detect_version1.tflite"
    classifier_model_path: Path = MODELS_DIR / "random_forest_huawei.onnx"

    # Detection threshold used when counting valid sperm detections.
    sperm_confidence_threshold: float = float(
        getenv("SPERM_CONFIDENCE_THRESHOLD", "0.3")
    )

    # ngrok is the zero-cost dev tunnel when running the server from a laptop.
    enable_ngrok: bool = _flag("ENABLE_NGROK")
    ngrok_auth_token: str | None = getenv("NGROK_AUTH_TOKEN")
    ngrok_domain: str | None = getenv("NGROK_DOMAIN")

    # Shared-secret guard against random internet traffic on the free host.
    # There are no user accounts, so this is abuse prevention, not auth.
    api_key: str | None = getenv("API_KEY")
    require_api_key: bool = _flag("REQUIRE_API_KEY", "true")

    cors_allow_origins: list[str] = field(
        default_factory=lambda: _csv("CORS_ALLOW_ORIGINS", "*")
    )
    trusted_hosts: list[str] = field(
        default_factory=lambda: _csv("TRUSTED_HOSTS", "*")
    )


@lru_cache
def get_settings() -> Settings:
    return Settings()
