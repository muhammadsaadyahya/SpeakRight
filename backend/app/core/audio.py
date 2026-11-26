"""Check uploaded audio: WAV or Ogg/Opus only (TRD §4.3, §6.2).

We look at the file's first bytes ("magic number"), not just the
content-type the client claims, so a mislabelled file is rejected early
instead of failing later inside Groq.
"""

from __future__ import annotations

from app.core.errors import ApiError


def detect_audio(data: bytes, max_bytes: int) -> tuple[str, str]:
    """Return (mime, filename) for the provider, or raise ApiError."""
    if len(data) > max_bytes:
        raise ApiError(413, "PAYLOAD_TOO_LARGE",
                       f"Audio is larger than {max_bytes // (1024 * 1024)} MB.")
    if len(data) < 44:
        raise ApiError(400, "BAD_AUDIO", "Audio is empty or too short.")
    if data[:4] == b"RIFF" and data[8:12] == b"WAVE":
        return "audio/wav", "answer.wav"
    if data[:4] == b"OggS":
        return "audio/ogg", "answer.ogg"
    raise ApiError(415, "UNSUPPORTED_AUDIO", "Send WAV or Ogg/Opus audio.")
