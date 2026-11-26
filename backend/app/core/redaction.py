"""Keep user API keys out of every log line and traceback (TRD §8).

Two layers:
1. Exact match: each request registers the keys it received (in a
   per-request set held in a ContextVar). Any log text containing one of
   those exact strings gets it replaced with ***.
2. Pattern match: anything that *looks* like a Groq (gsk_...) or Google
   (AIza...) key, or a key header, is replaced too. This catches keys from
   places we didn't anticipate.

Redaction happens in a LogRecord factory, i.e. when a log record is CREATED,
not when a handler prints it. So every handler (console, file, pytest's
caplog, uvicorn's) only ever sees the redacted text, including tracebacks.
"""

from __future__ import annotations

import logging
import re
import traceback
from contextvars import ContextVar

MASK = "***"

_request_secrets: ContextVar[set[str] | None] = ContextVar("request_secrets", default=None)

_PATTERNS = [
    re.compile(r"gsk_[A-Za-z0-9]{8,}"),  # Groq
    re.compile(r"AIza[0-9A-Za-z_\-]{10,}"),  # Google API keys (old format)
    # Any key-carrying header: X-STT-Key, X-Live-LLM-Key, X-Live-LLM-Fallback-Key,
    # X-Report-LLM-Key, x-goog-api-key, Authorization. Also covers Google's newer
    # key format (no fixed prefix) whenever it appears next to its header name.
    re.compile(
        r"(?i)((?:x-[a-z-]*key|authorization)['\"]?\s*[:=,]\s*['\"]?)"
        r"(?:bearer\s+)?[^\s'\",)}]+"
    ),
]


def start_request_scope() -> object:
    """Called by middleware at the start of each request."""
    return _request_secrets.set(set())


def end_request_scope(token: object) -> None:
    _request_secrets.reset(token)  # type: ignore[arg-type]


def register_secret(value: str | None) -> None:
    """Called wherever a key enters the backend (header dependencies)."""
    if not value:
        return
    secrets = _request_secrets.get()
    if secrets is not None:
        secrets.add(value)


def redact(text: str) -> str:
    if not text:
        return text
    secrets = _request_secrets.get()
    if secrets:
        for s in sorted(secrets, key=len, reverse=True):
            if len(s) >= 4:
                text = text.replace(s, MASK)
    for i, pattern in enumerate(_PATTERNS):
        if i == 2:
            text = pattern.sub(lambda m: m.group(1) + MASK, text)
        else:
            text = pattern.sub(MASK, text)
    return text


_installed = False


def install_log_redaction() -> None:
    """Install the redacting LogRecord factory once per process."""
    global _installed
    if _installed:
        return
    base_factory = logging.getLogRecordFactory()

    def factory(*args, **kwargs):
        record = base_factory(*args, **kwargs)
        try:
            record.msg = redact(record.getMessage())
            record.args = ()
        except Exception:  # never let logging itself crash a request
            record.msg = "<log message could not be redacted>"
            record.args = ()
        if record.exc_info and record.exc_info[0] is not None:
            record.exc_text = redact("".join(traceback.format_exception(*record.exc_info)).rstrip())
        if record.stack_info:
            record.stack_info = redact(record.stack_info)
        return record

    logging.setLogRecordFactory(factory)
    _installed = True
