"""Analysis + report endpoints (TRD §6.1, §7).

POST /v1/analysis/acoustic  - no keys: pitch (pyin), volume, trailing off, experimental
                              endings for ONE answer. The app calls it in the background
                              right after each turn, so the pyin cost (~22 s per 90 s of
                              audio on the dev laptop) overlaps the next question.
POST /v1/report             - needs the report key (+ optional backup): metrics, one AI
                              judgement pass, scores and "Fix this first".
POST /v1/answers/evaluate   - Retry an answer (PRD F5): STT + pitch + AI judgement for ONE
                              answer, returning the same per-answer object as the report.
POST /v1/practice/speech    - Learn > Voice training drills: STT + speech numbers only (no AI
                              judge, so it's fast and needs only the STT key).
Audio is processed in memory and dropped; nothing is stored (TRD D3).
"""

from __future__ import annotations

import asyncio
import io
import json
import time
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, File, Form, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, ValidationError

from app.analysis.acoustic import analyse_answer, load_audio_16k
from app.analysis.speech_timing import snap_to_speech
from app.api.deps import Creds, creds, get_http_client
from app.core.audio import detect_audio
from app.core.config import Settings, get_settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.engine.models import Level, Role
from app.providers.base import Transcript
from app.providers.factory import build_report_llm
from app.api.stt_input import get_transcript
from app.providers.groq_stt import FILLER_PROMPT
from app.analysis import text_metrics as tm
from app.report.builder import AnswerIn, assemble, build_report, judge
from app.report.speech_feedback import RATE_MIN_S, count_summary, speech_feedback

router = APIRouter(prefix="/v1")


@router.post("/analysis/acoustic")
async def acoustic(
    audio: UploadFile = File(...),
    transcript: str = Form(..., description="Transcript JSON (text, words, segments) from /turn"),
    settings: Settings = Depends(get_settings),
):
    data = await audio.read()
    detect_audio(data, settings.max_audio_bytes)
    try:
        t = Transcript.model_validate_json(transcript)
    except ValidationError:
        raise ApiError(422, "VALIDATION_ERROR", "Invalid transcript.") from None
    t0 = time.perf_counter()

    def work() -> dict:
        y = load_audio_16k(io.BytesIO(data))
        return analyse_answer(y, t)

    try:
        result = await run_in_threadpool(work)  # CPU-heavy: keep the event loop free
    except Exception:
        raise ApiError(400, "BAD_AUDIO", "Couldn't analyse that audio.") from None
    finally:
        del data
    ms = (time.perf_counter() - t0) * 1000
    return JSONResponse(result, headers={"Server-Timing": f"acoustic;dur={ms:.0f}"})


class ReportRequest(BaseModel):
    role: Role
    level: Level
    mode: Literal["general", "resume", "jd", "mix"] = "general"
    answers: list[AnswerIn] = Field(max_length=40)


@router.post("/report")
async def report(
    body: ReportRequest,
    primary: Creds = Depends(creds("report_llm")),
    fallback: Creds | None = Depends(creds("report_llm_fallback", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    t0 = time.perf_counter()
    llm = build_report_llm(primary, fallback, client, settings)
    try:
        result = await build_report(llm, body.role, body.level, body.answers)
    except ProviderError as err:
        raise to_api_error(err) from None
    ms = (time.perf_counter() - t0) * 1000
    return JSONResponse(result, headers={"Server-Timing": f"report;dur={ms:.0f}"})


QuestionType = Literal["technical", "behavioural"]


@router.post("/answers/evaluate")
async def evaluate_answer(
    audio: UploadFile = File(...),
    question: str = Form(..., max_length=2000),
    question_type: QuestionType = Form("technical"),
    role: Role = Form(...),
    level: Level = Form(...),
    speech_regions: str | None = Form(None, description="Phone VAD [[startMs, endMs], ...]"),
    transcript: str | None = Form(None, description="On-phone Whisper result (JSON); skips Groq"),
    stt: Creds | None = Depends(creds("stt", required=False)),
    primary: Creds = Depends(creds("report_llm")),
    fallback: Creds | None = Depends(creds("report_llm_fallback", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    """Retry one answer: no follow-ups, just this answer judged like in the report.
    The headline scores of the interview don't change (PRD F5 AC4); the app keeps this
    result next to the original answer."""
    t_start = time.perf_counter()
    data = await audio.read()  # also needed for pitch, so it comes even with a phone transcript
    try:
        # The question carries the topic's key terms, which helps Whisper spell them.
        t = await get_transcript(
            phone_transcript=transcript, data=data, stt=stt,
            prompt=f"{question[:300]} {FILLER_PROMPT}", speech_regions=speech_regions,
            client=client, settings=settings)
    except ApiError:
        del data
        raise
    stt_ms = (time.perf_counter() - t_start) * 1000

    answer = AnswerIn(question=question, question_type=question_type, transcript=t)
    if not any(ch.isalnum() for ch in t.text):
        del data
        raise ApiError(422, "NO_SPEECH", "We couldn't hear an answer. Try again a little louder.")

    def acoustic() -> dict | None:
        try:
            return analyse_answer(load_audio_16k(io.BytesIO(data)), t)
        except Exception:  # noqa: BLE001 - pitch is optional; the content judgement still counts
            return None

    llm = build_report_llm(primary, fallback, client, settings)
    try:
        # Pitch (CPU) and the AI judgement (network) at the same time.
        ac, (judged, providers) = await asyncio.gather(
            run_in_threadpool(acoustic), judge(llm, role, level, [answer]))
    except ProviderError as err:
        raise to_api_error(err) from None
    finally:
        del data  # nothing kept
    answer.acoustic = ac
    out = assemble([answer], judged, providers)
    total_ms = (time.perf_counter() - t_start) * 1000
    return JSONResponse(
        {"transcript": t.model_dump(), "answer": out["answers"][0], "judged_by": providers,
         "prompt_version": out["prompt_version"]},
        headers={"Server-Timing": f"stt;dur={stt_ms:.0f}, total;dur={total_ms:.0f}"},
    )


@router.post("/practice/speech")
async def practice_speech(
    audio: UploadFile = File(...),
    prompt: str = Form("", max_length=2000),
    reference_text: str = Form("", max_length=3000, description="Reading practice: the text read aloud"),
    speech_regions: str | None = Form(None, description="Phone VAD [[startMs, endMs], ...]"),
    transcript: str | None = Form(None, description="On-phone Whisper result (JSON); skips Groq"),
    stt: Creds | None = Depends(creds("stt", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    """Voice training (Learn tab): how you SPOKE, not what you said. Same metrics, targets
    and tips as the report (speech_feedback), for one practice recording."""
    data = await audio.read()  # also needed for pitch, so it comes even with a phone transcript
    try:
        # Reading practice: NOT prompted with the text, or Whisper would "hear" skipped words.
        stt_prompt = FILLER_PROMPT if reference_text else f"{prompt[:300]} {FILLER_PROMPT}"
        t = await get_transcript(
            phone_transcript=transcript, data=data, stt=stt, prompt=stt_prompt,
            speech_regions=speech_regions, client=client, settings=settings)
    except ApiError:
        del data
        raise
    if not any(ch.isalnum() for ch in t.text):
        del data
        raise ApiError(422, "NO_SPEECH", "We couldn't hear you. Try again a little louder.")

    def acoustic() -> dict | None:
        try:
            return analyse_answer(load_audio_16k(io.BytesIO(data)), t)
        except Exception:  # noqa: BLE001 - pitch is optional
            return None

    try:
        ac = await run_in_threadpool(acoustic)
    finally:
        del data
    m = tm.compute(t)
    return JSONResponse({
        "transcript": t.text.strip(),
        "metrics": m.as_dict(),
        "acoustic": ac,
        "summary": count_summary(m),
        "rates": m.duration_s >= RATE_MIN_S,
        "feedback": speech_feedback(m, ac, rates=m.duration_s >= RATE_MIN_S),
        "reading": reading_accuracy(reference_text, t.text) if reference_text.strip() else None,
    })


def _words(text: str) -> list[str]:
    return [w for w in (tm.normalise(x) for x in text.split()) if w]


def reading_accuracy(reference: str, said: str) -> dict:
    """How closely the reading matched the text: word-level alignment (difflib).
    Fillers are ignored (they're counted separately); punctuation and case don't matter."""
    import difflib

    from app.analysis.numbers import spell_numbers

    # "500" and "five hundred" are the same reading (owner report)
    ref = spell_numbers(_words(reference))
    got = spell_numbers([w for w in _words(said) if not tm._FILLER_RE.match(w)])
    sm = difflib.SequenceMatcher(a=ref, b=got, autojunk=False)
    missed, changed, extra = [], [], []
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "delete":
            missed += ref[i1:i2]
        elif op == "replace":
            changed += [f"{a} → {b}" for a, b in zip(ref[i1:i2], got[j1:j2])]
            missed += ref[i1 + (j2 - j1):i2]
        elif op == "insert":
            extra += got[j1:j2]
    matched = sum(b.size for b in sm.get_matching_blocks())
    return {
        "accuracy": round(100 * matched / len(ref)) if ref else 0,
        "words": len(ref),
        "missed": missed[:10],
        "changed": changed[:10],
        "extra": extra[:10],
    }


@router.get("/practice/random-question")
async def practice_random_question(level: Level = "junior", kind: Literal["technical", "behavioural"] = "technical",
                                   role: str | None = None):
    """Learn tab randomizer: a random question from the interview topic banks. No keys."""
    from app.engine.practice_questions import random_question

    return random_question(level, kind, role)
