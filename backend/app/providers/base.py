"""One interface per capability (TRD §3).

Why per capability: a user may want one provider for feedback and another
for transcription (Claude, for example, has no speech-to-text). So the app
picks a provider *per job*, and each job has its own small interface.

Providers are created PER REQUEST with the key from that request's header,
and are thrown away afterwards. The key is never stored in a global or cache.
"""

from __future__ import annotations

from typing import Protocol, TypeVar

from pydantic import BaseModel

T = TypeVar("T", bound=BaseModel)


class Word(BaseModel):
    text: str
    start: float  # seconds
    end: float


class Segment(BaseModel):
    text: str
    start: float
    end: float


class Transcript(BaseModel):
    text: str
    words: list[Word]
    segments: list[Segment]
    duration_s: float


class SttProvider(Protocol):
    name: str

    async def transcribe(
        self, audio: bytes, mime: str, prompt: str | None = None, filename: str = "answer.wav"
    ) -> Transcript: ...

    async def verify(self) -> None:
        """Cheap auth check. Raises ProviderAuthError / ProviderRateLimitError / ..."""
        ...


class LlmProvider(Protocol):
    """An LLM that must answer with JSON matching `schema` (a Pydantic model).

    The model ID and tuning (reasoning effort, thinking level, timeout) are
    fixed when the provider is built, from config, so callers only say WHAT
    they want, not which model.
    """

    name: str

    async def generate_json(
        self, system: str, user: str, schema: type[T], max_tokens: int, temperature: float
    ) -> T: ...

    async def verify(self) -> None: ...
