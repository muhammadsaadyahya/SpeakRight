"""Test helpers. No test calls a real provider: httpx.MockTransport plays
Groq/Gemini, so tests are free, fast and need no keys (TRD §10)."""

from __future__ import annotations

from collections.abc import Callable

import httpx
import pytest
from fastapi.testclient import TestClient

from app.api.deps import get_http_client
from app.core.config import Settings
from app.main import create_app

Handler = Callable[[httpx.Request], httpx.Response]


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.fixture
def settings() -> Settings:
    # _env_file=None: tests never read the developer's real .env
    # indic_tts_preload=False: tests never download the Indian voice model
    return Settings(_env_file=None, indic_tts_preload=False)


@pytest.fixture
def make_client(settings):
    """make_client(handler) -> (TestClient, list of requests the 'providers' received)."""
    clients: list[TestClient] = []

    def _make(handler: Handler) -> tuple[TestClient, list[httpx.Request]]:
        seen: list[httpx.Request] = []

        def recording(request: httpx.Request) -> httpx.Response:
            seen.append(request)
            return handler(request)

        app = create_app(settings)
        mock = httpx.AsyncClient(transport=httpx.MockTransport(recording))
        app.dependency_overrides[get_http_client] = lambda: mock
        from app.core.config import get_settings

        app.dependency_overrides[get_settings] = lambda: settings
        tc = TestClient(app)
        clients.append(tc)
        return tc, seen

    yield _make
    for tc in clients:
        tc.close()


def ok_handler(request: httpx.Request) -> httpx.Response:
    return httpx.Response(200, json={"data": [], "models": []})


GROQ_KEY = "gsk_unitTestKey1234567890"
GEMINI_KEY = "AIzaUnitTestKey1234567890"


def key_headers(*caps: str, groq: str = GROQ_KEY, gemini: str = GEMINI_KEY) -> dict[str, str]:
    """v1 header pairs: stt/live = groq, fallback/report = gemini."""
    table = {
        "stt": ("X-STT", "groq", groq),
        "live_llm": ("X-Live-LLM", "groq", groq),
        "live_llm_fallback": ("X-Live-LLM-Fallback", "gemini", gemini),
        "report_llm": ("X-Report-LLM", "gemini", gemini),
    }
    out = {}
    for cap in caps:
        prefix, provider, key = table[cap]
        out[f"{prefix}-Provider"] = provider
        out[f"{prefix}-Key"] = key
    return out
