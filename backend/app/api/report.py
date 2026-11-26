"""Analysis + report endpoints (TRD §6.1, §7).

POST /v1/analysis/acoustic  - no keys: pitch (pyin), volume, trailing off, experimental
                              endings for ONE answer. The app calls it in the background
                              right after each turn, so the pyin cost (~22 s per 90 s of
                              audio on the dev laptop) overlaps the next question.
POST /v1/report             - needs the report key (+ optional backup): metrics, one AI
                              judgement pass, scores and "Fix this first".
Audio is processed in memory and dropped; nothing is stored (TRD D3).
"""

from __future__ import annotations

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
from app.api.deps import Creds, creds, get_http_client
from app.core.audio import detect_audio
from app.core.config import Settings, get_settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.engine.models import Level, Role
from app.providers.base import Transcript
from app.providers.factory import build_report_llm
from app.report.builder import AnswerIn, build_report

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
