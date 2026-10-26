"""The optional ngrok tunnel opened by the app lifespan.

No network: a fake `ngrok` module stands in for the real one. Like ngrok
1.4.0 inside a running event loop, its `forward`/`connect` and `disconnect`
return pending Tasks rather than results, which is what the lifespan must
await.
"""

import asyncio
import dataclasses
import sys
import types

import pytest
from loguru import logger

from app import main

TOKEN = "fake-token-1234567890"
URL = "https://zmen-dev.ngrok.app"


class FakeListener:
    def url(self) -> str:
        return URL


def fake_ngrok(fail: bool = False, fail_disconnect: bool = False) -> types.ModuleType:
    module = types.ModuleType("ngrok")
    module.calls = []

    async def _forward(**options):
        if fail:
            raise ValueError(f"authentication failed for token {TOKEN}")
        return FakeListener()

    async def _disconnect(url):
        module.calls.append(("disconnect", url))
        if fail_disconnect:
            raise RuntimeError(f"session closed for token {TOKEN}")

    def forward(addr=None, proto=None, **options):
        module.calls.append(("forward", addr))
        return asyncio.ensure_future(_forward(**options))

    def disconnect(url=None):
        return asyncio.ensure_future(_disconnect(url))

    module.forward = forward
    module.connect = forward
    module.disconnect = disconnect
    module.set_auth_token = lambda token: module.calls.append(("token",))
    return module


@pytest.fixture
def logs():
    messages: list[str] = []
    sink = logger.add(lambda message: messages.append(str(message)), level="DEBUG")
    yield messages
    logger.remove(sink)


@pytest.fixture(autouse=True)
def no_models(monkeypatch):
    monkeypatch.setattr(main, "warm_up", lambda: {})


def use_settings(monkeypatch, **overrides):
    monkeypatch.setattr(
        main, "settings", dataclasses.replace(main.settings, **overrides)
    )


def run_lifespan() -> None:
    async def scenario():
        async with main.lifespan(main.app):
            pass

    asyncio.run(scenario())


def test_logs_the_real_tunnel_url(monkeypatch, logs):
    ngrok = fake_ngrok()
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    use_settings(monkeypatch, enable_ngrok=True, ngrok_auth_token=TOKEN)

    run_lifespan()

    text = "".join(logs)
    assert f"ngrok tunnel live at {URL}" in text
    assert "Task" not in text


def test_failure_is_logged_without_the_token_and_startup_completes(
    monkeypatch, logs
):
    ngrok = fake_ngrok(fail=True)
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    use_settings(monkeypatch, enable_ngrok=True, ngrok_auth_token=TOKEN)

    run_lifespan()

    text = "".join(logs)
    assert "ValueError" in text
    assert "authentication failed" in text
    assert TOKEN not in text
    assert "ngrok tunnel live" not in text
    assert ("disconnect", URL) not in ngrok.calls


def test_shutdown_disconnects_the_opened_tunnel_once(monkeypatch, logs):
    ngrok = fake_ngrok()
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    use_settings(monkeypatch, enable_ngrok=True, ngrok_auth_token=TOKEN)

    run_lifespan()

    assert [call for call in ngrok.calls if call[0] == "disconnect"] == [
        ("disconnect", URL)
    ]


def test_disconnect_failure_is_logged_without_the_token_and_shutdown_completes(
    monkeypatch, logs
):
    ngrok = fake_ngrok(fail_disconnect=True)
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    use_settings(monkeypatch, enable_ngrok=True, ngrok_auth_token=TOKEN)

    run_lifespan()

    text = "".join(logs)
    assert ("disconnect", URL) in ngrok.calls
    assert "ngrok disconnect failed (RuntimeError: session closed" in text
    assert TOKEN not in text


@pytest.mark.parametrize(
    "overrides",
    [
        {"enable_ngrok": False, "ngrok_auth_token": TOKEN},
        {"enable_ngrok": True, "ngrok_auth_token": None},
    ],
    ids=["disabled", "no-token"],
)
def test_ngrok_is_never_imported_when_off(monkeypatch, logs, overrides):
    monkeypatch.delitem(sys.modules, "ngrok", raising=False)
    use_settings(monkeypatch, **overrides)

    run_lifespan()

    assert "ngrok" not in sys.modules
