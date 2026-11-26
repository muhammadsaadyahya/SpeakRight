"""Week-2 check (TRD §4.3, §10.3): is Opus good enough instead of WAV?

For each WAV answer: encode to Ogg/Opus (~24-32 kbps, like the phone would for
public use), then compare on the SAME answer:
- size and upload saving
- Whisper: word error between the two transcripts, filler counts, word timestamps
- pitch (pyin on 16 kHz): variation and range in semitones

From backend/:
    python scripts/opus_compare.py ../spike_data/phone/app_flutter/recordings --out ../docs/SPIKE-week2-opus.md

Uses DEV_GROQ_API_KEY (2 Whisper calls per answer). Pass thresholds from TRD §10.3.
"""

from __future__ import annotations

import argparse
import asyncio
import io
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import httpx  # noqa: E402
import librosa  # noqa: E402
import numpy as np  # noqa: E402
import soundfile as sf  # noqa: E402

from app.analysis.acoustic import SR, load_audio_16k, pitch_summary, pitch_track  # noqa: E402
from app.analysis.text_metrics import find_fillers, normalise  # noqa: E402
from app.core.config import get_settings  # noqa: E402
from app.core.errors import ProviderRateLimitError  # noqa: E402
from app.core.redaction import install_log_redaction  # noqa: E402
from app.providers.groq_stt import GroqWhisperStt  # noqa: E402

WER_MAX = 0.02
FILLER_TOL = 1
TS_TOL_S = 0.050
PITCH_TOL_ST = 0.3
TARGET_KBPS = (24, 32)


def encode_opus(y: np.ndarray, level: float) -> bytes:
    buf = io.BytesIO()
    sf.write(buf, y, SR, format="OGG", subtype="OPUS", compression_level=level)
    return buf.getvalue()


def pick_level(y: np.ndarray) -> tuple[bytes, float, float]:
    """libsndfile maps compression_level 0..1 to Opus bitrate (high..low). Find ~24-32 kbps."""
    dur = len(y) / SR
    best = None
    # Measured: level 0.9 ≈ 27 kbps for 16 kHz speech (0.7 ≈ 83, 1.0 ≈ 6), so search near 0.9.
    for level in (0.86, 0.88, 0.9, 0.92, 0.94):
        data = encode_opus(y, level)
        kbps = len(data) * 8 / dur / 1000
        if best is None or abs(kbps - 28) < abs(best[2] - 28):
            best = (data, level, kbps)
    return best


def decode_16k(data: bytes) -> np.ndarray:
    y, sr = sf.read(io.BytesIO(data), dtype="float32")
    if y.ndim > 1:
        y = y.mean(axis=1)
    return librosa.resample(y, orig_sr=sr, target_sr=SR) if sr != SR else y


def wer(ref: list[str], hyp: list[str]) -> float:
    d = list(range(len(hyp) + 1))
    for i in range(1, len(ref) + 1):
        prev, d[0] = d[0], i
        for j in range(1, len(hyp) + 1):
            cur = d[j]
            d[j] = min(d[j] + 1, d[j - 1] + 1, prev + (ref[i - 1] != hyp[j - 1]))
            prev = cur
    return d[len(hyp)] / max(len(ref), 1)


def words(t) -> list[str]:
    return [w for w in (normalise(x) for x in re.split(r"\s+", t.text)) if w]


async def transcribe(stt, data: bytes, mime: str, name: str):
    for _ in range(5):
        try:
            return await stt.transcribe(data, mime, filename=name)
        except ProviderRateLimitError as e:
            await asyncio.sleep((e.retry_after_s or 20) + 1)
    raise RuntimeError("rate limited")


async def run(folder: Path) -> str:
    s = get_settings()
    if not s.dev_groq_api_key:
        sys.exit("Set DEV_GROQ_API_KEY in backend/.env")
    files = sorted(folder.rglob("*.wav"))
    rows = []
    async with httpx.AsyncClient() as client:
        stt = GroqWhisperStt(s.dev_groq_api_key.get_secret_value(), client, s)
        for f in files:
            y = load_audio_16k(f)
            dur = len(y) / SR
            if dur < 3:
                continue
            wav = f.read_bytes()
            opus, level, kbps = pick_level(y)
            tw = await transcribe(stt, wav, "audio/wav", f.name)
            await asyncio.sleep(3)
            to = await transcribe(stt, opus, "audio/ogg", f.stem + ".ogg")
            await asyncio.sleep(3)
            ww, wo = words(tw), words(to)
            fw, fo = len(find_fillers(tw.words, tw.segments)), len(find_fillers(to.words, to.segments))
            # timestamps: compare words at the same position when the texts agree there
            diffs = [abs(a.start - b.start) for a, b in zip(tw.words, to.words)
                     if normalise(a.text) == normalise(b.text)]
            ts_med = float(np.median(diffs)) if diffs else float("nan")
            pw, po = pitch_track(y), pitch_track(decode_16k(opus))
            sw_, so = (pitch_summary(pw) if pw else None), (pitch_summary(po) if po else None)
            rows.append(dict(name=f.name[:8], dur=dur, wav_kb=len(wav) / 1024, opus_kb=len(opus) / 1024,
                             kbps=kbps, level=level, wer=wer(ww, wo), fw=fw, fo=fo, ts=ts_med,
                             sd=(sw_["sd_st"], so["sd_st"]) if sw_ and so else None,
                             rng=(sw_["range_st"], so["range_st"]) if sw_ and so else None))
            print(f"{f.name[:8]} {dur:5.1f}s wav {len(wav)/1024:6.0f} KB -> opus {len(opus)/1024:5.0f} KB "
                  f"({kbps:.0f} kbps) WER {rows[-1]['wer']:.1%} fillers {fw}/{fo} ts {ts_med*1000:.0f} ms")
    return report(rows)


def report(rows) -> str:
    ok = lambda b: "✅" if b else "❌"  # noqa: E731
    lines = ["# Week-2 check: WAV vs Opus on the same answers", "",
             f"{len(rows)} real interview answers (Samsung A15, voiceRecognition). Opus encoded on the laptop "
             "with libsndfile; Whisper = Groq whisper-large-v3-turbo with the filler prompt.", "",
             "| Answer | Length s | WAV KB | Opus KB (kbps) | Word diff | Fillers WAV/Opus | Timestamp diff ms | Pitch σ st WAV/Opus | Range st WAV/Opus |",
             "|---|---:|---:|---:|---:|---:|---:|---:|---:|"]
    for r in rows:
        sd = f"{r['sd'][0]:.2f} / {r['sd'][1]:.2f}" if r["sd"] else "-"
        rg = f"{r['rng'][0]:.1f} / {r['rng'][1]:.1f}" if r["rng"] else "-"
        lines.append(f"| {r['name']} | {r['dur']:.0f} | {r['wav_kb']:.0f} | {r['opus_kb']:.0f} ({r['kbps']:.0f}) | "
                     f"{r['wer']:.1%} | {r['fw']} / {r['fo']} | {r['ts']*1000:.0f} | {sd} | {rg} |")
    tot_w = sum(r["wav_kb"] for r in rows); tot_o = sum(r["opus_kb"] for r in rows)
    mean_wer = float(np.mean([r["wer"] for r in rows]))
    fill_ok = all(abs(r["fw"] - r["fo"]) <= FILLER_TOL for r in rows)
    ts_vals = [r["ts"] for r in rows if not np.isnan(r["ts"])]
    ts_ok = bool(ts_vals) and float(np.median(ts_vals)) <= TS_TOL_S
    sd_ok = all(abs(r["sd"][0] - r["sd"][1]) <= PITCH_TOL_ST for r in rows if r["sd"])
    rg_ok = all(abs(r["rng"][0] - r["rng"][1]) <= PITCH_TOL_ST * 3 for r in rows if r["rng"])
    lines += ["", f"- **Size:** {tot_w:.0f} KB WAV → {tot_o:.0f} KB Opus (**{100 * (1 - tot_o / tot_w):.0f}% smaller**).",
              f"- {ok(mean_wer < WER_MAX)} Word difference between transcripts: mean **{mean_wer:.1%}** (target < {WER_MAX:.0%}).",
              f"- {ok(fill_ok)} Filler counts within ±{FILLER_TOL} on every answer.",
              f"- {ok(ts_ok)} Word timestamps: median shift {float(np.median(ts_vals))*1000 if ts_vals else float('nan'):.0f} ms (target ≤ {TS_TOL_S*1000:.0f} ms).",
              f"- {ok(sd_ok)} Pitch variation (σ) within {PITCH_TOL_ST} st on every answer.",
              f"- {ok(rg_ok)} Pitch range within {PITCH_TOL_ST*3:.1f} st on every answer.",
              "", "Sentence-ending direction is not compared here: that method is being reworked (TRD §7.2)."]
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folder", type=Path)
    ap.add_argument("--out", type=Path)
    a = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    install_log_redaction()
    md = asyncio.run(run(a.folder))
    print("\n" + md)
    if a.out:
        a.out.write_text(md, encoding="utf-8")


if __name__ == "__main__":
    main()
