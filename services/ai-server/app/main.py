from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from loguru import logger

from .core.models import warm_up
from .core.settings import get_settings
from .routes import zmen_pro

settings = get_settings()

# Populated at startup so /health can report which models actually loaded.
_model_status: dict[str, str] = {}


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Load the models before the first request rather than during it — on a
    # free-tier host that moves the TensorFlow import out of the user's
    # first scan and into the cold start they are already waiting through.
    global _model_status
    _model_status = warm_up()
    for name, state in _model_status.items():
        if state == "ready":
            logger.info(f"{name}: ready")
        else:
            logger.warning(f"{name}: {state}")

    if settings.enable_ngrok and settings.ngrok_auth_token:
        import ngrok

        logger.info("Opening ngrok tunnel")
        ngrok.set_auth_token(settings.ngrok_auth_token)
        tunnel = ngrok.connect(
            addr=settings.port, domain=settings.ngrok_domain, proto="http"
        )
        logger.info(f"ngrok tunnel live at {tunnel}")
        yield
        logger.info("Closing ngrok tunnel")
        ngrok.disconnect()
    else:
        yield


app = FastAPI(
    title="ZMEN AI Server",
    version="2.0.0",
    description=(
        "Inference service for the ZMEN test flow "
        "(pH, sperm concentration, risk classification). "
        "Screening support only - not a diagnosis."
    ),
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_allow_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(TrustedHostMiddleware, allowed_hosts=settings.trusted_hosts)

app.include_router(zmen_pro.router)


@app.get("/health")
async def health() -> dict:
    """Liveness probe, and the call the app uses to wake a sleeping container.

    Unauthenticated on purpose: the client fires this before it has anything
    to send, and it exposes nothing beyond whether the models loaded.
    """
    ready = all(state == "ready" for state in _model_status.values())
    return {
        "status": "ok" if ready else "degraded",
        "models": _model_status
        or {
            "sperm_detector": "not yet loaded",
            "risk_classifier": "not yet loaded",
        },
    }
