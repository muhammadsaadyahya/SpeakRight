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

    y, _ = librosa.load(str(path), sr=SR, mono=True)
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
