"""Groq chat LLM, used for the live interviewer (week 2 decision).

gpt-oss-120b is a REASONING model: it "thinks" before answering, and the
thinking also uses output tokens. So: reasoning_effort=low (higher adds
latency), and max_tokens leaves room for the thinking plus the short reply,
otherwise the reply can come back empty (seen in week-2 benchmarks).
"""

from __future__ import annotations

import json
import logging

import httpx
from pydantic import ValidationError

from app.core.errors import Capability, ProviderBadResponseError
from app.providers.base import T
from app.providers.http_errors import network_errors, raise_for_provider_status
from app.providers.json_schema import strict_schema

# Thinking uses output tokens too. Measured week 2: "high" reasoning used 774-1401 tokens
# for one short reply; with only 560 in total Groq returned 400 json_validate_failed
# (the "Deep" interviewer never worked). So the headroom depends on the effort.
log = logging.getLogger("speakright.llm")

REASONING_HEADROOM_TOKENS = {"none": 0, "low": 400, "medium": 1500, "high": 3800}


class GroqLlm:
    name = "groq"

    def __init__(
        self,
        api_key: str,
        client: httpx.AsyncClient,
        base_url: str,
        model: str,
        capability: Capability,
        timeout_s: float,
        reasoning_effort: str | None = "low",
    ):
        self._key = api_key
        self._client = client
        self._base = base_url
        self.model = model
        self.capability = capability
        self._timeout = timeout_s
        self._effort = reasoning_effort

    def _headers(self) -> dict[str, str]:
        return {"Authorization": f"Bearer {self._key}"}  # header, never URL

    async def generate_json(self, system: str, user: str, schema: type[T], max_tokens: int,
                            temperature: float) -> T:
        body: dict = {
            "model": self.model,
            "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}],
            "max_tokens": max_tokens + REASONING_HEADROOM_TOKENS.get(self._effort or "none", 400),
            "temperature": temperature,
            "response_format": {
                "type": "json_schema",
                "json_schema": {"name": schema.__name__, "strict": True, "schema": strict_schema(schema)},
            },
        }
        if self._effort:  # gpt-oss: "low"; qwen: "none" (from config)
            body["reasoning_effort"] = self._effort
        async with network_errors(self.name, self.capability):
            resp = await self._client.post(f"{self._base}/chat/completions", headers=self._headers(),
                                           json=body, timeout=self._timeout)
        raise_for_provider_status(resp, self.name, self.capability)
        try:
            choice = resp.json()["choices"][0]
            if choice.get("finish_reason") != "stop":  # safe diagnostics: no text, no key
                usage = resp.json().get("usage") or {}
                log.warning("groq %s reply finish_reason=%s completion_tokens=%s reasoning_tokens=%s",
                            self.model, choice.get("finish_reason"), usage.get("completion_tokens"),
                            (usage.get("completion_tokens_details") or {}).get("reasoning_tokens"))
            content = choice["message"]["content"] or ""
            return schema.model_validate(json.loads(content))
        except (KeyError, IndexError, ValueError, ValidationError):
            raise ProviderBadResponseError(self.name, self.capability, "invalid JSON reply") from None

    async def verify(self) -> None:
        async with network_errors(self.name, self.capability):
            resp = await self._client.get(f"{self._base}/models", headers=self._headers(),
                                          timeout=self._timeout)
        raise_for_provider_status(resp, self.name, self.capability)
