"""Speech feedback: value, target, status and a tip for each number (PRD F4).

Used per answer AND for the whole session (pooled metrics, text_metrics.pool).

Targets are the SAME thresholds the scores use (app/scoring/formulas.py), so the report
never says "on target" for something that cost points, or the other way round.

Status:
  "good"  = inside the target (sub-score 100)
  "close" = a little outside (60-99): worth knowing, not urgent
  "work"  = clearly outside (< 60): the tip matters
  "info"  = shown as a plain count, not judged (short answers: see RATE_MIN_S)
The tip is only given for "close" and "work".

Short answers (< RATE_MIN_S): per-minute rates are noise there (one "uh" in 20 s reads as
3 a minute), so they show counts ("1 in 22 s") and are not judged. The session-level
numbers pool every answer (total count / total speaking time) and those ARE judged.
"""

from __future__ import annotations

from app.analysis.text_metrics import TextMetrics
from app.scoring import formulas as f

RATE_MIN_S = 30.0  # answers shorter than this: counts, not rates

# Speaking speed (articulation rate, syllables/s while talking). Typical conversational
# English is ~4-5.5; above 6 sounds rushed. Shown, NOT part of any score.
SPEED_GOOD = (4.0, 5.5)
SPEED_CLOSE = (3.5, 6.0)


def _status(score: float | None) -> str:
    if score is None or score >= 99.5:
        return "good"
    return "close" if score >= 60 else "work"


def _item(key, label, value, target, status, tip):
    return {"key": key, "label": label, "value": value, "target": target,
            "status": status, "tip": None if status in ("good", "info") else tip}


def _n(count: int, one: str, many: str) -> str:
    return f"{count} {one if count == 1 else many}"


def _speed_status(ar: float) -> str:
    if SPEED_GOOD[0] <= ar <= SPEED_GOOD[1]:
        return "good"
    return "close" if SPEED_CLOSE[0] <= ar <= SPEED_CLOSE[1] else "work"


def pace_tip(wpm: float, ar: float | None) -> str:
    """Overall pace tip that separates "talks fast" from "pauses a lot"."""
    if wpm < 130 and ar is not None and ar > SPEED_GOOD[1]:
        return (f"You talk fast ({ar:.1f} syllables a second), but pauses and fillers bring "
                f"your overall pace down to {wpm:.0f} words a minute. Cut the fillers and the "
                f"pauses inside sentences; you don't need to speak faster.")
    if wpm < 130 and ar is not None and ar >= SPEED_GOOD[0]:
        return (f"Your speaking speed is normal ({ar:.1f} syllables a second); pauses and "
                f"fillers bring your overall pace down to {wpm:.0f} words a minute. Cut the "
                f"fillers and the pauses inside sentences.")
    if wpm < 130:
        return "A bit slow: decide your next point before you start the sentence."
    return "Too fast: finish the sentence, then take a breath before the next one."


def count_summary(m: TextMetrics) -> str:
    """'1 filler, 2 long pauses in 22 s' for short answers."""
    parts = [_n(len(m.fillers), "filler", "fillers"),
             _n(m.mid_pauses, "pause mid-sentence", "pauses mid-sentence")]
    if m.hedges:
        parts.append(_n(len(m.hedges), "hedge", "hedges"))
    return f"{', '.join(parts)} in {m.duration_s:.0f} s"


def speech_feedback(m: TextMetrics, acoustic: dict | None, rates: bool = True) -> list[dict]:
    """rates=False: short answer, show counts and don't judge rates."""
    ac = acoustic or {}
    out = []
    secs = f"{m.duration_s:.0f} s"
    ar = m.articulation_rate

    if rates:
        out.append(_item("pace", "Overall pace (includes pauses)", f"{m.wpm:.0f} words/min",
                         "130–160 words/min", _status(f.pace_score(m.wpm)), pace_tip(m.wpm, ar)))
    else:
        # Pace is converted to a per-minute rate even for short answers (65 words in 30 s =
        # 130 words/min), owner 2026-11-30. Unlike fillers it isn't a rare event, so a short
        # clip still measures it; only tiny clips (< 3 s or < 6 words) are left unjudged.
        n_words = round(m.wpm * m.speaking_min)
        judged = m.duration_s >= 3 and n_words >= 6
        out.append(_item("pace", "Overall pace (includes pauses)",
                         f"{n_words} words in {secs} ({m.wpm:.0f} words/min)", "130–160 words/min",
                         _status(f.pace_score(m.wpm)) if judged else "info",
                         pace_tip(m.wpm, ar)))
    if ar is not None:
        # Not a rate of rare events, so it's meaningful even in a short answer.
        out.append(_item(
            "speaking_speed", "Speaking speed (pauses excluded)", f"{ar:.1f} syllables/s",
            "4–5.5 (above 6 is fast)", _speed_status(ar),
            "Very fast: slow down so your key words land." if ar > SPEED_GOOD[1] else
            "Slow even between pauses: try saying each sentence in one breath."))

    if rates and m.speed_up and m.wpm_first is not None and m.wpm_last is not None:
        out.append(_item(
            "speed_up", "Speeding up", f"{m.wpm_first:.0f} → {m.wpm_last:.0f} words/min",
            "a steady pace", "work",
            "You got faster as you went, often a sign of nerves. When you notice it, slow "
            "down on purpose."))

    if rates:
        out.append(_item(
            "fillers", "Fillers (um, uh…)", f"{len(m.fillers)} ({m.fpm:.1f} a minute)",
            "1 a minute or fewer", _status(f.filler_score(m.fpm)),
            "When you need time to think, pause silently instead. A short silence sounds "
            "more confident than \"um\"."))
        out.append(_item(
            "pauses", "Pauses mid-sentence", f"{m.mid_pauses} ({m.mpm:.1f} a minute)",
            "1 a minute or fewer", _status(f.pause_score(m.mpm)),
            "Pause between sentences, not inside them; a pause mid-sentence sounds like "
            "you lost the thread."))
        hedge_score = 100 * (1 - f.clamp01((m.hpm - 0.5) / 3.5))  # same rule as confidence()
        out.append(_item(
            "hedges", "Hedging (I think, maybe…)", f"{len(m.hedges)} ({m.hpm:.1f} a minute)",
            "rarely (under 1 a minute)", _status(hedge_score),
            "Say it plainly: \"I would use X\", not \"I think maybe X\"."))
    else:
        out.append(_item("fillers", "Fillers (um, uh…)", f"{len(m.fillers)} in {secs}",
                         "1 a minute or fewer", "info", None))
        out.append(_item("pauses", "Pauses mid-sentence", f"{m.mid_pauses} in {secs}",
                         "1 a minute or fewer", "info", None))
        out.append(_item("hedges", "Hedging (I think, maybe…)", f"{len(m.hedges)} in {secs}",
                         "rarely (under 1 a minute)", "info", None))

    sd = (ac.get("pitch") or {}).get("sd_st")
    if sd is not None:
        out.append(_item(
            "pitch", "Pitch variation", f"{sd:.1f} semitones", "3 semitones or more",
            _status(f.pitch_score(sd)),
            "Your voice was quite flat. Stress the key word in each sentence "
            "(\"the INDEX made it faster\")."))

    statements = ac.get("statements") or 0
    ratio = ac.get("trailing_ratio")
    if statements >= 3 and ratio is not None:  # fewer = too few to judge (as in scoring)
        trail_score = 100 * (1 - f.clamp01((ratio - 0.2) / 0.5))
        out.append(_item(
            "trailing", "Trailing off", f"{ac.get('trailing', 0)} of {statements} statements",
            "1 in 5 or fewer", _status(trail_score),
            "Your voice faded at the end of statements. Keep the volume up on the last word."))
    return out
