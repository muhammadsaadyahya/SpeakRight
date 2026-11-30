"""Shared FastAPI dependencies.

Key headers (TRD §6, §8): one PAIR per capability, so the backend never
guesses which provider a key belongs to:

    X-STT-Provider               / X-STT-Key                (v1: groq)
    X-Live-LLM-Provider          / X-Live-LLM-Key           (v1: groq)
    X-Live-LLM-Fallback-Provider / X-Live-LLM-Fallback-Key  (v1: gemini)
    X-Report-LLM-Provider        / X-Report-LLM-Key         (v1: gemini)

Each endpoint asks only for the capabilities it uses (transcribe → STT only,
report → report only). Every key is registered for log redaction the moment
it's read, and handed straight to a provider for this request only.
"""

from __future__ import annotations

from dataclasses import dataclass

import httpx
from fastapi import Request

from app.core.errors import ApiError, Capability, error_code
from app.core.redaction import register_secret

# Which providers we support for each job in v1.
SUPPORTED: dict[Capability, set[str]] = {
    "tts": {"gemini"},  # premium natural voice (week 4); the phone voice is the free default
    "stt": {"groq"},
    "live_llm": {"groq", "gemini"},  # gemini when the user picks "Deep Gemini"
    "live_llm_fallback": {"gemini", "groq"},
    "report_llm": {"gemini"},
    "report_llm_fallback": {"groq"},  # week 3: Groq writes the report if Gemini fails
}

_HEADER_PREFIX: dict[Capability, str] = {
    "tts": "X-TTS",
    "stt": "X-STT",
    "live_llm": "X-Live-LLM",
    "live_llm_fallback": "X-Live-LLM-Fallback",
    "report_llm": "X-Report-LLM",
    "report_llm_fallback": "X-Report-LLM-Fallback",
}


@dataclass(frozen=True)
class Creds:
    capability: Capability
    provider: str
    key: str

    def __repr__(self) -> str:  # never print the key, even by accident
        return f"Creds({self.capability}, {self.provider}, key=***)"


async def get_http_client(request: Request) -> httpx.AsyncClient:
    """One shared connection pool (created at startup). It holds no keys."""
    return request.app.state.http


def read_creds(request: Request, capability: Capability, required: bool) -> Creds | None:
    prefix = _HEADER_PREFIX[capability]
    raw_key = request.headers.get(f"{prefix}-Key")
    register_secret(raw_key)  # before any validation can log anything
    key = (raw_key or "").strip()
    provider = (request.headers.get(f"{prefix}-Provider") or "").strip().lower()
    if not key:
        if required:
            raise ApiError(401, error_code(capability, "KEY_MISSING"),
                           f"Missing {prefix}-Key header.", capability=capability)
        return None
    if provider not in SUPPORTED[capability]:
        raise ApiError(422, "UNSUPPORTED_PROVIDER",
                       f"{prefix}-Provider must be one of: {', '.join(sorted(SUPPORTED[capability]))}.",
                       capability=capability)
    return Creds(capability, provider, key)


def creds(capability: Capability, required: bool = True):
    """Dependency factory: Depends(creds("stt"))."""

    async def _dep(request: Request) -> Creds | None:
        return read_creds(request, capability, required)

    return _dep
