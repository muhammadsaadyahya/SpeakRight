"""Turn HTTP status codes and httpx failures into our provider errors.

We look only at the status code and the Retry-After header. We never put
the provider's response body or the httpx exception text into our error,
since either could contain request details.
"""

from __future__ import annotations

from contextlib import asynccontextmanager

import httpx

from app.core.errors import (
    Capability,
    ProviderAuthError,
    ProviderRateLimitError,
    ProviderRequestError,
    ProviderUnavailableError,
)


def _retry_after(resp: httpx.Response) -> float | None:
    value = resp.headers.get("retry-after")
    try:
        return float(value) if value is not None else None
    except ValueError:
        return None


def raise_for_provider_status(resp: httpx.Response, provider: str, capability: Capability) -> None:
    code = resp.status_code
    if code < 400:
        return
    if code in (401, 403):
        raise ProviderAuthError(provider, capability, f"HTTP {code}")
    if code == 429:
        raise ProviderRateLimitError(provider, capability, _retry_after(resp))
    if code >= 500:
        raise ProviderUnavailableError(provider, capability, f"HTTP {code}")
    raise ProviderRequestError(provider, capability, f"HTTP {code}")


@asynccontextmanager
async def network_errors(provider: str, capability: Capability):
    """Map timeouts / connection failures without leaking exception text."""
    try:
        yield
    except httpx.TimeoutException:
        raise ProviderUnavailableError(provider, capability, "timeout") from None
    except httpx.TransportError:
        raise ProviderUnavailableError(provider, capability, "network error") from None
