"""Fake providers for tests: canned data, no network, no keys (TRD §3.1)."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel

from app.providers.base import Segment, Transcript, Word


class FakeStt:
    name = "fake-stt"

    def __init__(self, transcript: Transcript | None = None, error: Exception | None = None):
        self.transcript = transcript or Transcript(
            text="Um, I added an index.",
            words=[
                Word(text="Um", start=0.0, end=0.3),
                Word(text="I", start=0.6, end=0.7),
                Word(text="added", start=0.7, end=1.0),
                Word(text="an", start=1.0, end=1.1),
                Word(text="index", start=1.1, end=1.5),
            ],
            segments=[Segment(text="Um, I added an index.", start=0.0, end=1.5)],
            duration_s=1.5,
        )
        self.error = error
        self.calls: list[dict] = []

    async def transcribe(self, audio, mime, prompt=None, filename="answer.wav") -> Transcript:
        self.calls.append({"bytes": len(audio), "mime": mime, "prompt": prompt})
        if self.error:
            raise self.error
        return self.transcript

    async def verify(self) -> None:
        if self.error:
            raise self.error


class FakeLlm:
    name = "fake-llm"

    def __init__(self, responses: list[BaseModel] | None = None, error: Exception | None = None):
        self.responses = list(responses or [])
        self.error = error
        self.calls: list[dict] = []

    async def generate_json(
        self,
        system: str,
        user: str,
        schema: type[BaseModel],
        model_tier: Literal["fast", "smart"],
        max_tokens: int,
    ) -> BaseModel:
        self.calls.append({"system": system, "user": user, "tier": model_tier})
        if self.error:
            raise self.error
        return self.responses.pop(0)

    async def verify(self) -> None:
        if self.error:
            raise self.error
