"""QA2 checks for the ELE-131 follow-up: the ngrok disconnect-failure warning
redacts the auth token, like the startup failure path.

No network: a fake `ngrok` module stands in for the real one. Its
`disconnect` returns a pending Task, as ngrok 1.4.0 does in a running loop.
"""

import asyncio
import dataclasses
import os
import sys
import types

import pytest
from loguru import logger

os.environ.setdefault("REQUIRE_API_KEY", "false")

from app import main  # noqa: E402

TOKEN = "qa2-b-secret-token-1122334455"
URL = "https://qa2b-zmen.ngrok.app"


def fake_ngrok(disconnect_message: str) -> types.ModuleType:
    module = types.ModuleType("ngrok")
    module.calls = []

    class Listener:
        def url(self) -> str:
            return URL

    async def _forward():
        return Listener()

    async def _disconnect(url):
        module.calls.append(("disconnect", url))
        raise OSError(disconnect_message)

    module.set_auth_token = lambda token: module.calls.append(("token", token))
    module.forward = lambda **options: asyncio.ensure_future(_forward())
    module.disconnect = lambda url=None: asyncio.ensure_future(_disconnect(url))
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


def run_with(monkeypatch, ngrok) -> None:
    monkeypatch.setitem(sys.modules, "ngrok", ngrok)
    monkeypatch.setattr(
        main,
        "settings",
        dataclasses.replace(
            main.settings, enable_ngrok=True, ngrok_auth_token=TOKEN
        ),
    )

    async def scenario():
        async with main.lifespan(main.app):
            pass

    asyncio.run(scenario())  # must not raise


def warnings_of(records) -> list[str]:
    return [m for level, m in records if level == "WARNING"]


def test_token_in_the_disconnect_error_is_redacted(monkeypatch, records):
    ngrok = fake_ngrok(f"session closed for {TOKEN}")

    run_with(monkeypatch, ngrok)

    assert ("disconnect", URL) in ngrok.calls
    assert warnings_of(records) == [
        "ngrok disconnect failed (OSError: session closed for <redacted>)"
    ]
    assert not [m for m in (m for _, m in records) if TOKEN in m]
    assert not [m for level, m in records if level == "ERROR"]


def test_every_occurrence_of_the_token_is_redacted(monkeypatch, records):
    ngrok = fake_ngrok(f"{TOKEN} rejected; token={TOKEN}")

    run_with(monkeypatch, ngrok)

    assert warnings_of(records) == [
        "ngrok disconnect failed (OSError: <redacted> rejected; token=<redacted>)"
    ]


def test_an_error_without_the_token_is_logged_unchanged(monkeypatch, records):
    ngrok = fake_ngrok("connection reset by peer")

    run_with(monkeypatch, ngrok)

    assert warnings_of(records) == [
        "ngrok disconnect failed (OSError: connection reset by peer)"
    ]
