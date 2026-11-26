"""Google Gemini LLM (TRD §3.1).

Week 1: verify() only. generate_json() arrives in week 2 with the
interview engine.

The key goes in the `x-goog-api-key` HEADER, not in the `?key=` URL query
that many examples use. URLs end up in error messages and logs; headers don't.
"""

from __future__ import annotations

from typing import Literal

import httpx
from pydantic import BaseModel

from app.core.config import Settings
from app.core.errors import ProviderAuthError
from app.providers.http_errors import network_errors, raise_for_provider_status

# Google reports a bad key as HTTP 400 (INVALID_ARGUMENT) with this reason,
# not as 401. Found by calling the real API in week 1.
_GOOGLE_KEY_REASONS = {"API_KEY_INVALID", "API_KEY_EXPIRED"}


def raise_for_gemini_status(resp: httpx.Response) -> None:
    if resp.status_code == 400:
        try:
            details = resp.json().get("error", {}).get("details", [])
            reasons = {d.get("reason") for d in details if isinstance(d, dict)}
        except ValueError:
            reasons = set()
        if reasons & _GOOGLE_KEY_REASONS:
            raise ProviderAuthError("gemini", "llm", "HTTP 400 key invalid")
    raise_for_provider_status(resp, "gemini", "llm")


class GeminiLlm:
    name = "gemini"

    def __init__(self, api_key: str, client: httpx.AsyncClient, settings: Settings):
        self._key = api_key
        self._client = client
        self._settings = settings

    def _headers(self) -> dict[str, str]:
        return {"x-goog-api-key": self._key}

    async def verify(self) -> None:
        async with network_errors(self.name, "llm"):
            resp = await self._client.get(
                f"{self._settings.gemini_base_url}/models",
                params={"pageSize": 1},
                headers=self._headers(),
                timeout=self._settings.provider_timeout_s,
            )
        raise_for_gemini_status(resp)

    async def generate_json(
        self,
        system: str,
        user: str,
        schema: type[BaseModel],
        model_tier: Literal["fast", "smart"],
        max_tokens: int,
    ) -> BaseModel:
        raise NotImplementedError("Week 2: interview engine")
