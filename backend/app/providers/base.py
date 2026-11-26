"""One interface per capability (TRD §3).

Why per capability: a user may want Gemini for feedback but Groq for
transcription (Claude, for example, has no speech-to-text). So the app picks
a provider *per job*, and each job has its own small interface.

Providers are created PER REQUEST with the key from that request's header,
and are thrown away afterwards. The key is never stored in a global or cache.
"""

from __future__ import annotations

from typing import Literal, Protocol

from pydantic import BaseModel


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
    name: str

    async def generate_json(
        self,
        system: str,
        user: str,
        schema: type[BaseModel],
        model_tier: Literal["fast", "smart"],
        max_tokens: int,
    ) -> BaseModel: ...

    async def verify(self) -> None: ...
