"""Build a filler-test set from PodcastFillers (no phone needed).

Sources:
- Hand-labelled fillers: PodcastFillers.csv from Zenodo (record 7121457),
  licence CC-NC (non-commercial research). 85,803 labelled events.
- Clip audio: Hugging Face `ylacombe/podcast_fillers_processed` (CC-BY 3.0
  podcasts only), fetched one clip at a time through the public
  datasets-server rows API, so no Parquet library is needed.

The HF transcripts were made by Whisper, so they are NOT used as truth. Truth
= hand-labelled "Uh"/"Um" events inside each clip's time range.

From backend/:
    python scripts/podcastfillers_prepare.py --csv ../spike_data/podcastfillers/PodcastFillers.csv \
        --out ../spike_data/podcastfillers/clips --n 10

Writes clipNN.wav (16 kHz mono), labels.csv (file, fillers, events) for
filler_test.py, and ATTRIBUTION.md (CC-BY requires credit). Keep it all out
of git (spike_data/ is git-ignored). Testing only, never commercial use.
"""

from __future__ import annotations

import argparse
import csv
import io
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import httpx  # noqa: E402
import soundfile as sf  # noqa: E402

from app.analysis.acoustic import SR, load_audio_16k  # noqa: E402

ROWS_API = "https://datasets-server.huggingface.co/rows"
DATASET = dict(dataset="ylacombe/podcast_fillers_processed", config="CC_BY_3.0", split="train")
TOTAL_ROWS = 17942
FILLER_LABELS = {"Uh", "Um"}


def norm(name: str) -> str:
    """'Education-Factory_Teens Talking' and 'Education-Factory_Teens_Talking' → same key."""
    return re.sub(r"[^a-z0-9]", "", name.lower())


def load_events(csv_path: Path) -> dict[str, list[tuple[float, float, str]]]:
    events: dict[str, list[tuple[float, float, str]]] = defaultdict(list)
    with csv_path.open(encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["label_consolidated_vocab"] in FILLER_LABELS:
                events[norm(r["podcast_filename"])].append(
                    (float(r["event_start_inepisode"]), float(r["event_end_inepisode"]),
                     r["label_consolidated_vocab"])
                )
    return events


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--csv", type=Path, required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--n", type=int, default=10)
    ap.add_argument("--min-s", type=float, default=20.0)
    ap.add_argument("--max-s", type=float, default=30.0)
    ap.add_argument("--min-fillers", type=int, default=2)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    events = load_events(args.csv)
    print(f"Labelled Uh/Um events: {sum(len(v) for v in events.values())} in {len(events)} episodes")
    args.out.mkdir(parents=True, exist_ok=True)

    chosen, used_podcasts = [], set()
    stride = TOTAL_ROWS // 60  # sample across the whole dataset, not just the first podcast
    with httpx.Client(timeout=60) as client:
        for offset in range(0, TOTAL_ROWS, stride):
            if len(chosen) >= args.n:
                break
            rows = client.get(ROWS_API, params={**DATASET, "offset": offset, "length": 100}).json()["rows"]
            for item in rows:
                row = item["row"]
                key = norm(row["source_podcast"])
                dur = row["end"] - row["start"]
                if key in used_podcasts or key not in events or not (args.min_s <= dur <= args.max_s):
                    continue
                inside = [(s - row["start"], e - row["start"], lab) for s, e, lab in events[key]
                          if s >= row["start"] and e <= row["end"]]
                if len(inside) < args.min_fillers:
                    continue
                src = row["audio"][0]["src"]
                mp3 = client.get(src).content
                tmp = args.out / "_tmp.mp3"
                tmp.write_bytes(mp3)
                y = load_audio_16k(tmp)
                tmp.unlink()
                name = f"clip{len(chosen) + 1:02d}.wav"
                sf.write(args.out / name, y, SR, subtype="PCM_16")
                chosen.append({"file": name, "row": row, "events": sorted(inside)})
                used_podcasts.add(key)
                print(f"{name}: {row['source_podcast']} {dur:.1f}s, {len(inside)} labelled fillers")
                if len(chosen) >= args.n:
                    break

    with (args.out / "labels.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["file", "fillers", "events", "podcast", "start_in_episode", "end_in_episode"])
        for c in chosen:
            w.writerow([c["file"], len(c["events"]),
                        ";".join(f"{s:.2f}:{lab}" for s, _, lab in c["events"]),
                        c["row"]["source_podcast"], f"{c['row']['start']:.2f}", f"{c['row']['end']:.2f}"])

    lines = ["# Test clips: attribution", "",
             "Audio: podcasts from SoundCloud under **CC-BY 3.0**, via the PodcastFillers dataset",
             "(Zhu, Caceres & Salamon, *Filler Word Detection and Classification: A Dataset and Benchmark*,",
             "INTERSPEECH 2022) and the Hugging Face set `ylacombe/podcast_fillers_processed`.",
             "Filler labels: PodcastFillers metadata, **non-commercial research licence**.",
             "Used only to test SpeakRight locally; not redistributed.", ""]
    lines += [f"- {c['file']}: *{c['row']['source_podcast']}* ({c['row']['start']:.1f}–{c['row']['end']:.1f} s)"
              for c in chosen]
    (args.out / "ATTRIBUTION.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"\nSaved {len(chosen)} clips, labels.csv and ATTRIBUTION.md in {args.out}")
    if len(chosen) < args.n:
        print("Fewer clips than asked; try --min-fillers 1 or --min-s 15.")


if __name__ == "__main__":
    main()
