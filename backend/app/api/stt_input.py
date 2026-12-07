"""Where an answer's transcript comes from (owner 2026-12-03: optional on-phone Whisper).

Two sources, one result (`Transcript`), so everything after transcription (snapping word
times to the phone's speech regions, fillers, pace, the judge) works the same:

1. Groq (default): the phone uploads the WAV and the backend transcribes it with Groq's
   whisper-large-v3-turbo. Most accurate; needs the user's Groq key.
2. The phone: Whisper tiny.en runs ON the phone and sends its transcript (text + word
   timestamps) as JSON in the `transcript` form field. No Groq key and no audio needed
   for transcription. Less accurate (a tiny model), but Groq never hears the user.

The phone's transcript is untrusted input like any other: it is size-limited and
validated here, and only ever used as text (never executed or stored).
"""

from __future__ import annotations

import json

import httpx
from pydantic import BaseModel, Field, ValidationError

from app.analysis.speech_timing import snap_to_speech
from app.api.deps import Creds
from app.core.audio import detect_audio
from app.core.config import Settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.providers.base import Segment, Transcript, Word
from app.providers.factory import build_stt


class PhoneTranscript(BaseModel):
    text: str = Field(max_length=20000)
    words: list[Word] = Field(default_factory=list, max_length=8000)
    segments: list[Segment] = Field(default_factory=list, max_length=2000)
    duration_s: float = Field(0.0, ge=0, le=600)


def parse_phone_transcript(raw: str) -> Transcript:
    try:
        t = PhoneTranscript.model_validate_json(raw)
    except ValidationError:
        raise ApiError(422, "VALIDATION_ERROR", "Invalid transcript from the phone.") from None
    return Transcript(text=t.text.strip(), words=t.words, segments=t.segments, duration_s=t.duration_s)


async def get_transcript(
    *,
    phone_transcript: str | None,
    data: bytes | None,
    stt: Creds | None,
    prompt: str,
    speech_regions: str | None,
    client: httpx.AsyncClient,
    settings: Settings,
) -> Transcript:
    """The phone's transcript if it sent one, else Groq's transcription of `data`.
    Word times are then snapped to the phone's speech regions (both sources stretch
    words over silences)."""
    if phone_transcript:
        t = parse_phone_transcript(phone_transcript)
    else:
        if data is None:
            raise ApiError(422, "VALIDATION_ERROR", "Send the audio or the phone's transcript.")
        if stt is None:
            raise ApiError(401, "STT_KEY_MISSING", "Missing X-STT-Key header.", capability="stt")
        mime, filename = detect_audio(data, settings.max_audio_bytes)
        try:
            t = await build_stt(stt, client, settings).transcribe(data, mime, prompt=prompt,
                                                                  filename=filename)
        except ProviderError as err:
            raise to_api_error(err) from None
    if speech_regions:
        try:
            t = snap_to_speech(t, json.loads(speech_regions))
        except ValueError:
            pass  # bad regions: keep Whisper's timing (the report falls back to the cap rule)
    return t
