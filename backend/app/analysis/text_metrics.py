"""Metrics computed from Whisper words + timestamps (TRD §7.1).

Whisper gives two things: the punctuated TEXT, and a list of WORDS with times but
without punctuation. Several metrics need both (a pause after "morning." is natural,
one in the middle of a phrase is not), so `align_punctuation` walks the text and the
words in order and attaches each word's trailing punctuation. Week-1 finding: Whisper
segments are NOT sentences (a 6-sentence passage came back as one segment), so
sentence ends come from punctuation, never from segment boundaries.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

from app.providers.base import Segment, Transcript, Word

# um, umm, ummm, uh, uhh, uhm, er, erm, ah, hmm, hm ... (any number of repeated letters)
_FILLER_RE = re.compile(r"^(u+m+|u+h+m*|e+r+m*|a+h+|h+m+)$")
_STRIP = ".,!?;:\"'()[]…-–—"
_ENDERS = (".", "?", "!")
_SOFT = (",", ";", ":", "—", "–")

LIKE_PAUSE_S = 0.3  # "like" + pause > 0.3 s counts as a filler
MID_PAUSE_S = 0.6  # TRD §7.1: a gap > 0.6 s inside a phrase is a "mid-phrase" pause
LONG_PAUSE_S = 2.0
ARTICULATION_GAP_S = 0.25
# Whisper stretches a word over the silence next to it (seen on real answers: the first
# word "It" spanning 0-14.6 s of thinking time; "like," lasting 1.5 s). A word can't
# plausibly last longer than WORD_BASE_S + WORD_PER_SYLLABLE_S per syllable (a slow,
# careful syllable is ~0.25 s); a filler ("uhhh") up to FILLER_MAX_S. Anything beyond
# that is treated as a pause BEFORE the word, where Whisper usually puts it.
WORD_BASE_S = 0.25
WORD_PER_SYLLABLE_S = 0.25
FILLER_MAX_S = 0.8  # gaps >= this are pauses, excluded from "talking time"
HEDGES = ("i think", "maybe", "kind of", "sort of", "i guess", "probably", "i'm not sure",
          "i don't know", "i believe", "i feel like", "perhaps")


@dataclass(frozen=True)
class Filler:
    index: int  # position in the word list
    word: str  # normalised form, e.g. "um" or "like"
    start: float


def normalise(token: str) -> str:
    return token.strip().strip(_STRIP).lower()


# ---------------------------------------------------------------- punctuation alignment
def align_punctuation(t: Transcript) -> list[str]:
    """Trailing punctuation for each timestamped word ("" if none), aligned in order."""
    marks = [""] * len(t.words)
    wi = 0
    for tok in t.text.split():
        n = normalise(tok)
        if not n:
            continue
        j = wi
        while j < len(t.words) and normalise(t.words[j].text) != n and j < wi + 3:
            j += 1  # small look-ahead: Whisper text and words occasionally differ
        if j < len(t.words) and normalise(t.words[j].text) == n:
            stripped = tok.rstrip('"\')]')
            marks[j] = stripped[-1] if stripped and stripped[-1] in _ENDERS + _SOFT else ""
            wi = j + 1
    return marks


@dataclass
class Sentence:
    start_index: int
    end_index: int  # index of the last word
    kind: str  # "question" | "statement"

    def words(self, t: Transcript) -> list[Word]:
        return t.words[self.start_index:self.end_index + 1]


def sentences(t: Transcript, marks: list[str] | None = None) -> list[Sentence]:
    marks = marks if marks is not None else align_punctuation(t)
    out, start = [], 0
    for i, m in enumerate(marks):
        if m in _ENDERS:
            out.append(Sentence(start, i, "question" if m == "?" else "statement"))
            start = i + 1
    if start < len(t.words):  # trailing words without a full stop
        out.append(Sentence(start, len(t.words) - 1, "statement"))
    return out


# ---------------------------------------------------------------- fillers, hedges, repeats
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


def find_hedges(words: list[Word]) -> list[tuple[int, str]]:
    """(word index, phrase) for each hedge such as "I think" or "maybe"."""
    toks = [normalise(w.text) for w in words]
    found = []
    i = 0
    while i < len(toks):
        for h in HEDGES:
            parts = h.split()
            if toks[i:i + len(parts)] == parts:
                found.append((i, h))
                i += len(parts) - 1
                break
        i += 1
    return found


def count_repeats(words: list[Word]) -> int:
    """Back-to-back repeated word or 2-word phrase: "the the", "I was I was"."""
    toks = [normalise(w.text) for w in words if normalise(w.text)]
    n, i = 0, 0
    while i < len(toks):
        if i + 3 < len(toks) and toks[i:i + 2] == toks[i + 2:i + 4]:
            n += 1
            i += 4
        elif i + 1 < len(toks) and toks[i] == toks[i + 1] and not _FILLER_RE.match(toks[i]):
            n += 1
            i += 2
        else:
            i += 1
    return n


# ---------------------------------------------------------------- syllables (TRD O12)
def syllables(word: str) -> int:
    """Vowel-group rule, ~90% right on common words (no dictionary dependency)."""
    raw = word.strip().strip(_STRIP)
    w = raw.lower()
    if not w:
        return 0
    if (raw.isupper() and 2 <= len(raw) <= 5) or (len(w) <= 4 and not re.search(r"[aeiouy]", w)):
        return len(w)  # acronyms like "API" are spelled out: A-P-I
    groups = re.findall(r"[aeiouy]+", w)
    n = len(groups)
    if w.endswith("e") and not w.endswith(("le", "ee")) and n > 1:
        n -= 1  # silent final e: "make" = 1
    return max(1, n)


# ---------------------------------------------------------------- all metrics for one answer
@dataclass
class TextMetrics:
    duration_s: float
    speaking_min: float
    words: int
    fillers: list[Filler]
    hedges: list[tuple[int, str]]
    repeats: int
    wpm: float
    fpm: float
    hpm: float
    rpm: float
    mid_pauses: int
    long_pauses: int
    mpm: float
    wpm_first: float | None
    wpm_last: float | None
    accel: float | None
    speed_up: bool
    fastest_window: dict | None
    articulation_rate: float | None  # "speaking speed": syllables/s while actually talking
    pace_label: str | None
    talking_s: float = 0.0  # span minus pauses (>= 0.25 s) minus filler time
    syllables_n: int = 0  # syllables of content words (fillers excluded)

    def as_dict(self) -> dict:
        return {
            "duration_s": round(self.duration_s, 1), "words": self.words,
            "wpm": round(self.wpm), "fillers": len(self.fillers), "fpm": round(self.fpm, 1),
            "filler_words": [{"word": f.word, "start": round(f.start, 2), "index": f.index}
                             for f in self.fillers],
            "hedges": [{"phrase": h, "index": i} for i, h in self.hedges],
            "hpm": round(self.hpm, 1), "repeats": self.repeats, "rpm": round(self.rpm, 1),
            "mid_pauses": self.mid_pauses, "long_pauses": self.long_pauses,
            "mpm": round(self.mpm, 1),
            "wpm_first": None if self.wpm_first is None else round(self.wpm_first),
            "wpm_last": None if self.wpm_last is None else round(self.wpm_last),
            "accel": None if self.accel is None else round(self.accel, 2),
            "speed_up": self.speed_up, "fastest_window": self.fastest_window,
            "articulation_rate": None if self.articulation_rate is None
            else round(self.articulation_rate, 1),
            "pace_label": self.pace_label,
            "talking_s": round(self.talking_s, 1),
        }


def _wpm(words: list[Word], t0: float, t1: float, filler_idx: set[int], offset: int = 0) -> float:
    n = sum(1 for i, w in enumerate(words) if (i + offset) not in filler_idx
            and t0 <= w.start and w.end <= t1)
    minutes = (t1 - t0) / 60
    return n / minutes if minutes > 0 else 0.0


def unstretch(words: list[Word]) -> list[Word]:
    """Cap each word's length so silence Whisper folded into a word becomes a gap."""
    out = []
    for w in words:
        cap = FILLER_MAX_S if _FILLER_RE.match(normalise(w.text)) else             WORD_BASE_S + WORD_PER_SYLLABLE_S * syllables(w.text)
        if w.end - w.start > cap:
            w = Word(text=w.text, start=w.end - cap, end=w.end)
        out.append(w)
    return out


def compute(t: Transcript) -> TextMetrics:
    words = unstretch([w for w in t.words if normalise(w.text)])
    tt = Transcript(text=t.text, words=words, segments=t.segments, duration_s=t.duration_s)
    if len(words) < 2:
        return TextMetrics(0, 0, len(words), [], [], 0, 0, 0, 0, 0, 0, 0, 0, None, None, None,
                           False, None, None, None)
    marks = align_punctuation(tt)
    fillers = find_fillers(words, t.segments)
    filler_idx = {f.index for f in fillers}
    hedges = find_hedges(words)
    repeats = count_repeats(words)
    t0, t1 = words[0].start, words[-1].end
    duration = max(t1 - t0, 0.1)
    minutes = duration / 60
    content = len(words) - len(filler_idx)

    mid = long = 0
    pause_total = 0.0
    for i in range(len(words) - 1):
        gap = words[i + 1].start - words[i].end
        if gap >= ARTICULATION_GAP_S:
            pause_total += gap
        if gap > LONG_PAUSE_S:
            long += 1
        # natural pause: after punctuation (sentence end or comma), or around a filler
        natural = marks[i] != "" or i in filler_idx or (i + 1) in filler_idx
        if gap > MID_PAUSE_S and not natural:
            mid += 1

    # speed-up (answers >= 30 s): first third vs last third
    wpm_first = wpm_last = accel = None
    speed_up = False
    if duration >= 30:
        third = duration / 3
        wpm_first = _wpm(words, t0, t0 + third, filler_idx)
        wpm_last = _wpm(words, t1 - third, t1, filler_idx)
        if wpm_first > 0:
            accel = wpm_last / wpm_first - 1
            speed_up = accel > 0.20 and wpm_last > 160

    # fastest 10 s window (answers >= 20 s)
    fastest = None
    if duration >= 20:
        best = None
        s = t0
        while s + 10 <= t1 + 1e-6:
            inside = [i for i, w in enumerate(words) if s <= w.start and w.end <= s + 10]
            n = sum(1 for i in inside if i not in filler_idx)
            if best is None or n > best[0]:
                best = (n, s, inside)
            s += 1.0
        if best:
            text = " ".join(words[i].text for i in best[2][:14])
            fastest = {"start_s": round(best[1] - t0, 1), "wpm": best[0] * 6, "text": text,
                       "flag": best[0] * 6 > 180}

    # Speaking speed (articulation rate): syllables per second while actually talking.
    # "Talking" leaves out pauses AND the time spent saying fillers, so it measures how
    # fast the words themselves come out. Overall pace (wpm) includes all of that.
    filler_time = sum(max(words[i].end - words[i].start, 0) for i in filler_idx)
    talking = max(duration - pause_total - filler_time, 0.0)
    syl = sum(syllables(w.text) for i, w in enumerate(words) if i not in filler_idx)
    ar = None
    label = None
    if talking > 1:
        ar = syl / talking
        wpm_all = content / minutes
        mpm_all = mid / minutes
        if ar > 6.0 and mpm_all < 1:
            label = "rushing"
        elif 4.0 <= ar <= 5.5 and wpm_all < 120:
            label = "pausing a lot"

    return TextMetrics(
        duration_s=duration, speaking_min=minutes, words=len(words), fillers=fillers,
        hedges=hedges, repeats=repeats, wpm=content / minutes, fpm=len(fillers) / minutes,
        hpm=len(hedges) / minutes, rpm=repeats / minutes, mid_pauses=mid, long_pauses=long,
        mpm=mid / minutes, wpm_first=wpm_first, wpm_last=wpm_last, accel=accel,
        speed_up=speed_up, fastest_window=fastest, articulation_rate=ar, pace_label=label,
        talking_s=talking, syllables_n=syl,
    )


def pool(ms: list[TextMetrics]) -> TextMetrics:
    """Whole-session metrics: total count / total speaking time, never an average of
    per-answer rates (one "uh" in a 20 s answer is 3/min; pooled it's what it really is)."""
    ms = [m for m in ms if m.speaking_min > 0]
    if not ms:
        return compute(Transcript(text="", words=[], segments=[], duration_s=0))
    minutes = sum(m.speaking_min for m in ms)
    talking = sum(m.talking_s for m in ms)
    syl = sum(m.syllables_n for m in ms)
    content = sum(m.wpm * m.speaking_min for m in ms)  # content words
    mid = sum(m.mid_pauses for m in ms)
    rep_ = sum(m.repeats for m in ms)
    fillers = [f for m in ms for f in m.fillers]
    hedges = [h for m in ms for h in m.hedges]
    ar = syl / talking if talking > 1 else None
    wpm = content / minutes
    label = None
    if ar is not None:
        if ar > 6.0 and mid / minutes < 1:
            label = "rushing"
        elif 4.0 <= ar <= 5.5 and wpm < 120:
            label = "pausing a lot"
    return TextMetrics(
        duration_s=minutes * 60, speaking_min=minutes, words=sum(m.words for m in ms),
        fillers=fillers, hedges=hedges, repeats=rep_, wpm=wpm, fpm=len(fillers) / minutes,
        hpm=len(hedges) / minutes, rpm=rep_ / minutes, mid_pauses=mid,
        long_pauses=sum(m.long_pauses for m in ms), mpm=mid / minutes,
        wpm_first=None, wpm_last=None, accel=None, speed_up=False, fastest_window=None,
        articulation_rate=ar, pace_label=label, talking_s=talking, syllables_n=syl,
    )
