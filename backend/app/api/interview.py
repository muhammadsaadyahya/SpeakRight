"""Live interview endpoints (TRD §4.1, §6.1).

POST /v1/interview/start  - needs: live LLM (+ optional live fallback)
POST /v1/interview/turn   - needs: STT + live LLM (+ optional live fallback)

Stateless: the app sends the interview state, we return the updated state.
Audio is read into memory, transcribed, and dropped when the request ends;
it is never written to disk on the server (TRD D3).
"""

from __future__ import annotations

import base64
import json
import re
import time

import httpx
from fastapi import APIRouter, Depends, File, Form, UploadFile
from fastapi.responses import JSONResponse, StreamingResponse
from typing import Annotated

from pydantic import BaseModel, Field, ValidationError

from app.api.deps import Creds, creds, get_http_client
from app.core.audio import detect_audio
from app.core.config import Settings, get_settings
from app.analysis.speech_timing import snap_to_speech
from app.core.errors import ApiError, ProviderError, to_api_error
from app.engine import interview_engine as engine
from app.engine.models import InterviewState, Level, LiveSpeed, Role
from app.engine.question_sources import Mode, extract_all
from app.providers.base import Transcript
from app.providers.factory import build_live_llm, build_stt, build_tts
from app.providers.fallback import LlmResult
from app.providers.gemini_tts import SAMPLE_RATE
from app.providers.indic_tts import IndicTts, is_indic
from app.api.stt_input import get_transcript

router = APIRouter(prefix="/v1/interview")


class StartRequest(BaseModel):
    role: Role
    level: Level
    length_min: int
    live_speed: LiveSpeed = "thorough"  # user setting: Thorough (gpt-oss-120b) / Fast (qwen)
    # From the phone's history (same role, last few sessions): no repeats across interviews.
    recent_topics: list[str] = Field(default_factory=list, max_length=60)
    recent_questions: list[Annotated[str, Field(max_length=300)]] = Field(default_factory=list,
                                                                        max_length=20)
    # Question mode (owner request): general bank / resume deep dive / JD-specific / real mix.
    mode: Mode = "general"
    cv_text: str = Field("", max_length=20000)  # pasted CV; used once here, never stored
    jd_text: str = Field("", max_length=20000)  # pasted job description; same
    # Server voice: a Gemini voice id (e.g. "en-in-advisor-6") or a free Indian voice
    # ("indic-female" / "indic-male"). Empty = the phone speaks.
    tts_voice: str = Field("", max_length=64)
    # Used if the Gemini voice fails before any audio: one of the Indian voices, or empty.
    tts_fallback: str = Field("", max_length=20)
    # Interviewer personality (week 4): changes how questions are asked, not just the voice.
    persona: str = Field("", max_length=20)


def _llm_info(res: LlmResult | None) -> dict:
    if res is None:
        return {"provider": None, "used_fallback": False, "warning": None}
    warning = to_api_error(res.primary_error).code if res.primary_error else None
    return {"provider": res.provider, "used_fallback": res.used_fallback, "warning": warning}


def _timing_header(parts: dict[str, float]) -> str:
    return ", ".join(f"{k};dur={v:.0f}" for k, v in parts.items())


def _spoken(text: str) -> str:
    """The text as the voice should read it. "RAG" in capitals was spelled out (R-A-G),
    but people say it as a word. Only the voice gets this; the screen still shows "RAG"."""
    return re.sub(r"\bRAG\b", "rag", text)


def _respond(body: dict, timings: dict[str, float], tts_creds: Creds | None, voice: str,
             client: httpx.AsyncClient, settings: Settings, fallback: str = ""):
    """Plain JSON, or, when a server voice was asked for, NDJSON with the voice streamed
    in the SAME response: the reply text exists here, so starting the voice now saves the
    phone a second round trip (owner decision 2026-11-27).

    Line 1: the usual JSON body + "audio": {"format": "pcm_s16le", "sample_rate": 24000}
    Then:   {"pcm": "<base64>"} per chunk, as the voice produces them
    Last:   {"end": true}, or {"tts_error": {"code", "message"}} -> the phone voice takes over

    Voices: a Gemini voice (needs the TTS key) or a free Indian voice (no key, runs here).
    If Gemini fails BEFORE any audio and `fallback` names an Indian voice, that voice says
    the line instead, announced by {"voice_fallback": {"code", "voice"}} so the phone can
    keep using it (owner 2026-12-03: an Indian voice beats the robotic phone voice).
    """
    headers = {"Server-Timing": _timing_header(timings)}
    if not (voice and body.get("message")):
        return JSONResponse(body, headers=headers)
    if is_indic(voice):
        primary = IndicTts(settings)
    elif tts_creds:
        primary = build_tts(tts_creds, client, settings)
    else:
        return JSONResponse(body, headers=headers)  # Gemini voice but no key: phone voice
    backup = IndicTts(settings) if is_indic(fallback) and not is_indic(voice) else None
    text = _spoken(body["message"])

    def pcm(chunk: bytes) -> str:
        return json.dumps({"pcm": base64.b64encode(chunk).decode()}) + "\n"

    async def lines():
        yield json.dumps({**body, "audio": {"format": "pcm_s16le", "sample_rate": SAMPLE_RATE}}) + "\n"
        sent = False
        try:
            async for chunk in primary.stream(text, voice):
                sent = True
                yield pcm(chunk)
            yield json.dumps({"end": True}) + "\n"
            return
        except ProviderError as err:
            e = to_api_error(err)
        if backup is not None and not sent:
            yield json.dumps({"voice_fallback": {"code": e.code, "voice": fallback}}) + "\n"
            try:
                async for chunk in backup.stream(text, fallback):
                    yield pcm(chunk)
                yield json.dumps({"end": True}) + "\n"
                return
            except ProviderError as err:
                e = to_api_error(err)
        yield json.dumps({"tts_error": {"code": e.code, "message": e.message}}) + "\n"

    return StreamingResponse(lines(), media_type="application/x-ndjson", headers=headers)


@router.post("/start")
async def start(
    body: StartRequest,
    live: Creds = Depends(creds("live_llm")),
    fallback: Creds | None = Depends(creds("live_llm_fallback", required=False)),
    tts: Creds | None = Depends(creds("tts", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    if body.length_min not in (5, 15, 30):
        raise ApiError(422, "VALIDATION_ERROR", "length_min must be 5, 15 or 30.")
    if body.mode in ("resume", "mix") and len(body.cv_text.split()) < 30:
        raise ApiError(422, "CV_REQUIRED", "Paste your CV (at least a few lines) for this mode.")
    if body.mode in ("jd", "mix") and len(body.jd_text.split()) < 15:
        raise ApiError(422, "JD_REQUIRED", "Paste the job description for this mode.")
    t0 = time.perf_counter()
    timings: dict[str, float] = {}
    try:
        cv_topics, jd_topics = [], []
        if body.mode != "general":
            # One extraction call per text, in parallel, on the fast Thorough model.
            extractor = build_live_llm(live, fallback, client, settings, "thorough")
            cv_topics, jd_topics = await extract_all(extractor, body.mode, body.cv_text,
                                                     body.jd_text)
            timings["extract"] = (time.perf_counter() - t0) * 1000
            if body.mode in ("resume", "mix") and not cv_topics:
                raise ApiError(422, "CV_NO_TOPICS", "Couldn't find projects or skills in that CV.")
            if body.mode in ("jd", "mix") and not jd_topics:
                raise ApiError(422, "JD_NO_TOPICS", "Couldn't find skills in that job description.")
        t1 = time.perf_counter()
        llm = build_live_llm(live, fallback, client, settings, body.live_speed)
        res = await engine.start(body.role, body.level, body.length_min, llm,
                                 recent_topics=body.recent_topics,
                                 recent_questions=body.recent_questions, mode=body.mode,
                                 cv_topics=cv_topics, jd_topics=jd_topics, persona=body.persona)
        timings["llm"] = (time.perf_counter() - t1) * 1000
    except ProviderError as err:
        raise to_api_error(err) from None
    llm_ms = (time.perf_counter() - t0) * 1000
    timings["total"] = llm_ms
    return _respond(
        {"message": res.message, "question_type": res.question_type, "action": res.action,
         "state": res.state.model_dump(), "ended": False, "llm": _llm_info(res.llm),
         # for on-phone Whisper: the same prompt Groq would get for the next answer
         "stt_prompt": engine.stt_prompt(res.state)},
        timings, tts, body.tts_voice, client, settings, body.tts_fallback)


@router.post("/turn")
async def turn(
    state: str = Form(..., description="InterviewState as JSON"),
    no_answer: bool = Form(False, description="True when the app's 20 s no-speech timer fired"),
    live_speed: LiveSpeed = Form("thorough", description="Interviewer: thorough | fast"),
    audio: UploadFile | None = File(None),
    transcript: str | None = Form(None, description="On-phone Whisper result (JSON); replaces audio"),
    speech_regions: str | None = Form(None, description="Phone VAD [[startMs, endMs], ...]"),
    tts_voice: str = Form("", max_length=64, description="Gemini or Indian voice id; empty = phone voice"),
    tts_fallback: str = Form("", max_length=20, description="Indian voice used if Gemini fails"),
    stt: Creds | None = Depends(creds("stt", required=False)),
    tts: Creds | None = Depends(creds("tts", required=False)),
    live: Creds = Depends(creds("live_llm")),
    fallback: Creds | None = Depends(creds("live_llm_fallback", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    t_start = time.perf_counter()
    try:
        st = InterviewState.model_validate_json(state)
    except ValidationError as e:
        fields = [{"loc": [str(x) for x in err.get("loc", [])], "type": err.get("type")}
                  for err in e.errors()]
        err = ApiError(422, "VALIDATION_ERROR", "Invalid interview state.")
        body = err.body()
        body["error"]["fields"] = fields
        return JSONResponse(body, status_code=422)
    if st.ended:
        raise ApiError(409, "SESSION_ENDED", "This interview has already ended.")

    timings: dict[str, float] = {}
    phone_text = transcript
    transcript = Transcript(text="", words=[], segments=[], duration_s=0.0)
    if not no_answer:
        if audio is None and not phone_text:
            raise ApiError(422, "VALIDATION_ERROR", "Send audio, or no_answer=true.")
        data = await audio.read() if audio is not None and not phone_text else None
        t0 = time.perf_counter()
        try:
            # Filler prompt + the current topic's key terms, so "Redis cache" isn't heard as
            # "Red sketch" (week-2 finding). Or the phone's own Whisper result (stt_input.py).
            transcript = await get_transcript(
                phone_transcript=phone_text, data=data, stt=stt, prompt=engine.stt_prompt(st),
                speech_regions=speech_regions, client=client, settings=settings)
        finally:
            del data  # nothing kept after transcription
        timings["stt"] = (time.perf_counter() - t0) * 1000

    t0 = time.perf_counter()
    llm = build_live_llm(live, fallback, client, settings, live_speed)
    try:
        res = await engine.turn(st, transcript.text, llm)
    except ProviderError as err:
        raise to_api_error(err) from None
    timings["llm"] = (time.perf_counter() - t0) * 1000
    timings["total"] = (time.perf_counter() - t_start) * 1000

    return _respond(
        {
            "transcript": transcript.model_dump(),
            "assessment": res.assessment,
            "action": res.action,
            "message": res.message,
            "question_type": res.question_type,
            "state": res.state.model_dump(),
            "ended": res.ended,
            "stt_prompt": engine.stt_prompt(res.state),  # for on-phone Whisper (next answer)
            "llm": _llm_info(res.llm),
            "timings_ms": {k: round(v) for k, v in timings.items()},
        },
        timings, tts, tts_voice, client, settings, tts_fallback)


class VoicePreviewRequest(BaseModel):
    voice: str = Field(max_length=64)
    text: str = Field(max_length=300)


def _need_key(voice: str, tts: Creds | None) -> None:
    """Gemini voices need the TTS key; the free Indian voices don't."""
    if tts is None and not is_indic(voice):
        raise ApiError(401, "TTS_KEY_MISSING", "Missing X-TTS-Key header.", capability="tts")


@router.post("/voice-preview")
async def voice_preview(
    body: VoicePreviewRequest,
    tts: Creds | None = Depends(creds("tts", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    """Hear a Gemini interviewer before picking it (Settings → Interviewer voice). Same
    NDJSON format as /turn with a voice. Each Gemini preview counts toward the key's TTS quota."""
    _need_key(body.voice, tts)
    return _respond({"message": body.text}, {}, tts, body.voice, client, settings)


class SayRequest(BaseModel):
    voice: str = Field(max_length=64)
    # Longer than a preview line: Retry repeats the interviewer's full question.
    text: str = Field(min_length=1, max_length=1000)
    fallback: str = Field("", max_length=20)  # Indian voice used if Gemini fails


@router.post("/say")
async def say(
    body: SayRequest,
    tts: Creds | None = Depends(creds("tts", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    """Speak one line in the chosen Gemini voice outside an interview (Retry, Learn,
    Technical prep read their question aloud). Same NDJSON stream as /turn with a voice;
    if Gemini fails, the Indian voice (if given) or else the phone voice takes over."""
    _need_key(body.voice, tts)
    return _respond({"message": body.text}, {}, tts, body.voice, client, settings, body.fallback)
