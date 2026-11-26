"""Analyse Mic Lab recordings for the week-1 spike (docs/SPIKE-week1-mic.md).

From backend/ with the venv active:

    python scripts/spike_mic_analyze.py path/to/mic_lab [--transcribe] [--out ../docs/SPIKE-week1-mic-results.md]

Reads every <take>.wav + <take>.json saved by the app's Mic Lab and checks:
  1. Gain:  quiet take must be clearly quieter (median speech level, dB) than the normal one
  2. Noise: VAD ends the turn by silence, soon after your last speech (fan not counted as speech)
  3. Pitch: librosa pyin contour is smooth; with --transcribe also Whisper word
            accuracy vs the passage and rising/falling endings
  4. Echo:  no speech detected in the 3 s after TTS ends
Volume is compared only within your own recordings, never as absolute loudness.
--transcribe calls the real Groq API with DEV_GROQ_API_KEY (pitch takes only).
"""

from __future__ import annotations

import argparse
import asyncio
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402

SR = 16000
FRAME = 512  # Silero v5 frame = 32 ms
SPEECH_P = 0.5

# Pass thresholds. PROPOSED starting values, recorded in the spike report.
GAIN_MIN_DROP_DB = 6.0  # quiet take must be >= 6 dB lower
NOISE_MAX_EXTRA_MS = 700  # turn must end within silence setting + 0.7 s of last speech
PITCH_MAX_JUMPS_PER_S = 0.5  # octave-error-like jumps (> 7 semitones between frames)


def load(take_json: Path):
    meta = json.loads(take_json.read_text(encoding="utf-8"))
    wav_path = take_json.with_suffix(".wav")
    y, sr = sf.read(wav_path, dtype="float32")
    if sr != SR or y.ndim != 1:
        raise ValueError(f"{wav_path.name}: expected 16 kHz mono, got {sr} Hz, shape {y.shape}")
    meta["_name"] = take_json.stem
    meta["_y"] = y
    return meta


def frame_db(y: np.ndarray) -> np.ndarray:
    n = len(y) // FRAME
    if n == 0:
        return np.array([])
    frames = y[: n * FRAME].reshape(n, FRAME)
    rms = np.sqrt(np.mean(frames**2, axis=1))
    return 20 * np.log10(np.maximum(rms, 1e-6))


def speech_level(meta) -> tuple[float | None, float]:
    """Loud-part level of the take: 95th percentile of 32 ms frame levels.

    Not "median of VAD speech frames": in a very quiet take the VAD only
    fires on the loudest bits, which biases that median upwards and hides
    the real drop (bug found on the first phone run).
    """
    db = frame_db(meta["_y"])
    if not len(db):
        return None, float("nan")
    return float(np.percentile(db, 95)), float(np.percentile(db, 10))


def config_key(m) -> str:
    return f"{m['source']} · NS {'on' if m['noise_suppress'] else 'off'} · EC {'on' if m['echo_cancel'] else 'off'}"


# ---------- 1. gain ----------
def gain_rows(takes):
    by = defaultdict(dict)
    for m in sorted(takes, key=lambda m: m["_name"]):
        if m["test"] in ("gainNormal", "gainQuiet"):
            by[config_key(m)][m["test"]] = m  # latest take wins
    rows = []
    for key, pair in sorted(by.items()):
        if len(pair) < 2:
            rows.append(f"| {key} | - | - | - | needs both takes |")
            continue
        n, _ = speech_level(pair["gainNormal"])
        q, _ = speech_level(pair["gainQuiet"])
        if n is None or q is None:
            rows.append(f"| {key} | {n} | {q} | - | no speech frames |")
            continue
        drop = n - q
        ok = "PASS ✅" if drop >= GAIN_MIN_DROP_DB else "FAIL ❌ (gain control likely)"
        rows.append(f"| {key} | {n:.1f} | {q:.1f} | {drop:.1f} | {ok} |")
    return rows


# ---------- 2. noise ----------
def noise_rows(takes):
    rows = []
    for m in takes:
        if m["test"] != "noise":
            continue
        probs = np.array(m.get("probs") or [])
        speech_idx = np.where(probs >= SPEECH_P)[0]
        end_ms = next((e["at_ms"] for e in m["events"] if e["type"] == "ended"), None)
        last_speech_ms = int((speech_idx[-1] + 1) * 32) if len(speech_idx) else None
        extra = (end_ms - last_speech_ms - m["silence_ms"]) if (end_ms and last_speech_ms) else None
        speech_share = len(speech_idx) / len(probs) if len(probs) else 0
        ok = (
            m["end_reason"] == "silence"
            and extra is not None
            and extra <= NOISE_MAX_EXTRA_MS
        )
        rows.append(
            f"| {config_key(m)} | {m['duration_ms']/1000:.1f} | {m['end_reason']} | "
            f"{'-' if extra is None else extra} | {speech_share:.0%} | "
            f"{'PASS ✅' if ok else 'CHECK ❌'} | _you: ended early? y/n_ |"
        )
    return rows


# ---------- 3. pitch ----------
def pitch_stats(y: np.ndarray):
    from app.analysis.acoustic import pitch_summary, pitch_track

    track = pitch_track(y)
    if track is None:
        return None
    return {**pitch_summary(track), "_track": track}


def wer(ref: str, hyp: str) -> float:
    norm = lambda s: re.sub(r"[^a-z' ]", " ", s.lower()).split()  # noqa: E731
    r, h = norm(ref), norm(hyp)
    d = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, d[0] = d[0], i
        for j in range(1, len(h) + 1):
            cur = d[j]
            d[j] = min(d[j] + 1, d[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
            prev = cur
    return d[len(h)] / max(len(r), 1)


async def transcribe_all(takes):
    import httpx

    from app.core.config import get_settings
    from app.providers.groq_stt import GroqWhisperStt

    settings = get_settings()
    if not settings.dev_groq_api_key:
        sys.exit("--transcribe needs DEV_GROQ_API_KEY in backend/.env")
    out = {}
    async with httpx.AsyncClient() as client:
        stt = GroqWhisperStt(settings.dev_groq_api_key.get_secret_value(), client, settings)
        for m in takes:
            wav = (m["_dir"] / f"{m['_name']}.wav").read_bytes()
            out[m["_name"]] = await stt.transcribe(wav, "audio/wav", filename=f"{m['_name']}.wav")
            await asyncio.sleep(1.5)
    return out


def pitch_rows(takes, transcripts):
    rows = []
    for m in takes:
        if m["test"] != "pitch":
            continue
        s = pitch_stats(m["_y"])
        if s is None:
            rows.append(f"| {config_key(m)} | too little voiced audio | | | | | | |")
            continue
        smooth = "PASS ✅" if s["jumps_per_s"] <= PITCH_MAX_JUMPS_PER_S else "FAIL ❌"
        w, endings = "-", "-"
        t = transcripts.get(m["_name"])
        if t is not None:
            w = f"{wer(m.get('reference_text') or '', t.text):.0%}"
            ok = total = 0
            for seg in t.segments:
                text = seg.text.strip()
                expected = "rising" if text.endswith("?") else "falling" if text.endswith((".", "!")) else None
                if expected:
                    from app.analysis.acoustic import ending_direction

                    total += 1
                    ok += ending_direction(s["_track"], seg.end) == expected
            endings = f"{ok}/{total}" if total else "-"
        rows.append(
            f"| {config_key(m)} | {s['voiced_ratio']:.0%} | {s['median_hz']:.0f} | {s['sd_st']:.2f} | "
            f"{s['range_st']:.1f} | {s['jumps_per_s']:.2f} {smooth} | {w} | {endings} |"
        )
    return rows


# ---------- 4. echo tail ----------
def echo_rows(takes):
    rows = []
    for m in takes:
        if m["test"] != "echoTail":
            continue
        probs = np.array(m.get("probs") or [])
        first_s = probs[: int(1000 / 32)]
        any_speech = bool((probs >= SPEECH_P).any())
        db = frame_db(m["_y"])
        head = float(np.mean(db[:9])) if len(db) >= 9 else float("nan")  # first ~300 ms
        tail = float(np.median(db[-31:])) if len(db) >= 31 else float("nan")  # last ~1 s
        rows.append(
            f"| {config_key(m)} | {m['tts_delay_ms']} | {first_s.max() if len(first_s) else 0:.2f} | "
            f"{head - tail:+.1f} | {'FAIL ❌ (TTS tail heard)' if any_speech else 'PASS ✅'} |"
        )
    return rows


def latency_rows(takes):
    vals = [m["start_listening_ms"] for m in takes if m.get("start_listening_ms") is not None]
    first = [m["first_frame_ms"] - (m.get("tts_ended_at_ms") or 0) for m in takes
             if m.get("first_frame_ms") is not None and m["test"] == "echoTail"]
    out = []
    if vals:
        out.append(f"- `startListening` time: median {np.median(vals):.0f} ms, max {max(vals)} ms ({len(vals)} takes)")
    if first:
        out.append(f"- TTS end → first mic frame: median {np.median(first):.0f} ms")
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mic_lab_dir", type=Path)
    ap.add_argument("--transcribe", action="store_true", help="Whisper on pitch takes (uses DEV_GROQ_API_KEY)")
    ap.add_argument("--out", type=Path)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # Windows console

    from app.core.redaction import install_log_redaction

    install_log_redaction()
    takes = []
    for j in sorted(args.mic_lab_dir.glob("*.json")):
        m = load(j)
        m["_dir"] = args.mic_lab_dir
        takes.append(m)
    if not takes:
        sys.exit(f"No Mic Lab takes found in {args.mic_lab_dir}")

    transcripts = {}
    if args.transcribe:
        transcripts = asyncio.run(transcribe_all([m for m in takes if m["test"] == "pitch"]))

    md = ["# Week-1 mic spike: measured results", "",
          f"Takes analysed: {len(takes)}", "", "## Timing", *latency_rows(takes), "",
          f"## 1. Gain test (pass: quiet ≥ {GAIN_MIN_DROP_DB:.0f} dB lower)", "",
          "| Config | Normal (p95 dB) | Quiet (p95 dB) | Drop dB | Result |", "|---|---:|---:|---:|---|",
          *gain_rows(takes), "",
          f"## 2. Noise test (pass: ended by silence ≤ setting + {NOISE_MAX_EXTRA_MS} ms after last speech)", "",
          "| Config | Length s | End reason | Extra ms | Speech frames | Auto check | Early cut? |",
          "|---|---:|---|---:|---:|---|---|", *noise_rows(takes), "",
          "## 3. Pitch / transcript", "",
          "| Config | Voiced | Median Hz | σ semitones | Range st (p5–p95) | Jumps/s (smooth) | Word error | Endings right |",
          "|---|---:|---:|---:|---:|---|---:|---:|", *pitch_rows(takes, transcripts), "",
          "## 4. Echo tail after TTS", "",
          "| Config | Wait ms | Max speech prob (1st s) | First 300 ms vs floor dB | Result |",
          "|---|---:|---:|---:|---|", *echo_rows(takes), ""]
    text = "\n".join(md)
    print(text)
    if args.out:
        args.out.write_text(text, encoding="utf-8")
        print(f"Saved {args.out}")


if __name__ == "__main__":
    main()
