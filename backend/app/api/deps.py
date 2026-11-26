"""Shared FastAPI dependencies.

Key headers (TRD §6, §8): X-STT-Key carries the Groq key, X-LLM-Key the
Gemini key. Each dependency registers the key for log redaction as soon as
it's read, and hands it straight to a provider for this request only.
"""

from __future__ import annotations

from typing import Annotated

import httpx
from fastapi import Header, Request

from app.core.redaction import register_secret


async def get_http_client(request: Request) -> httpx.AsyncClient:
    """One shared connection pool (created at startup). It holds no keys."""
    return request.app.state.http


def _clean(value: str | None) -> str | None:
    if value is None:
        return None
    value = value.strip()
    return value or None


async def get_stt_key(
    x_stt_key: Annotated[str | None, Header(alias="X-STT-Key")] = None,
) -> str | None:
    register_secret(x_stt_key)
    return _clean(x_stt_key)


async def get_llm_key(
    x_llm_key: Annotated[str | None, Header(alias="X-LLM-Key")] = None,
) -> str | None:
    register_secret(x_llm_key)
    return _clean(x_llm_key)
