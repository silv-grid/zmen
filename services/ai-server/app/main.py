from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from loguru import logger

from .core.settings import get_settings
from .routes import zmen_pro

settings = get_settings()


@asynccontextmanager
async def lifespan(app: FastAPI):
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
        "Inference service for the ZMEN PRO screening flow "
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
    """Liveness probe. Also used to wake the container on free-tier hosts."""
    return {
        "status": "ok",
        "models": {
            "sperm_detector": settings.sperm_model_path.exists(),
            "risk_classifier": settings.classifier_model_path.exists(),
        },
    }
