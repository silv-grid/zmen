"""Lazily-constructed model singletons.

Both models are expensive to build (TensorFlow alone takes seconds to import
and the detector reads a 4.5 MB artefact), so they are built once and reused —
but *on first use*, not at import.

Importing them eagerly meant one missing artefact or one broken TensorFlow
install took down the whole process, including `/health`. On a free-tier host
that turns a recoverable problem into a container that will not boot, with no
endpoint left to say why. Deferring the work keeps the service up and turns a
model failure into a 503 on the one route that needs it.
"""

from __future__ import annotations

from functools import lru_cache

from fastapi import HTTPException, status

from .settings import get_settings


class ModelUnavailable(HTTPException):
    """Raised when a model cannot be loaded, as a 503 rather than a 500.

    503 is the honest code: the request was fine, the dependency is not, and
    retrying after the operator fixes the deployment will succeed.
    """

    def __init__(self, name: str, reason: str) -> None:
        super().__init__(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"The {name} model is unavailable: {reason}",
        )


@lru_cache(maxsize=1)
def get_sperm_detector():
    settings = get_settings()
    path = settings.sperm_model_path

    if not path.exists():
        raise ModelUnavailable("sperm detector", f"{path.name} is missing")

    try:
        # Imported here so the process starts without TensorFlow present.
        from ..services.sperm_service import SpermDetector

        return SpermDetector(path, settings.sperm_confidence_threshold)
    except ModelUnavailable:
        raise
    except Exception as exc:  # noqa: BLE001 - surfaced to the caller as 503
        raise ModelUnavailable("sperm detector", str(exc)) from exc


@lru_cache(maxsize=1)
def get_risk_classifier():
    settings = get_settings()
    path = settings.classifier_model_path

    if not path.exists():
        raise ModelUnavailable("risk classifier", f"{path.name} is missing")

    try:
        from ..services.classifier_service import RiskClassifier

        return RiskClassifier(path)
    except ModelUnavailable:
        raise
    except Exception as exc:  # noqa: BLE001 - surfaced to the caller as 503
        raise ModelUnavailable("risk classifier", str(exc)) from exc


_LOADERS = {
    "sperm_detector": get_sperm_detector,
    "risk_classifier": get_risk_classifier,
}


def _probe(loader) -> str:
    try:
        loader()
        return "ready"
    except HTTPException as exc:
        return str(exc.detail)
    except Exception as exc:  # noqa: BLE001 - a probe must never propagate
        return str(exc)


def warm_up() -> dict[str, str]:
    """Build both models up front, reporting rather than raising.

    Called at startup so a cold container does its loading before the first
    real request, and so the logs say immediately which models are usable.
    """
    return {name: _probe(loader) for name, loader in _LOADERS.items()}


def current_model_status() -> dict[str, str]:
    """Live loader state, for `/health`.

    A model already built is reported from the cache for free. One that failed
    is retried here — `lru_cache` does not cache exceptions — so a transient
    failure can clear without restarting the process. That retry is the reason
    a health probe should not be hammered: a genuinely missing TensorFlow means
    re-attempting the import on every call.
    """
    return {name: _probe(loader) for name, loader in _LOADERS.items()}
