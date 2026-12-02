"""QA2 checks for ELE-131: the ngrok tunnel opened by the app lifespan.

No network: a fake `ngrok` module stands in for the real one. Like ngrok
1.4.0 inside a running event loop, its `forward` and `disconnect` return
pending Tasks, so a lifespan that forgets to await them logs a Task, loses
the error and never closes the tunnel.
"""

import asyncio
import dataclasses
import os
import re
import sys
import types

import pytest
from loguru import logger

os.environ.setdefault("REQUIRE_API_KEY", "false")

from fastapi.testclient import TestClient  # noqa: E402

from app import main  # noqa: E402

TOKEN = "qa2-secret-token-0987654321"
URL = "https://qa2-zmen.ngrok.app"


def fake_ngrok(
    token_error: bool = False,
    forward_error: bool = False,
    disconnect_error: bool = False,
) -> types.ModuleType:
    module = types.ModuleType("ngrok")
    module.calls = []

    class Listener:
        def url(self) -> str:
            return URL

    def set_auth_token(token):
        module.calls.append(("token", token))
        if token_error:
            raise RuntimeError(f"invalid authtoken {token}")

    async def _forward():
        if forward_error:
            raise ConnectionError(f"domain not reserved for {TOKEN}")
        return Listener()

    def forward(**options):
        module.calls.append(("forward", options))
        return asyncio.ensure_future(_forward())

    async def _disconnect(url):
        module.calls.append(("disconnect", url))
        if disconnect_error:
            raise OSError(f"session closed for {TOKEN}")

    def disconnect(url=None):
        return asyncio.ensure_future(_disconnect(url))

    module.set_auth_token = set_auth_token
    module.forward = forward
    module.connect = forward
    module.disconnect = disconnect
    return module


@pytest.fixture
def records():
    captured: list[tuple[str, str]] = []
    sink = logger.add(
        lambda message: captured.append(
            (message.record["level"].name, message.record["message"])
        ),
        level="DEBUG",
    )
    yield captured
    logger.remove(sink)


@pytest.fixture(autouse=True)
def no_models(monkeypatch):
    monkeypatch.setattr(main, "warm_up", lambda: {})


def tunnel_on(monkeypatch, ngrok, **overrides):
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    monkeypatch.setattr(
        main,
        "settings",
        dataclasses.replace(
            main.settings, enable_ngrok=True, ngrok_auth_token=TOKEN, **overrides
        ),
    )


def run_lifespan(body=None) -> None:
    async def scenario():
        async with main.lifespan(main.app):
            if body:
                body()

    asyncio.run(scenario())


def text_of(records) -> str:
    return "\n".join(message for _, message in records)


def test_logged_url_is_the_https_string_from_the_listener(monkeypatch, records):
    ngrok = fake_ngrok()
    tunnel_on(monkeypatch, ngrok, port=8123, ngrok_domain="qa2-zmen.ngrok.app")

    run_lifespan()

    live = [m for _, m in records if m.startswith("ngrok tunnel live at ")]
    assert live == [f"ngrok tunnel live at {URL}"]
    assert re.fullmatch(r"ngrok tunnel live at https://\S+", live[0])
    forward = [options for name, options in ngrok.calls if name == "forward"]
    assert forward == [
        {"addr": 8123, "domain": "qa2-zmen.ngrok.app", "proto": "http"}
    ]


def test_set_auth_token_failure_is_redacted_and_startup_completes(
    monkeypatch, records
):
    ngrok = fake_ngrok(token_error=True)
    tunnel_on(monkeypatch, ngrok)

    run_lifespan()

    text = text_of(records)
    errors = [m for level, m in records if level == "ERROR"]
    assert len(errors) == 1
    assert "RuntimeError" in errors[0]
    assert "invalid authtoken <redacted>" in errors[0]
    assert TOKEN not in text
    assert not [call for call in ngrok.calls if call[0] in ("forward", "disconnect")]
    assert "Closing ngrok tunnel" not in text


def test_missing_ngrok_package_is_logged_and_serving_continues(
    monkeypatch, records
):
    tunnel_on(monkeypatch, fake_ngrok())
    # A None entry makes `import ngrok` raise ModuleNotFoundError.
    monkeypatch.setitem(sys.modules, "ngrok", None)

    run_lifespan()

    errors = [m for level, m in records if level == "ERROR"]
    assert len(errors) == 1
    assert "ModuleNotFoundError" in errors[0]
    assert "serving locally only" in errors[0]


def test_disconnect_failure_is_a_warning_and_shutdown_completes(
    monkeypatch, records
):
    ngrok = fake_ngrok(disconnect_error=True)
    tunnel_on(monkeypatch, ngrok)

    run_lifespan()  # must not raise

    assert ("disconnect", URL) in ngrok.calls
    warnings = [m for level, m in records if level == "WARNING"]
    assert any("ngrok disconnect failed (OSError" in m for m in warnings)
    assert not [m for level, m in records if level == "ERROR"]


def test_tunnel_is_closed_even_when_the_app_body_raises(monkeypatch, records):
    ngrok = fake_ngrok()
    tunnel_on(monkeypatch, ngrok)

    def crash():
        raise KeyboardInterrupt

    with pytest.raises(KeyboardInterrupt):
        run_lifespan(crash)

    assert ("disconnect", URL) in ngrok.calls


def test_http_app_still_serves_when_the_tunnel_fails(monkeypatch, records):
    ngrok = fake_ngrok(forward_error=True)
    tunnel_on(monkeypatch, ngrok)

    with TestClient(main.app) as client:
        health = client.get("/health")
        docs = client.get("/docs")

    assert health.status_code == 200
    assert health.json()["status"] in ("ok", "degraded")
    assert docs.status_code == 200
    text = text_of(records)
    assert "ConnectionError" in text
    assert TOKEN not in text
    assert not [call for call in ngrok.calls if call[0] == "disconnect"]
