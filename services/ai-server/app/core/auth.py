"""Firebase ID token verification.

The AI server is public on the internet (Hugging Face Spaces), so every
inference route requires a Firebase ID token minted by the mobile app. This
keeps the free CPU quota from being burned by strangers and ties each request
to a user for rate limiting.

Verification is done against Google's public certs directly rather than via the
firebase-admin SDK, to keep the dependency footprint small enough for a free
container.
"""

import time

import httpx
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import jwt
from jose.exceptions import JWTError

from .settings import get_settings

_CERT_URL = (
    "https://www.googleapis.com/robot/v1/metadata/x509/"
    "securetoken@system.gserviceaccount.com"
)
_ISSUER_PREFIX = "https://securetoken.google.com/"

_bearer = HTTPBearer(auto_error=False)
_cert_cache: dict[str, str] = {}
_cert_expiry = 0.0


async def _public_keys() -> dict[str, str]:
    global _cert_cache, _cert_expiry
    if _cert_cache and time.time() < _cert_expiry:
        return _cert_cache

    async with httpx.AsyncClient(timeout=10) as client:
        response = await client.get(_CERT_URL)
        response.raise_for_status()
        _cert_cache = response.json()

    # Respect the Cache-Control max-age Google sends; fall back to one hour.
    cache_control = response.headers.get("cache-control", "")
    max_age = 3600
    for part in cache_control.split(","):
        if "max-age" in part:
            try:
                max_age = int(part.split("=")[1])
            except (IndexError, ValueError):
                pass
    _cert_expiry = time.time() + max_age
    return _cert_cache


async def current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> dict:
    settings = get_settings()

    if not settings.require_auth:
        return {"uid": "anonymous", "email": None}

    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing bearer token",
        )

    if not settings.firebase_project_id:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="FIREBASE_PROJECT_ID is not configured",
        )

    token = credentials.credentials
    try:
        header = jwt.get_unverified_header(token)
        keys = await _public_keys()
        key = keys.get(header.get("kid", ""))
        if key is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Unknown token signing key",
            )

        claims = jwt.decode(
            token,
            key,
            algorithms=["RS256"],
            audience=settings.firebase_project_id,
            issuer=f"{_ISSUER_PREFIX}{settings.firebase_project_id}",
        )
    except JWTError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired token",
        ) from exc

    return {"uid": claims.get("sub"), "email": claims.get("email")}
