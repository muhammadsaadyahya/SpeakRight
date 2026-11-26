"""Google Gemini LLM: live-interviewer fallback (v1) and, from week 3, the report.

The key goes in the `x-goog-api-key` HEADER, not in the `?key=` URL query
that many examples use. URLs end up in error messages and logs; headers don't.
"""

from __future__ import annotations

import json

import httpx
from pydantic import ValidationError

from app.core.errors import Capability, ProviderAuthError, ProviderBadResponseError
from app.providers.base import T
from app.providers.http_errors import network_errors, raise_for_provider_status
from app.providers.json_schema import strict_schema

# Google reports a bad key as HTTP 400 (INVALID_ARGUMENT) with this reason,
# not as 401. Found by calling the real API in week 1.
_GOOGLE_KEY_REASONS = {"API_KEY_INVALID", "API_KEY_EXPIRED"}


def raise_for_gemini_status(resp: httpx.Response, capability: Capability) -> None:
    if resp.status_code == 400:
        try:
            details = resp.json().get("error", {}).get("details", [])
            reasons = {d.get("reason") for d in details if isinstance(d, dict)}
        except ValueError:
            reasons = set()
        if reasons & _GOOGLE_KEY_REASONS:
            raise ProviderAuthError("gemini", capability, "HTTP 400 key invalid")
    raise_for_provider_status(resp, "gemini", capability)


class GeminiLlm:
    name = "gemini"

    def __init__(
        self,
        api_key: str,
        client: httpx.AsyncClient,
        base_url: str,
        model: str,
        capability: Capability,
        timeout_s: float,
        thinking_level: str | None = "minimal",
    ):
        self._key = api_key
        self._client = client
        self._base = base_url
        self.model = model
        self.capability = capability
        self._timeout = timeout_s
        self._thinking = thinking_level

    def _headers(self) -> dict[str, str]:
        return {"x-goog-api-key": self._key}

    async def generate_json(self, system: str, user: str, schema: type[T], max_tokens: int,
                            temperature: float) -> T:
        gen: dict = {
            "responseMimeType": "application/json",
            "responseJsonSchema": strict_schema(schema),  # same JSON Schema Groq gets
            "maxOutputTokens": max_tokens,
            "temperature": temperature,
        }
        if self._thinking:
            gen["thinkingConfig"] = {"thinkingLevel": self._thinking}
        body = {
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": [{"role": "user", "parts": [{"text": user}]}],
            "generationConfig": gen,
        }
        async with network_errors(self.name, self.capability):
            resp = await self._client.post(f"{self._base}/models/{self.model}:generateContent",
                                           headers=self._headers(), json=body, timeout=self._timeout)
        raise_for_gemini_status(resp, self.capability)
        try:
            cand = resp.json()["candidates"][0]
            text = "".join(p.get("text", "") for p in cand["content"]["parts"] if not p.get("thought"))
            return schema.model_validate(json.loads(text))
        except (KeyError, IndexError, ValueError, ValidationError):
            raise ProviderBadResponseError(self.name, self.capability, "invalid JSON reply") from None

    async def verify(self) -> None:
        async with network_errors(self.name, self.capability):
            resp = await self._client.get(f"{self._base}/models", params={"pageSize": 1},
                                          headers=self._headers(), timeout=self._timeout)
        raise_for_gemini_status(resp, self.capability)
