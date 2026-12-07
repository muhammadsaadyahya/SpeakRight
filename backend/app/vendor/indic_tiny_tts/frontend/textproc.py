"""Torch-free text side of the release runtimes: raw text -> chunks -> token ids, and 16-bit WAV writing.

Shared by the PyTorch runtime (`tts.infer.TinyTTS`) and the ONNX runtime (`tts.export.onnx_infer.TinyTTSOnnx`) so
both read exactly the same characters. Needs only the stdlib, numpy and `textnorm`. English models first run the
stdlib-only English pre-pass `tts.frontend.en_infer.normalize_en` (abbreviations, letters, URLs, currency, dates). A class using
`TextFrontendMixin` must set `self.lang`, `self.tokenizer` (tts.frontend.tokenizer.Tokenizer) and `self.sample_rate`.
"""
from __future__ import annotations

import re
import warnings
import wave
from pathlib import Path

import numpy as np

from app.vendor.indic_tiny_tts import textnorm
from app.vendor.indic_tiny_tts.frontend.en_infer import normalize_en

# characters a model's vocabulary may lack, mapped to the nearest pause it knows (anything else unknown is dropped)
_PAUSE_LIKE = {":": ",", ";": ",", "…": ".", "–": ",", "—": ","}
_SENTENCE_END = re.compile(r"(?<=[।?!.])\s+")
_MAX_CHUNK = 250  # characters; longer sentences are split at commas
MIN_FRAMES = 2  # a chunk shorter than this many mel frames is skipped (the vocoder's ISTFT needs >= 2)
SPEED_RANGE = (0.25, 4.0)


def check_speed(speed) -> float:
    """speed (> 1 talks faster) as a float, or ValueError outside SPEED_RANGE."""
    s = float(speed)
    if not SPEED_RANGE[0] <= s <= SPEED_RANGE[1]:
        raise ValueError(f"speed must be between {SPEED_RANGE[0]} and {SPEED_RANGE[1]}, got {speed!r}")
    return s


class TextFrontendMixin:
    # ------------------------------------------------------------------ text
    def normalize(self, text: str) -> str:
        """Raw text -> the exact character string the model reads (numbers spelled out, unknown symbols handled)."""
        if self.lang == "en":  # the English character model: corpus conventions first ("Dr." -> "Doctor", "B J P")
            text = normalize_en(text)
        norm = textnorm.text_for_chars(text, self.lang)
        known = self.tokenizer.id
        out, dropped = [], set()
        for ch in norm:
            if "c:" + ch in known or ch == " ":
                out.append(ch)
            elif _PAUSE_LIKE.get(ch) and "c:" + _PAUSE_LIKE[ch] in known:
                out.append(_PAUSE_LIKE[ch])
            else:
                dropped.add(ch)
                out.append(" ")
        if dropped:
            warnings.warn(f"unsupported characters skipped: {''.join(sorted(dropped))!r} "
                          f"(this model reads {'Latin' if self.lang == 'en' else self.lang} script only)", stacklevel=3)
        return re.sub(r"\s+", " ", "".join(out)).strip()

    def _chunks(self, norm: str) -> list[str]:
        chunks = []
        for sent in _SENTENCE_END.split(norm):
            while len(sent) > _MAX_CHUNK:
                cut = sent.rfind(",", 0, _MAX_CHUNK)
                cut = cut + 1 if cut > 0 else sent.rfind(" ", 0, _MAX_CHUNK)
                if cut <= 0:
                    cut = _MAX_CHUNK
                chunks.append(sent[:cut].strip())
                sent = sent[cut:].strip()
            chunks.append(sent.strip())
        return [c for c in chunks if any(ch.isalpha() for ch in c)]

    def _ids(self, chunk: str) -> list[int]:
        ids = [self.tokenizer.id["c:" + ch] for ch in chunk]
        if self.tokenizer.add_blank:  # Matcha convention: blank (id 0) between and around every symbol
            out = [0] * (2 * len(ids) + 1)
            out[1::2] = ids
            ids = out
        return ids

    # ------------------------------------------------------------------ audio files
    def save_wav(self, wav: np.ndarray, path: str | Path) -> None:
        """16-bit PCM WAV via the standard library (no soundfile needed)."""
        pcm = (np.clip(wav, -1.0, 1.0) * 32767.0).astype("<i2")
        with wave.open(str(path), "wb") as fh:
            fh.setnchannels(1)
            fh.setsampwidth(2)
            fh.setframerate(self.sample_rate)
            fh.writeframes(pcm.tobytes())

    def tts_to_file(self, text: str, path: str | Path, **kw) -> Path:
        self.save_wav(self.synthesize(text, **kw), path)
        return Path(path)
