"""Acoustic analysis with librosa (TRD §7.2).

Week 1: pitch tracking + sentence-ending direction, used by the spike and
file-analysis scripts. Week 3 builds the /v1/analysis/acoustic endpoint on it.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np

SR = 16000
HOP = 160  # 10 ms frames
ENDING_DELTA_ST = 1.5  # TRD §7.2: rising if > +1.5 st over the last 0.5 s


def load_audio_16k(path: str | Path) -> np.ndarray:
    """Any format soundfile/librosa can read (wav, mp3, flac, ogg) → 16 kHz mono float32."""
    import librosa

    # A path, or an in-memory file (the server never writes audio to disk, TRD D3)
    src = str(path) if isinstance(path, (str, Path)) else path
    y, _ = librosa.load(src, sr=SR, mono=True)
    return y.astype(np.float32)


@dataclass
class PitchTrack:
    times: np.ndarray  # seconds, one per 10 ms frame
    st: np.ndarray  # semitones relative to the speaker's median (NaN = unvoiced)
    median_hz: float
    voiced_ratio: float


def pitch_track(y: np.ndarray) -> PitchTrack | None:
    """librosa pyin, 65-400 Hz, 10 ms hop. Semitones make voices comparable."""
    import librosa

    f0, voiced, _ = librosa.pyin(y, fmin=65, fmax=400, sr=SR, frame_length=1024, hop_length=HOP)
    times = librosa.times_like(f0, sr=SR, hop_length=HOP)
    v = voiced & ~np.isnan(f0)
    if v.sum() < 10:
        return None
    med = float(np.median(f0[v]))
    st = np.full(f0.shape, np.nan)
    st[v] = 12 * np.log2(f0[v] / med)
    return PitchTrack(times=times, st=st, median_hz=med, voiced_ratio=float(v.mean()))


def pitch_summary(track: PitchTrack) -> dict:
    sv = track.st[~np.isnan(track.st)]
    voiced_s = len(sv) * HOP / SR
    jumps = int(np.sum(np.abs(np.diff(sv)) > 7))  # octave-error-like jumps
    return {
        "voiced_ratio": track.voiced_ratio,
        "median_hz": track.median_hz,
        "sd_st": float(np.std(sv)),
        # p5-p95, not max-min: pyin octave errors would inflate max-min (TRD §7.2)
        "range_st": float(np.percentile(sv, 95) - np.percentile(sv, 5)),
        "jumps_per_s": jumps / voiced_s if voiced_s else 0.0,
    }


TRAILING_DROP_DB = 6.0  # TRD §7.2: last word > 6 dB quieter than its sentence = trailing off
ENDING_WORD_DELTA_ST = 1.0  # method C (week 3): last word vs sentence median


def _median_in(times: np.ndarray, values: np.ndarray, a: float, b: float) -> float | None:
    m = (times >= a) & (times <= b) & ~np.isnan(values)
    return float(np.median(values[m])) if m.sum() >= 3 else None


def ending_by_last_word(track: PitchTrack, sent_start: float, word_start: float,
                        word_end: float) -> str:
    """Week-3 method C: pitch of the sentence's last word vs the sentence median.
    7/12 right on the owner's recordings (best of 4 methods), so it's EXPERIMENTAL:
    shown in the report, not scored."""
    last = _median_in(track.times, track.st, word_start, word_end + 0.15)
    whole = _median_in(track.times, track.st, sent_start, word_end)
    if last is None or whole is None:
        return "n/a"
    d = last - whole
    return "rising" if d > ENDING_WORD_DELTA_ST else "falling" if d < -ENDING_WORD_DELTA_ST else "flat"


def rms_db(y: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """10 ms frames → (times, dB). Only ever compared within the same answer."""
    import librosa

    rms = librosa.feature.rms(y=y, frame_length=400, hop_length=HOP)[0]
    times = librosa.times_like(rms, sr=SR, hop_length=HOP)
    return times, 20 * np.log10(np.maximum(rms, 1e-6))


def analyse_answer(y: np.ndarray, transcript) -> dict:
    """Everything acoustic for one answer: pitch, volume, trailing off, endings.
    `transcript` gives the word timings and punctuation (sentence boundaries)."""
    from app.analysis.text_metrics import align_punctuation, sentences

    out: dict = {"pitch": None, "volume": None, "statements": 0, "trailing": 0,
                 "trailing_ratio": None, "endings": {"rising": 0, "falling": 0, "flat": 0,
                                                     "n/a": 0, "experimental": True}}
    if len(y) < SR // 2:
        return out
    track = pitch_track(y)
    if track is not None:
        p = pitch_summary(track)
        out["pitch"] = {k: round(v, 2) for k, v in p.items()}
    times, db = rms_db(y)
    words = transcript.words
    if not words:
        return out
    speech = np.zeros_like(db, dtype=bool)
    for w in words:
        speech |= (times >= w.start) & (times <= w.end)
    if speech.sum() > 10:
        sp = db[speech]
        out["volume"] = {"median_db": round(float(np.median(sp)), 1),
                         "variation_db": round(float(np.std(sp)), 1)}
    marks = align_punctuation(transcript)
    for sent in sentences(transcript, marks):
        ws = sent.words(transcript)
        if len(ws) < 3:
            continue
        last = ws[-1]
        if sent.kind == "statement":
            out["statements"] += 1
            whole = _median_in(times, db, ws[0].start, last.end)
            tail = _median_in(times, db, last.start, last.end)
            if whole is not None and tail is not None and whole - tail > TRAILING_DROP_DB:
                out["trailing"] += 1
            if track is not None:
                out["endings"][ending_by_last_word(track, ws[0].start, last.start, last.end)] += 1
    if out["statements"]:
        out["trailing_ratio"] = round(out["trailing"] / out["statements"], 2)
    return out


def ending_direction(track: PitchTrack, end_s: float) -> str:
    """Pitch slope over the last 0.5 s before end_s → rising / falling / flat / n/a."""
    mask = (track.times >= end_s - 0.5) & (track.times <= end_s) & ~np.isnan(track.st)
    if mask.sum() < 5:
        return "n/a"
    slope, _ = np.polyfit(track.times[mask], track.st[mask], 1)
    delta = slope * 0.5
    if delta > ENDING_DELTA_ST:
        return "rising"
    if delta < -ENDING_DELTA_ST:
        return "falling"
    return "flat"
