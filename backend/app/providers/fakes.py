"""Fake providers for tests: canned data, no network, no keys (TRD §3.1)."""

from __future__ import annotations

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
    """Returns queued replies (pydantic models or dicts) in order; records every prompt."""

    def __init__(self, replies: list | None = None, error: Exception | None = None,
                 name: str = "fake-llm"):
        self.replies = list(replies or [])
        self.error = error
        self.name = name
        self.calls: list[dict] = []

    async def generate_json(self, system, user, schema, max_tokens, temperature):
        self.calls.append({"system": system, "user": user, "schema": schema.__name__})
        if self.error:
            raise self.error
        r = self.replies.pop(0)
        return r if isinstance(r, BaseModel) else schema.model_validate(r)

    async def verify(self) -> None:
        if self.error:
            raise self.error
