"""Primary LLM with an automatic fallback (week 2 decision).

If the live interviewer (Groq) is rate-limited, slow, down, returns bad JSON
or rejects its key mid-interview, we retry the SAME request on the fallback
(Gemini Flash-Lite). The interview keeps going instead of breaking. The
result says whether the fallback was used and why, so the app can show a
small notice ("using backup model") and, for a bad key, ask the user to fix it.
"""

from __future__ import annotations

import logging
from dataclasses import dataclass

from app.core.errors import ProviderError
from app.providers.base import LlmProvider, T

log = logging.getLogger("speakright.llm")


@dataclass
class LlmResult:
    value: object
    provider: str
    used_fallback: bool
    primary_error: ProviderError | None = None


class FallbackLlm:
    def __init__(self, primary: LlmProvider, fallback: LlmProvider | None):
        self.primary = primary
        self.fallback = fallback

    async def generate_json(self, system: str, user: str, schema: type[T], max_tokens: int,
                            temperature: float) -> LlmResult:
        try:
            value = await self.primary.generate_json(system, user, schema, max_tokens, temperature)
            return LlmResult(value, self.primary.name, used_fallback=False)
        except ProviderError as err:
            if self.fallback is None:
                raise
            log.warning("live LLM %s failed (%s); using fallback %s",
                        self.primary.name, type(err).__name__, self.fallback.name)
            value = await self.fallback.generate_json(system, user, schema, max_tokens, temperature)
            return LlmResult(value, self.fallback.name, used_fallback=True, primary_error=err)
