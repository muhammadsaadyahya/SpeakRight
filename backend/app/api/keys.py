"""POST /v1/keys/verify: check the user's keys work. Nothing is stored (PRD US-1.3)."""

from __future__ import annotations

import asyncio

import httpx
from fastapi import APIRouter, Depends
from pydantic import BaseModel

from app.api.deps import get_http_client, get_llm_key, get_stt_key
from app.core.config import Settings, get_settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.providers.gemini_llm import GeminiLlm
from app.providers.groq_stt import GroqWhisperStt

router = APIRouter(prefix="/v1")


class CheckResult(BaseModel):
    ok: bool
    code: str | None = None
    message: str | None = None


class VerifyResponse(BaseModel):
    stt: CheckResult | None = None
    llm: CheckResult | None = None


async def _check(provider) -> CheckResult:
    try:
        await provider.verify()
        return CheckResult(ok=True)
    except ProviderError as err:
        api = to_api_error(err)
        return CheckResult(ok=False, code=api.code, message=api.message)


@router.post("/keys/verify", response_model=VerifyResponse)
async def verify_keys(
    stt_key: str | None = Depends(get_stt_key),
    llm_key: str | None = Depends(get_llm_key),
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
) -> VerifyResponse:
    if not stt_key and not llm_key:
        raise ApiError(422, "VALIDATION_ERROR", "Send X-STT-Key and/or X-LLM-Key.")

    async def none() -> None:
        return None

    stt_task = _check(GroqWhisperStt(stt_key, client, settings)) if stt_key else none()
    llm_task = _check(GeminiLlm(llm_key, client, settings)) if llm_key else none()
    stt, llm = await asyncio.gather(stt_task, llm_task)  # both checks in parallel
    return VerifyResponse(stt=stt, llm=llm)
