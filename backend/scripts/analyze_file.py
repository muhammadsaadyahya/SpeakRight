"""Analyse any audio file(s): pitch, pace, fillers, endings, plus how long pyin takes here.

From backend/ with the venv active:
    python scripts/analyze_file.py path/to/a.wav path/to/b.mp3 [--no-transcribe]

Audio is converted to 16 kHz mono first (as the app records). Transcription
uses Groq Whisper with DEV_GROQ_API_KEY from backend/.env (with the filler
prompt). --no-transcribe gives pitch numbers only, without any network call.
"""

from __future__ import annotations

import argparse
import asyncio
import io
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import soundfile as sf  # noqa: E402

from app.analysis.acoustic import SR, ending_direction, load_audio_16k, pitch_summary, pitch_track  # noqa: E402
from app.analysis.text_metrics import find_fillers, normalise  # noqa: E402


async def transcribe(y):
    import httpx

    from app.core.config import get_settings
    from app.providers.groq_stt import GroqWhisperStt

    settings = get_settings()
    if not settings.dev_groq_api_key:
        sys.exit("Set DEV_GROQ_API_KEY in backend/.env, or use --no-transcribe.")
    buf = io.BytesIO()
    sf.write(buf, y, SR, format="WAV", subtype="PCM_16")
    async with httpx.AsyncClient() as client:
        stt = GroqWhisperStt(settings.dev_groq_api_key.get_secret_value(), client, settings)
        return await stt.transcribe(buf.getvalue(), "audio/wav")


def analyse(path: Path, do_transcribe: bool) -> str:
    y = load_audio_16k(path)
    dur = len(y) / SR
    out = [f"## {path.name} ({dur:.1f} s)"]

    t0 = time.perf_counter()
    track = pitch_track(y)
    pyin_s = time.perf_counter() - t0
    out.append(f"- pyin time on this laptop: **{pyin_s:.1f} s** ({pyin_s / dur * 90:.1f} s per 90 s of audio; target ≤ 5 s)")
    if track is None:
        out.append("- pitch: too little voiced audio")
    else:
        p = pitch_summary(track)
        mono = " (monotone?)" if p["sd_st"] < 1.5 else ""
        out.append(f"- pitch: median {p['median_hz']:.0f} Hz · variation σ {p['sd_st']:.2f} st{mono} · "
                   f"range {p['range_st']:.1f} st · voiced {p['voiced_ratio']:.0%} · jumps/s {p['jumps_per_s']:.2f}")

    if do_transcribe:
        t0 = time.perf_counter()
        t = asyncio.run(transcribe(y))
        stt_s = time.perf_counter() - t0
        fillers = find_fillers(t.words, t.segments)
        content = [w for w in t.words if normalise(w.text)]
        speaking_min = (content[-1].end - content[0].start) / 60 if len(content) > 1 else 0
        filler_idx = {f.index for f in fillers}
        wpm = (len(content) - len(filler_idx)) / speaking_min if speaking_min else 0
        fpm = len(fillers) / speaking_min if speaking_min else 0
        out.append(f"- Whisper round trip: {stt_s:.2f} s")
        out.append(f"- pace: **{wpm:.0f} wpm** (target 130–160) · fillers: **{len(fillers)}** "
                   f"({fpm:.1f}/min): {', '.join(f'{f.word}@{f.start:.1f}s' for f in fillers) or 'none'}")
        if track is not None:
            ends = {"statement": [], "question": []}
            for seg in t.segments:
                txt = seg.text.strip()
                kind = "question" if txt.endswith("?") else "statement" if txt.endswith((".", "!")) else None
                if kind:
                    ends[kind].append(ending_direction(track, seg.end))
            st = ends["statement"]
            if st:
                out.append(f"- statement endings: {st.count('falling')} falling, {st.count('rising')} rising "
                           f"(uptalk {st.count('rising') / len(st):.0%}), {st.count('flat')} flat, {st.count('n/a')} n/a")
        out.append(f"- transcript: {t.text}")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--no-transcribe", action="store_true")
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    from app.core.redaction import install_log_redaction

    install_log_redaction()
    for f in args.files:
        print(analyse(f, not args.no_transcribe) + "\n")


if __name__ == "__main__":
    main()
