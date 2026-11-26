"""Scoring formulas (TRD §7.3-7.7). Every score is 0-100 and every number here is a
starting point to tune in Phase 2 on real recordings.

Principles: (1) a formula you can say out loud; (2) every penalty has evidence;
(3) monotonic: more fillers never RAISE a score.
"""

from __future__ import annotations

from dataclasses import dataclass


def clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


# ---------------------------------------------------------------- delivery sub-scores (§7.3)
def pace_score(wpm: float) -> float:
    """100 inside 130-160 wpm; 0 at <= 90 or >= 210."""
    if 130 <= wpm <= 160:
        return 100.0
    if wpm < 130:
        return 100 * clamp01((wpm - 90) / 40)
    return 100 * clamp01((210 - wpm) / 50)


def filler_score(fpm: float) -> float:
    return 100 * (1 - clamp01((fpm - 1) / 7))  # <= 1/min perfect, >= 8/min zero


def pause_score(mpm: float) -> float:
    return 100 * (1 - clamp01((mpm - 1) / 5))  # <= 1 mid-phrase pause/min perfect


def pitch_score(sd_st: float | None) -> float | None:
    if sd_st is None:
        return None
    return 100 * clamp01((sd_st - 1.0) / 2.0)  # <= 1 semitone = monotone (0), >= 3 = 100


def length_score(duration_s: float) -> float:
    """100 for 60-90 s; down to 0 at 30 s (too short) and at 180 s (rambling)."""
    if 60 <= duration_s <= 90:
        return 100.0
    if duration_s < 60:
        return 100 * clamp01((duration_s - 30) / 30)
    return 100 * clamp01((180 - duration_s) / 90)


def delivery(pace: float, pitch: float | None, pauses: float, fillers: float) -> float:
    """0.30 pace + 0.30 pitch + 0.20 pauses + 0.20 fillers (pitch weight shared if unknown)."""
    parts = [(pace, 0.30), (pitch, 0.30), (pauses, 0.20), (fillers, 0.20)]
    known = [(v, w) for v, w in parts if v is not None]
    total_w = sum(w for _, w in known)
    return sum(v * w for v, w in known) / total_w


# ---------------------------------------------------------------- confidence (§7.4)
# Rising endings ("uptalk", 0.20 in the TRD) are EXPERIMENTAL in v1 (week-3 decision:
# 7/12 right on real recordings) and NOT scored; the other weights are scaled up so
# they still sum to 1.
CONFIDENCE_WEIGHTS = {
    "fillers": 0.20, "hedges": 0.15, "pauses": 0.15, "trailing": 0.10, "pace": 0.10,
    "restarts": 0.10,
}


@dataclass
class Signal:
    name: str
    badness: float  # 0 = no problem, 1 = worst
    weight: float
    evidence: str

    @property
    def cost(self) -> float:
        return self.weight * self.badness


def confidence(fpm: float, hpm: float, mpm: float, rpm: float, pace: float,
               accel: float | None, wpm_last: float | None, trailing_ratio: float | None,
               statements: int, evidence: dict[str, str] | None = None
               ) -> tuple[float, list[Signal]]:
    ev = evidence or {}
    speed_up = clamp01((accel - 0.10) / 0.40) if (accel is not None and (wpm_last or 0) > 160) else 0
    bad = {
        "fillers": clamp01((fpm - 1) / 7),
        "hedges": clamp01((hpm - 0.5) / 3.5),
        "pauses": clamp01((mpm - 1) / 5),
        "pace": max(1 - pace / 100, speed_up),  # too fast/slow OR speeding up, whichever is worse
        "restarts": clamp01((rpm - 0.5) / 3.5),
    }
    weights = dict(CONFIDENCE_WEIGHTS)
    if statements >= 3 and trailing_ratio is not None:
        bad["trailing"] = clamp01((trailing_ratio - 0.2) / 0.5)
    else:
        weights.pop("trailing")  # too few statements to judge
    total = sum(weights.values())
    signals = [Signal(n, bad[n], weights[n] / total, ev.get(n, "")) for n in weights]
    score = round(100 * (1 - sum(s.cost for s in signals)))
    return float(score), sorted(signals, key=lambda s: s.cost, reverse=True)


# ---------------------------------------------------------------- structure + answer (§7.5)
PART_VALUE = {"present": 1.0, "partial": 0.5, "missing": 0.0}


def structure_score(question_type: str, parts: dict[str, str]) -> float:
    """Behavioural = STAR (Action and Result weigh most); technical = answer first, why, example."""
    v = {k: PART_VALUE.get(s, 0.0) for k, s in parts.items()}
    if question_type == "behavioural":
        return 100 * (0.20 * v.get("situation", 0) + 0.15 * v.get("task", 0)
                      + 0.35 * v.get("action", 0) + 0.30 * v.get("result", 0))
    return 100 * (0.40 * v.get("answer_first", 0) + 0.30 * v.get("explains_why", 0)
                  + 0.30 * v.get("example", 0))


def rubric_to_100(x: int) -> float:
    return (max(1, min(5, x)) - 1) / 4 * 100


def answer_score(question_type: str, correctness: int, relevance: int, specifics: int,
                 reasoning: int, structure: float, length: float) -> float:
    c, r = rubric_to_100(correctness), rubric_to_100(relevance)
    s, rs = rubric_to_100(specifics), rubric_to_100(reasoning)
    if question_type == "behavioural":  # no "correct" story: relevance takes correctness' weight
        return 0.45 * r + 0.15 * s + 0.15 * rs + 0.15 * structure + 0.10 * length
    return 0.25 * c + 0.20 * r + 0.15 * s + 0.15 * rs + 0.15 * structure + 0.10 * length


def overall(answer: float, delivery_: float, confidence_: float) -> float:
    """Content matters most; delivery and confidence together still decide half."""
    return 0.50 * answer + 0.25 * delivery_ + 0.25 * confidence_


def weighted_mean(values: list[tuple[float, float]]) -> float:
    """Duration-weighted mean: a 90 s answer counts more than a 10 s "I don't know"."""
    total = sum(w for _, w in values)
    return sum(v * w for v, w in values) / total if total else 0.0
