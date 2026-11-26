"""Groq Whisper speech-to-text (TRD §3.1, §4.4)."""

from __future__ import annotations

import httpx

from app.core.config import Settings
from app.core.errors import ProviderBadResponseError
from app.providers.base import Segment, Transcript, Word
from app.providers.http_errors import network_errors, raise_for_provider_status

# Whisper tends to "clean up" speech and drop fillers. A prompt that is
# itself full of fillers nudges it to keep them (TRD §4.4). Tested in week 1
# with scripts/filler_test.py.
FILLER_PROMPT = (
    "Umm, so, uh, I think, like, the main thing was, uh, you know, the API was slow, "
    "and, um, I mean, we, we fixed it."
)


class GroqWhisperStt:
    name = "groq"

    def __init__(self, api_key: str, client: httpx.AsyncClient, settings: Settings):
        self._key = api_key
        self._client = client
        self._settings = settings

    def _headers(self) -> dict[str, str]:
        # Key goes in the Authorization header, never in the URL.
        return {"Authorization": f"Bearer {self._key}"}

    async def transcribe(
        self,
        audio: bytes,
        mime: str,
        prompt: str | None = FILLER_PROMPT,
        filename: str = "answer.wav",
    ) -> Transcript:
        data: dict[str, str | list[str]] = {
            "model": self._settings.groq_stt_model,
            "response_format": "verbose_json",
            "timestamp_granularities[]": ["word", "segment"],
            "language": "en",
            "temperature": "0",
        }
        if prompt:
            data["prompt"] = prompt
        async with network_errors(self.name, "stt"):
            resp = await self._client.post(
                f"{self._settings.groq_base_url}/audio/transcriptions",
                headers=self._headers(),
                data=data,
                files={"file": (filename, audio, mime)},
                timeout=self._settings.provider_timeout_s,
            )
        raise_for_provider_status(resp, self.name, "stt")
        return parse_verbose_json(resp)

    async def verify(self) -> None:
        async with network_errors(self.name, "stt"):
            resp = await self._client.get(
                f"{self._settings.groq_base_url}/models",
                headers=self._headers(),
                timeout=self._settings.provider_timeout_s,
            )
        raise_for_provider_status(resp, self.name, "stt")


def parse_verbose_json(resp: httpx.Response) -> Transcript:
    try:
        body = resp.json()
        words = [
            Word(text=str(w["word"]).strip(), start=float(w["start"]), end=float(w["end"]))
            for w in body.get("words") or []
        ]
        segments = [
            Segment(text=str(s["text"]).strip(), start=float(s["start"]), end=float(s["end"]))
            for s in body.get("segments") or []
        ]
        duration = float(body.get("duration") or (words[-1].end if words else 0.0))
        return Transcript(
            text=str(body.get("text", "")).strip(),
            words=words,
            segments=segments,
            duration_s=duration,
        )
    except (ValueError, KeyError, TypeError):
        raise ProviderBadResponseError("groq", "stt", "unexpected response shape") from None
