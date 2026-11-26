"""Week-1 filler test (TRD §4.4, §10.3): does Whisper keep "umm"s?

Record ~10 short answers with fillers on your phone, count the fillers by ear,
and list them in CLIPS_DIR/labels.csv:

    file,fillers
    clip01.wav,4
    clip02.m4a,7

Then, from backend/ with the venv active and DEV_GROQ_API_KEY set in .env:

    python scripts/filler_test.py path/to/clips --out ../docs/SPIKE-week1-fillers.md

Each clip is transcribed twice (with and without the filler prompt). Pass:
with the prompt, Whisper keeps >= 80% of the hand-counted fillers.
This calls the real Groq API on YOUR dev key (2 calls per clip).
"""

from __future__ import annotations

import argparse
import asyncio
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))  # make `app` importable

import httpx  # noqa: E402

from app.analysis.text_metrics import find_fillers  # noqa: E402
from app.core.config import get_settings  # noqa: E402
from app.core.errors import ProviderError  # noqa: E402
from app.core.redaction import install_log_redaction  # noqa: E402
from app.providers.groq_stt import FILLER_PROMPT, GroqWhisperStt  # noqa: E402

MIME = {".wav": "audio/wav", ".m4a": "audio/mp4", ".mp3": "audio/mpeg",
        ".ogg": "audio/ogg", ".opus": "audio/ogg", ".flac": "audio/flac"}
PASS_RECALL = 0.80
PAUSE_BETWEEN_CALLS_S = 1.5  # stay well inside the free-tier rate limit


async def run(clips_dir: Path) -> str:
    settings = get_settings()
    if not settings.dev_groq_api_key:
        sys.exit("Set DEV_GROQ_API_KEY in backend/.env first.")
    labels = list(csv.DictReader((clips_dir / "labels.csv").open(encoding="utf-8")))
    rows = []
    async with httpx.AsyncClient() as client:
        stt = GroqWhisperStt(settings.dev_groq_api_key.get_secret_value(), client, settings)
        for row in labels:
            path = clips_dir / row["file"].strip()
            hand = int(row["fillers"])
            mime = MIME.get(path.suffix.lower(), "application/octet-stream")
            audio = path.read_bytes()
            result = {"file": path.name, "hand": hand}
            label_times = parse_events(row.get("events"))
            for label, prompt in (("with", FILLER_PROMPT), ("without", None)):
                try:
                    t = await stt.transcribe(audio, mime, prompt=prompt, filename=path.name)
                    fillers = find_fillers(t.words, t.segments)
                    result[label] = len(fillers)
                    result[f"{label}_words"] = ", ".join(f.word for f in fillers) or "-"
                    if label_times is not None:
                        matched = match_times(label_times, [f.start for f in fillers])
                        result[f"{label}_timed"] = matched
                        result[f"{label}_extra"] = len(fillers) - matched
                    if label == "with":
                        result["text"] = t.text
                except ProviderError as e:
                    result[label] = None
                    result[f"{label}_words"] = f"error: {type(e).__name__}"
                await asyncio.sleep(PAUSE_BETWEEN_CALLS_S)
            rows.append(result)
            print(f"{path.name}: hand={hand} with_prompt={result['with']} "
                  f"without={result['without']}")
    return report(rows)


MATCH_TOLERANCE_S = 0.4


def parse_events(value: str | None) -> list[float] | None:
    """Optional labels.csv column: '2.31:Uh;7.90:Um' (seconds from clip start)."""
    if not value:
        return None
    return [float(part.split(":")[0]) for part in value.split(";") if part.strip()]


def match_times(labelled: list[float], detected: list[float]) -> int:
    """One-to-one matches within ±0.4 s: proves Whisper found THAT filler, not just the right count."""
    free = sorted(detected)
    hits = 0
    for t in sorted(labelled):
        best = min(free, key=lambda d: abs(d - t), default=None)
        if best is not None and abs(best - t) <= MATCH_TOLERANCE_S:
            free.remove(best)
            hits += 1
    return hits


def recall(rows, key: str) -> float:
    total = sum(r["hand"] for r in rows)
    kept = sum(min(r[key] or 0, r["hand"]) for r in rows)
    return kept / total if total else 0.0


def report(rows) -> str:
    r_with, r_without = recall(rows, "with"), recall(rows, "without")
    over = [r["file"] for r in rows if (r["with"] or 0) > r["hand"]]
    lines = [
        "# Week-1 filler test results", "",
        f"Clips: {len(rows)} · hand-counted fillers: {sum(r['hand'] for r in rows)}", "",
        "| Clip | By ear | With prompt | Without prompt | Fillers found (with prompt) |",
        "|---|---:|---:|---:|---|",
    ]
    for r in rows:
        lines.append(f"| {r['file']} | {r['hand']} | {r['with']} | {r['without']} | {r['with_words']} |")
    verdict = "PASS ✅" if r_with >= PASS_RECALL else "FAIL ❌"
    lines += [
        "",
        f"**Kept with prompt: {r_with:.0%}** · without prompt: {r_without:.0%} · "
        f"target ≥ {PASS_RECALL:.0%} → **{verdict}**",
        "",
        "Over-counted clips (app found more than you heard; check for false positives): "
        + (", ".join(over) if over else "none"),
        "",
    ]
    if all("with_timed" in r for r in rows):
        total = sum(r["hand"] for r in rows)
        tw = sum(r["with_timed"] for r in rows)
        to = sum(r["without_timed"] for r in rows)
        extra = sum(r["with_extra"] for r in rows)
        lines += [
            f"**Time-matched (±{MATCH_TOLERANCE_S} s) with prompt: {tw}/{total} = {tw / total:.0%}** · "
            f"without prompt: {to}/{total} = {to / total:.0%}",
            "",
            f"Detected fillers with no label nearby (with prompt): {extra}. These are either real fillers "
            "the annotators didn't label, or false positives; listen to a few.",
            "",
        ]
    lines += [
        "## Transcripts (with prompt)", "",
    ]
    for r in rows:
        lines.append(f"- **{r['file']}**: {r.get('text', '-')}")
    return "\n".join(lines) + "\n"


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("clips_dir", type=Path)
    ap.add_argument("--out", type=Path, help="write the markdown report here")
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # Windows console
    install_log_redaction()
    md = asyncio.run(run(args.clips_dir))
    print("\n" + md)
    if args.out:
        args.out.write_text(md, encoding="utf-8")
        print(f"Saved {args.out}")


if __name__ == "__main__":
    main()
