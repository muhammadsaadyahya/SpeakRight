"""Metrics computed from Whisper words + timestamps (TRD §7.1).

Week 1: filler detection only (the filler test needs it). The rest of §7.1
(hedges, pace, pauses, speed-up, articulation rate) arrives in week 3.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.providers.base import Segment, Word

# um, umm, ummm, uh, uhh, uhm, er, erm, ah, hmm, hm ... (any number of repeated letters)
_FILLER_RE = re.compile(r"^(u+m+|u+h+m*|e+r+m*|a+h+|h+m+)$")
_STRIP = ".,!?;:\"'()[]…-–—"

LIKE_PAUSE_S = 0.3  # "like" + pause > 0.3 s counts as a filler


@dataclass(frozen=True)
class Filler:
    index: int  # position in the word list
    word: str  # normalised form, e.g. "um" or "like"
    start: float


def normalise(token: str) -> str:
    return token.strip().strip(_STRIP).lower()


def _segment_first_word_indexes(words: list[Word], segments: list[Segment]) -> set[int]:
    firsts: set[int] = set()
    i = 0
    for seg in segments:
        while i < len(words) and words[i].start < seg.start - 0.05:
            i += 1
        if i < len(words):
            firsts.add(i)
    return firsts


def find_fillers(words: list[Word], segments: list[Segment] | None = None) -> list[Filler]:
    """Fillers per TRD §7.1.

    - um / uh / er / ah / hmm (and stretched spellings) always count.
    - "like" counts only when it's followed by a pause > 0.3 s or starts a
      segment, so "I like Python" is NOT a filler but "like... the API" is.
    """
    firsts = _segment_first_word_indexes(words, segments or [])
    found: list[Filler] = []
    for i, w in enumerate(words):
        token = normalise(w.text)
        if not token:
            continue
        if _FILLER_RE.match(token):
            found.append(Filler(i, token, w.start))
        elif token == "like":
            pause_after = (words[i + 1].start - w.end) if i + 1 < len(words) else 0.0
            if pause_after > LIKE_PAUSE_S or i in firsts:
                found.append(Filler(i, token, w.start))
    return found
