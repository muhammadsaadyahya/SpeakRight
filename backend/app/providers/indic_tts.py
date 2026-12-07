"""Free Indian English voice: Indic Tiny TTS running on OUR server (owner 2026-12-03).

Why: Gemini's voices are the best, but they need a Gemini key with billing (free keys get
10 lines a day). When the user picks this voice, or when Gemini fails, this one speaks
instead of the phone's robotic voice. No key, no limit, no cost per line.

How: the ONNX version of sulabhkatiyar/indic-tiny-tts-english (22M parameters, 2 voices
trained on Indian English speakers). numpy + onnxruntime only, no PyTorch, so it stays
light enough for cheap hosting. Measured on the dev laptop (2 cores): a 10 s line in
~1-2 s. The model (~90 MB) is downloaded once into `indic_tts_dir` (git-ignored) and
loaded once per process.

Streaming: the text is split into sentences and each one is sent as soon as it is made,
so the first words play after ~0.5 s. Output: raw PCM 16-bit mono 24 kHz, the SAME format
as Gemini, so the phone plays both with one player.

Trade-off: flatter and less expressive than Gemini (one "reading" style), and it uses our
server's CPU (~1-2 s per line), which matters for how many users one server can hold.
"""

from __future__ import annotations

import logging
import re
import threading
from collections.abc import AsyncIterator
from pathlib import Path

import httpx
import numpy as np
from fastapi.concurrency import run_in_threadpool

from app.core.config import Settings
from app.core.errors import ProviderUnavailableError

logger = logging.getLogger("speakright.provider")

REPO = "sulabhkatiyar/indic-tiny-tts-english"
REVISION = "bc79a9779ec01a1679e9245cf59296a4630dfcdd"  # pinned: a new upload can't change our voice
FILES = ("config.json", "onnx/onnx_manifest.json", "onnx/text_encoder.onnx",
         "onnx/flow_decoder.onnx", "onnx/vocoder.onnx")
SAMPLE_RATE = 24000
VOICES = {"indic-female": "female", "indic-male": "male"}  # our voice id -> the model's voice
_PAUSE = np.zeros(int(0.15 * SAMPLE_RATE), dtype=np.int16).tobytes()  # between sentences
_SENTENCE = re.compile(r"(?<=[.!?])\s+")

_lock = threading.Lock()
_model = None


def is_indic(voice: str) -> bool:
    return voice in VOICES


def fallback_voice(gender: str) -> str:
    """The Indian voice that replaces a Gemini interviewer of this gender."""
    return "indic-male" if gender.lower().startswith("m") else "indic-female"


def _download(folder: Path) -> None:
    for name in FILES:
        target = folder / name
        if target.exists():
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        url = f"https://huggingface.co/{REPO}/resolve/{REVISION}/{name}"
        tmp = target.with_suffix(target.suffix + ".part")
        with httpx.stream("GET", url, follow_redirects=True, timeout=60) as r:
            r.raise_for_status()
            with open(tmp, "wb") as f:
                for chunk in r.iter_bytes(1 << 20):
                    f.write(chunk)
        tmp.replace(target)  # only complete files count as downloaded
        logger.info("indic voice: downloaded %s", name)


def load_model(settings: Settings):
    """Download (first time) and load the model once per process. Thread-safe."""
    global _model
    with _lock:
        if _model is None:
            from app.vendor.indic_tiny_tts.export.onnx_infer import TinyTTSOnnx

            folder = Path(settings.indic_tts_dir)
            _download(folder)
            _model = TinyTTSOnnx(folder, threads=settings.indic_tts_threads)
            logger.info("indic voice: ready")
        return _model


def split_sentences(text: str) -> list[str]:
    return [s for s in (p.strip() for p in _SENTENCE.split(text.strip())) if s]


class IndicTts:
    name = "indic"
    capability = "tts"

    def __init__(self, settings: Settings):
        self._settings = settings

    async def stream(self, text: str, voice: str) -> AsyncIterator[bytes]:
        """Yields 16-bit PCM, one sentence at a time."""
        try:
            model = await run_in_threadpool(load_model, self._settings)
        except Exception as err:  # noqa: BLE001  download / load problem: the phone voice takes over
            logger.warning("indic voice unavailable (%s)", type(err).__name__)
            raise ProviderUnavailableError(self.name, "tts", "not available") from None
        for i, sentence in enumerate(split_sentences(text)):
            try:
                wav = await run_in_threadpool(model.synthesize, sentence, VOICES[voice])
            except Exception as err:  # noqa: BLE001
                logger.warning("indic voice failed (%s)", type(err).__name__)
                raise ProviderUnavailableError(self.name, "tts", "synthesis failed") from None
            if i:
                yield _PAUSE
            yield (np.clip(wav, -1.0, 1.0) * 32767).astype("<i2").tobytes()
