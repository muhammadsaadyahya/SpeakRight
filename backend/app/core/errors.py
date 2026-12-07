"""Error types and the JSON error format (TRD §6.4).

Provider errors are OUR exceptions with OUR messages. We never copy a
provider's error text or an httpx exception string into a response,
because either could contain request details.
"""

from __future__ import annotations

import logging
from typing import Literal

# One per job the user brings a key for (TRD §6, header pairs X-<Cap>-Provider / X-<Cap>-Key).
Capability = Literal["stt", "live_llm", "live_llm_fallback", "report_llm", "report_llm_fallback", "tts"]

CAPABILITY_LABEL = {
    "stt": "transcription",
    "live_llm": "live interviewer",
    "live_llm_fallback": "backup interviewer",
    "report_llm": "report",
    "report_llm_fallback": "backup report",
    "tts": "interviewer voice",
}
PROVIDER_LABEL = {"groq": "Groq", "gemini": "Gemini", "indic": "The Indian voice"}


class ProviderError(Exception):
    """Base class. `provider` is e.g. 'groq'; `capability` is the job it was doing."""

    def __init__(self, provider: str, capability: Capability, detail: str = ""):
        self.provider = provider
        self.capability = capability
        self.detail = detail  # safe, short, written by us (e.g. "HTTP 401")
        super().__init__(f"{provider} {capability}: {detail}")


class ProviderAuthError(ProviderError):
    """Key missing, invalid or not allowed (HTTP 401/403, or Google's 400 API_KEY_INVALID)."""


class ProviderRateLimitError(ProviderError):
    def __init__(self, provider: str, capability: Capability, retry_after_s: float | None):
        self.retry_after_s = retry_after_s
        super().__init__(provider, capability, "rate limited")


class ProviderUnavailableError(ProviderError):
    """Timeout, connection error or provider 5xx."""


class ProviderRequestError(ProviderError):
    """Provider said our request was bad (other 4xx), e.g. unreadable audio."""


class ProviderBadResponseError(ProviderError):
    """Provider answered 200 but the body wasn't what we expected."""


class ApiError(Exception):
    """An error we return to the app in the standard format."""

    def __init__(
        self,
        status: int,
        code: str,
        message: str,
        provider: str | None = None,
        retry_after_s: float | None = None,
        capability: str | None = None,
    ):
        self.status = status
        self.code = code
        self.message = message
        self.provider = provider
        self.retry_after_s = retry_after_s
        self.capability = capability
        super().__init__(code)

    def body(self) -> dict:
        return {
            "error": {
                "code": self.code,
                "message": self.message,
                "provider": self.provider,
                "capability": self.capability,
                "retry_after_s": self.retry_after_s,
            }
        }


def error_code(capability: str, suffix: str) -> str:
    return f"{capability.upper()}_{suffix}"  # e.g. LIVE_LLM_KEY_INVALID


def to_api_error(err: ProviderError) -> ApiError:
    """Map a provider error to an API error the app can show to the user."""
    # Safe: provider, job, our own short detail ("HTTP 503", "timeout"). Never keys or bodies.
    logging.getLogger("speakright.provider").warning(
        "%s %s failed: %s (%s)", err.provider, err.capability, type(err).__name__, err.detail
    )
    cap = err.capability
    who = PROVIDER_LABEL.get(err.provider, err.provider)
    job = CAPABILITY_LABEL.get(cap, cap)
    if isinstance(err, ProviderAuthError):
        return ApiError(401, error_code(cap, "KEY_INVALID"), f"{who} rejected the {job} key.",
                        err.provider, capability=cap)
    if isinstance(err, ProviderRateLimitError):
        return ApiError(429, error_code(cap, "RATE_LIMITED"),
                        f"{who} rate limit reached ({job}). Try again shortly.",
                        err.provider, err.retry_after_s, capability=cap)
    if isinstance(err, ProviderRequestError) and cap == "stt":
        return ApiError(400, "BAD_AUDIO", f"{who} couldn't process the audio.", err.provider, capability=cap)
    return ApiError(502, "PROVIDER_UNAVAILABLE", f"{who} ({job}) is unavailable right now.",
                    err.provider, capability=cap)
