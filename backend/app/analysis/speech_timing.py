"""Put Whisper's word timestamps on the REAL silences (TRD §7.1, week-3 finding).

Whisper stretches words over the silence next to them: on real answers the first word
"It" spanned 0-14.6 s of thinking time, "So," lasted 11.9 s and "like," 1.5 s. Every
pause-based number (pace, mid-sentence pauses, speaking speed, "like" as a filler)
then comes out wrong, because the pauses are hidden inside words.

The phone's Silero VAD already labels every 32 ms frame as speech or not, and handles
background noise (laptop fan) better than an energy threshold. The app sends those
speech regions with each answer; here each word is clipped to the speech region it
belongs to, so silence becomes a gap between words again.

Which region a stretched word belongs to: a word that overlaps several regions is put
in the one that NO other word overlaps if there is one (that speech must be this word:
"So," said at 0.9 s then 10 s of silence), else the one it overlaps most.

When regions are missing (older app, no-answer turns), text_metrics.unstretch's
length-cap rule is the fallback, so the report never breaks.
"""

from __future__ import annotations

from app.providers.base import Transcript, Word

# Silero marks speech start a little late (hysteresis 0.5/0.35 on 32 ms frames): in the
# owner's interview a stretched "I" ended 4 ms before the region began and was missed.
PAD_START_S = 0.15
PAD_END_S = 0.10
MERGE_GAP_S = 0.25  # VAD dips shorter than this are inside speech (= ARTICULATION_GAP_S)
MIN_WORD_S = 0.05
MAX_REGIONS = 2000  # a 3-min answer has far fewer; guards against junk input


def parse_regions(raw: object) -> list[tuple[float, float]]:
    """[[startMs, endMs], ...] from the app -> merged (start_s, end_s), or [] if invalid."""
    if not isinstance(raw, list) or len(raw) > MAX_REGIONS:
        return []
    out: list[tuple[float, float]] = []
    for r in raw:
        if (not isinstance(r, (list, tuple)) or len(r) != 2
                or not all(isinstance(x, (int, float)) for x in r) or r[1] <= r[0] or r[0] < 0):
            return []
        out.append((round(max(0.0, r[0] / 1000 - PAD_START_S), 3), round(r[1] / 1000 + PAD_END_S, 3)))
    out.sort()
    merged: list[tuple[float, float]] = []
    for s, e in out:
        if merged and s - merged[-1][1] < MERGE_GAP_S:
            merged[-1] = (merged[-1][0], max(merged[-1][1], e))
        else:
            merged.append((s, e))
    return merged


def _overlap(a0: float, a1: float, b0: float, b1: float) -> float:
    return max(0.0, min(a1, b1) - max(a0, b0))


def snap_words(words: list[Word], regions: list[tuple[float, float]]) -> list[Word]:
    if not regions or not words:
        return words
    hits = [[k for k, (s, e) in enumerate(regions) if _overlap(w.start, w.end, s, e) > 0]
            for w in words]
    users = [0] * len(regions)
    for h in hits:
        for k in h:
            users[k] += 1
    out: list[Word] = []
    prev_end = 0.0
    for w, h in zip(words, hits):
        start, end = w.start, w.end
        if h:
            # orphan region (only this word touches it) first, then the biggest overlap
            k = min(h, key=lambda k: (users[k] > 1,
                                      -_overlap(w.start, w.end, *regions[k])))
            rs, re_ = regions[k]
            start, end = max(start, rs), min(end, re_)
        start = max(start, prev_end)  # keep words in order
        if end - start < MIN_WORD_S:
            end = start + MIN_WORD_S
        out.append(Word(text=w.text, start=round(start, 3), end=round(end, 3)))
        prev_end = end
    return out


def snap_to_speech(t: Transcript, raw_regions: object) -> Transcript:
    regions = parse_regions(raw_regions)
    if not regions:
        return t
    return t.model_copy(update={"words": snap_words(t.words, regions)})
