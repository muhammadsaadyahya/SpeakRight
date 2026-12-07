"""Learn > Technical prep endpoints (owner 2026-12-01).

GET  /v1/tech/areas                    areas -> modules -> topic summaries (no questions)
GET  /v1/tech/topics/{area}/{topic}    one topic: key points + all questions (with checklists)
POST /v1/tech/answer                   one spoken answer: STT -> checklist judge -> covered
                                       points, score, weak/good/strong, feedback, model answer

No keys are needed to browse. Answers need the STT key and the report key (+ optional
backup), same as Retry. Audio is processed in memory and dropped (TRD D3).
"""

from __future__ import annotations

import json
import time

import httpx
from fastapi import APIRouter, Depends, File, Form, UploadFile
from fastapi.responses import JSONResponse

from app.analysis.speech_timing import snap_to_speech
from app.api.deps import Creds, creds, get_http_client
from app.core.audio import detect_audio
from app.core.config import Settings, get_settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.learn.tech_bank import area_index, find_question, get_topic
from app.learn.tech_judge import check_answer
from app.providers.factory import build_report_llm
from app.api.stt_input import get_transcript
from app.providers.groq_stt import FILLER_PROMPT

router = APIRouter(prefix="/v1/tech")


@router.get("/areas")
async def areas():
    return {"areas": area_index()}


@router.get("/topics/{area_id}/{topic_id}")
async def topic(area_id: str, topic_id: str):
    t = get_topic(area_id, topic_id)
    if t is None:
        raise ApiError(404, "NOT_FOUND", "That topic doesn't exist.")
    return t.model_dump()


@router.post("/answer")
async def answer(
    audio: UploadFile | None = File(None),
    area_id: str = Form(..., max_length=60),
    topic_id: str = Form(..., max_length=80),
    question_id: str = Form(..., max_length=20),
    speech_regions: str | None = Form(None, description="Phone VAD [[startMs, endMs], ...]"),
    transcript: str | None = Form(None, description="On-phone Whisper result (JSON); replaces audio"),
    stt: Creds | None = Depends(creds("stt", required=False)),
    primary: Creds = Depends(creds("report_llm")),
    fallback: Creds | None = Depends(creds("report_llm_fallback", required=False)),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
):
    t_topic = get_topic(area_id, topic_id)
    q = find_question(area_id, topic_id, question_id)
    if t_topic is None or q is None:
        raise ApiError(404, "NOT_FOUND", "That question doesn't exist.")
    t_start = time.perf_counter()
    data = await audio.read() if audio is not None and not transcript else None
    try:
        # The topic title + question help Whisper spell the technical words.
        tr = await get_transcript(
            phone_transcript=transcript, data=data, stt=stt,
            prompt=f"{t_topic.title}. {q.q[:300]} {FILLER_PROMPT}", speech_regions=speech_regions,
            client=client, settings=settings)
    finally:
        del data  # nothing kept
    if not any(ch.isalnum() for ch in tr.text):
        raise ApiError(422, "NO_SPEECH", "We couldn't hear an answer. Try again a little louder.")
    stt_ms = (time.perf_counter() - t_start) * 1000
    llm = build_report_llm(primary, fallback, client, settings)
    try:
        result = await check_answer(llm, t_topic, q, tr.text)
    except ProviderError as err:
        raise to_api_error(err) from None
    total_ms = (time.perf_counter() - t_start) * 1000
    return JSONResponse(
        {"transcript": tr.text, "duration_s": round(tr.duration_s, 1), **result},
        headers={"Server-Timing": f"stt;dur={stt_ms:.0f}, total;dur={total_ms:.0f}"},
    )
