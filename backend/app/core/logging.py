"""Logging setup: one console handler, redaction everywhere (TRD §8)."""

import logging

from app.core.redaction import install_log_redaction


def configure_logging(level: str = "INFO") -> None:
    install_log_redaction()
    root = logging.getLogger()
    if not any(getattr(h, "_speakright", False) for h in root.handlers):
        handler = logging.StreamHandler()
        handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s"))
        handler._speakright = True  # type: ignore[attr-defined]
        root.addHandler(handler)
    root.setLevel(level)
    # Send uvicorn's logs through our handler. Uvicorn's access log prints
    # method, path and status only (never headers); we keep it that way.
    for name in ("uvicorn", "uvicorn.error", "uvicorn.access"):
        lg = logging.getLogger(name)
        lg.handlers = []
        lg.propagate = True
    # httpx logs every request URL at INFO. Keys are only ever in headers,
    # never URLs, but there's no need for that noise.
    logging.getLogger("httpx").setLevel(logging.WARNING)
