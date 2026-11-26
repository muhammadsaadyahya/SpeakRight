"""Error types and the JSON error format (TRD §6.4).

Provider errors are OUR exceptions with OUR messages. We never copy a
provider's error text or an httpx exception string into a response,
because either could contain request details.
"""

from __future__ import annotations

from typing import Literal

Capability = Literal["stt", "llm"]


class ProviderError(Exception):
    """Base class. `provider` is e.g. 'groq'; `capability` is 'stt' or 'llm'."""

    def __init__(self, provider: str, capability: Capability, detail: str = ""):
        self.provider = provider
        self.capability = capability
        self.detail = detail  # safe, short, written by us (e.g. "HTTP 401")
        super().__init__(f"{provider} {capability}: {detail}")


class ProviderAuthError(ProviderError):
    """Key missing, invalid or not allowed (HTTP 401/403)."""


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
    ):
        self.status = status
        self.code = code
        self.message = message
        self.provider = provider
        self.retry_after_s = retry_after_s
        super().__init__(code)

    def body(self) -> dict:
        return {
            "error": {
                "code": self.code,
                "message": self.message,
                "provider": self.provider,
                "retry_after_s": self.retry_after_s,
            }
        }


_PROVIDER_LABEL = {"groq": "Groq", "gemini": "Gemini"}


def to_api_error(err: ProviderError) -> ApiError:
    """Map a provider error to an API error the app can show to the user."""
    cap = err.capability.upper()  # STT / LLM
    label = _PROVIDER_LABEL.get(err.provider, err.provider)
    if isinstance(err, ProviderAuthError):
        return ApiError(401, f"{cap}_KEY_INVALID", f"{label} rejected the key.", err.provider)
    if isinstance(err, ProviderRateLimitError):
        return ApiError(
            429,
            f"{cap}_RATE_LIMITED",
            f"{label} rate limit reached. Try again shortly.",
            err.provider,
            err.retry_after_s,
        )
    if isinstance(err, ProviderRequestError) and err.capability == "stt":
        return ApiError(400, "BAD_AUDIO", f"{label} couldn't process the audio.", err.provider)
    return ApiError(502, "PROVIDER_UNAVAILABLE", f"{label} is unavailable right now.", err.provider)
