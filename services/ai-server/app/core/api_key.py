"""Lightweight shared-secret guard.

There are no user accounts in this product — it is a stateless screening tool,
not an app with logins. The AI server still runs on a public free-tier host, so
a single shared API key (baked into the Flutter build, sent as a header) keeps
random internet traffic from burning the free CPU quota. This is abuse
prevention, not authentication — anyone with the app has the key.
"""

from fastapi import Depends, HTTPException, Security, status
from fastapi.security import APIKeyHeader

from .settings import get_settings

_header = APIKeyHeader(name="X-API-Key", auto_error=False)


def require_api_key(key: str | None = Security(_header)) -> None:
    settings = get_settings()

    if not settings.require_api_key:
        return

    if not settings.api_key:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="API_KEY is not configured on the server",
        )

    if key != settings.api_key:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing API key",
        )


ApiKeyDep = Depends(require_api_key)
