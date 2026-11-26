"""POST /v1/keys/verify: check the user's keys work. Nothing is stored (PRD US-1.3).

Send any of the capability header pairs (X-<Cap>-Provider + X-<Cap>-Key);
each one sent is checked in parallel and reported separately.
"""

from __future__ import annotations

import asyncio

import httpx
from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel

from app.api.deps import _HEADER_PREFIX, get_http_client, read_creds
from app.core.config import Settings, get_settings
from app.core.errors import ApiError, ProviderError, to_api_error
from app.providers.factory import build_verifier

router = APIRouter(prefix="/v1")


class CheckResult(BaseModel):
    ok: bool
    provider: str
    code: str | None = None
    message: str | None = None


class VerifyResponse(BaseModel):
    stt: CheckResult | None = None
    live_llm: CheckResult | None = None
    live_llm_fallback: CheckResult | None = None
    report_llm: CheckResult | None = None
    report_llm_fallback: CheckResult | None = None


async def _check(c, client, settings) -> CheckResult:
    try:
        await build_verifier(c, client, settings).verify()
        return CheckResult(ok=True, provider=c.provider)
    except ProviderError as err:
        api = to_api_error(err)
        return CheckResult(ok=False, provider=c.provider, code=api.code, message=api.message)


@router.post("/keys/verify", response_model=VerifyResponse, response_model_exclude_none=True)
async def verify_keys(
    request: Request,
    client: httpx.AsyncClient = Depends(get_http_client),
    settings: Settings = Depends(get_settings),
) -> VerifyResponse:
    found = {cap: read_creds(request, cap, required=False) for cap in _HEADER_PREFIX}
    found = {cap: c for cap, c in found.items() if c is not None}
    if not found:
        raise ApiError(422, "VALIDATION_ERROR",
                       "Send at least one X-<Capability>-Provider / X-<Capability>-Key pair.")
    results = await asyncio.gather(*(_check(c, client, settings) for c in found.values()))
    return VerifyResponse(**dict(zip(found.keys(), results)))
