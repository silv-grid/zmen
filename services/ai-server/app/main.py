from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from loguru import logger

from .core.models import current_model_status, warm_up
from .core.settings import get_settings
from .routes import zmen_pro

settings = get_settings()


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Load the models before the first request rather than during it — on a
    # free-tier host that moves the TensorFlow import out of the user's
    # first scan and into the cold start they are already waiting through.
    for name, state in warm_up().items():
        if state == "ready":
            logger.info(f"{name}: ready")
        else:
            logger.warning(f"{name}: {state}")

    if not (settings.enable_ngrok and settings.ngrok_auth_token):
        yield
        return

    # Inside a running event loop ngrok 1.4.0 returns pending Tasks from
    # `forward` and `disconnect`, so both must be awaited to get the URL and
    # to see a failure at all.
    tunnel_url = None
    try:
        import ngrok

        logger.info("Opening ngrok tunnel")
        ngrok.set_auth_token(settings.ngrok_auth_token)
        listener = await ngrok.forward(
            addr=settings.port, domain=settings.ngrok_domain, proto="http"
        )
        tunnel_url = listener.url()
        logger.info(f"ngrok tunnel live at {tunnel_url}")
    except Exception as exc:
        # A bad token or unreserved domain must not stop the server: it keeps
        # serving on the local port. The token is scrubbed in case the error
        # message echoes it.
        reason = str(exc).replace(settings.ngrok_auth_token, "<redacted>")
        logger.error(
            f"ngrok tunnel failed ({type(exc).__name__}: {reason}); "
            "serving locally only"
        )

    try:
        yield
    finally:
        if tunnel_url:
            logger.info("Closing ngrok tunnel")
            try:
                await ngrok.disconnect(tunnel_url)
            except Exception as exc:
                reason = str(exc).replace(settings.ngrok_auth_token, "<redacted>")
                logger.warning(
                    f"ngrok disconnect failed ({type(exc).__name__}: {reason})"
                )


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

    Re-reads the loader state on every call rather than serving the startup
    snapshot. `lru_cache` does not cache exceptions, so a model that failed at
    warm-up is retried on its next use and can become ready later; a frozen
    snapshot would keep reporting the stale verdict for the life of the
    process.
    """
    status = current_model_status()

    # `all()` over an empty mapping is True, which would report a server that
    # has loaded nothing as "ok" — and both the Docker HEALTHCHECK and the
    # Flutter client read that as ready.
    ready = bool(status) and all(state == "ready" for state in status.values())

    return {
        "status": "ok" if ready else "degraded",
        "models": status,
    }
