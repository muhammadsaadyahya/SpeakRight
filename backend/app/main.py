"""FastAPI app. Run from backend/: uvicorn app.main:app --host 0.0.0.0 --port 8000"""

from __future__ import annotations

import logging
import threading
from contextlib import asynccontextmanager

import httpx
from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

from app.api import health, interview, keys, report, tech
from app.core.config import Settings, get_settings
from app.core.errors import ApiError
from app.core.logging import configure_logging
from app.core.redaction import end_request_scope, start_request_scope

logger = logging.getLogger("speakright")


class SecretScopeMiddleware:
    """Outermost app middleware (plain ASGI).

    1. Opens a per-request "secrets" scope so log redaction knows this
       request's exact key values.
    2. Catches ANY unhandled exception, logs it (redacted) and returns our
       generic INTERNAL error, so no traceback or exception text ever
       reaches the response.
    """

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        token = start_request_scope()
        started = False

        async def send_wrapper(message):
            nonlocal started
            if message["type"] == "http.response.start":
                started = True
            await send(message)

        try:
            await self.app(scope, receive, send_wrapper)
        except Exception:
            logger.exception("Unhandled error on %s %s", scope.get("method"), scope.get("path"))
            if not started:
                err = ApiError(500, "INTERNAL", "Something went wrong on our side.")
                await JSONResponse(err.body(), status_code=500)(scope, receive, send)
        finally:
            end_request_scope(token)


def _preload_indic(settings: Settings) -> None:
    from app.providers.indic_tts import load_model

    try:
        load_model(settings)
    except Exception as err:  # noqa: BLE001  the voice is optional: log and carry on
        logger.warning("Indian voice not loaded (%s); it will retry on first use", type(err).__name__)


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    configure_logging(settings.log_level)

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        if settings.indic_tts_preload:
            # Download (first run, ~90 MB) and load the free Indian voice in the background,
            # so the first line spoken with it doesn't wait. Startup isn't delayed.
            threading.Thread(target=_preload_indic, args=(settings,), daemon=True).start()
        async with httpx.AsyncClient() as client:
            app.state.http = client
            yield

    app = FastAPI(title="SpeakRight backend", version=settings.app_version, lifespan=lifespan)
    app.add_middleware(SecretScopeMiddleware)

    @app.exception_handler(ApiError)
    async def _api_error(_: Request, exc: ApiError):
        return JSONResponse(exc.body(), status_code=exc.status)

    @app.exception_handler(RequestValidationError)
    async def _validation_error(_: Request, exc: RequestValidationError):
        # FastAPI's default 422 echoes the rejected input back. We return only
        # where the problem is and what kind it is, never the value.
        fields = [
            {"loc": [str(p) for p in e.get("loc", [])], "type": e.get("type")}
            for e in exc.errors()
        ]
        body = ApiError(422, "VALIDATION_ERROR", "Invalid request.").body()
        body["error"]["fields"] = fields
        return JSONResponse(body, status_code=422)

    @app.exception_handler(StarletteHTTPException)
    async def _http_error(_: Request, exc: StarletteHTTPException):
        code = {404: "NOT_FOUND", 405: "METHOD_NOT_ALLOWED"}.get(exc.status_code, "HTTP_ERROR")
        return JSONResponse(
            ApiError(exc.status_code, code, "Not available.").body(), status_code=exc.status_code
        )

    app.include_router(health.router)
    app.include_router(keys.router)
    app.include_router(interview.router)
    app.include_router(report.router)
    app.include_router(tech.router)
    return app


app = create_app()
