"""The post-interview report (TRD §7, PRD F4).

1. Deterministic metrics per answer (text_metrics + the acoustic features the app
   collected in the background) → delivery and confidence sub-scores.
2. ONE AI judgement pass for content (rubric, STAR / technical structure, key
   mistake, better version), in chunks of <= 6 answers, two chunks in parallel.
   Gemini 3.5 Flash-Lite writes it; Groq gpt-oss-120b is the backup (week-3 decision).
3. Checks in code: evidence quotes must really be in the transcript (else the part is
   downgraded), numbers the candidate never said are removed from the better version.
4. Scores, session aggregation (duration-weighted), and "Fix this first" from templates
   filled with the candidate's own numbers, so tips are always specific.
"""

from __future__ import annotations

import asyncio
import re
from pathlib import Path
from typing import Literal

from pydantic import BaseModel, Field

from app.analysis import text_metrics as tm
from app.analysis.numbers import number_words, spell_numbers
from app.engine.models import ROLE_LABEL
from app.providers.base import Transcript
from app.providers.fallback import FallbackLlm
from app.scoring import formulas as f
from app.report.speech_feedback import RATE_MIN_S, count_summary, pace_tip, speech_feedback

PROMPT_VERSION = "report_v3"  # v2 + clarifying questions are not mistakes
PROMPT = Path(__file__).resolve().parents[1] / "prompts" / f"{PROMPT_VERSION}.md"
CHUNK = 6
PARALLEL_CHUNKS = 2
TOKENS_PER_ANSWER = 450
# Week-3 finding on real data: rates from a 3-second answer are noise ("279 wpm",
# "4.7 fillers a minute" from one "uh"). Below these, rate-based scores are skipped.
# Per answer: rates (pace, fillers/min, pauses/min) and the answer's own delivery and
# confidence scores only for answers this long; shorter ones show counts instead.
MIN_ANSWER_S = RATE_MIN_S
MIN_SESSION_S = 30.0  # whole session (pooled): session delivery/confidence + rate tips


def _times(n: int) -> str:
    return "1 time" if n == 1 else f"{n} times"


# ---------------------------------------------------------------- input / LLM shapes
class AnswerIn(BaseModel):
    id: str | None = Field(None, max_length=64)  # the app's turn id, echoed back (for retries)
    topic_id: str | None = Field(None, max_length=80)  # puzzles: lets the judge see the solution
    question: str
    question_type: Literal["technical", "behavioural"] = "technical"
    transcript: Transcript
    acoustic: dict | None = None
    unclear_term: str | None = None


class Part(BaseModel):
    status: Literal["present", "partial", "missing"]
    quote: str


class AnswerJudgement(BaseModel):
    index: int
    relevance: int
    relevance_reason: str
    specifics: int
    specifics_reason: str
    reasoning: int
    reasoning_reason: str
    correctness: int
    correctness_reason: str
    situation: Part
    task: Part
    action: Part
    result: Part
    answer_first: Part
    explains_why: Part
    example: Part
    key_mistake: str
    better_version: str


class Judgements(BaseModel):
    answers: list[AnswerJudgement]


STAR = ("situation", "task", "action", "result")
TECH = ("answer_first", "explains_why", "example")


# ---------------------------------------------------------------- code checks
def _norm(s: str) -> str:
    return " ".join(re.sub(r"[^\w\s']", " ", s.lower()).split())


def verify_quote(part: Part, transcript_text: str) -> str:
    """A part counts only if its quote is really in the answer; otherwise it's downgraded
    one step (present → partial). Stops the AI from 'finding' a Result that isn't there."""
    if part.status == "missing":
        return "missing"
    q = _norm(part.quote)
    if q and q in _norm(transcript_text):
        return part.status
    return "partial" if part.status == "present" else "missing"


_NUMBER = re.compile(r"\d[\d,.]*\s?%?")
_PLACEHOLDER = re.compile(r"\[add:[^\]]*\]")


def strip_invented_numbers(better: str, transcript_text: str) -> str:
    """Numbers in the better version that the candidate never said become a placeholder,
    because a rewrite must not invent results ("cut latency by 80%")."""
    said = {n.strip().rstrip(".,") for n in _NUMBER.findall(transcript_text)}
    # "five hundred" in the answer counts as saying 500 (owner report)
    spoken = " " + " ".join(spell_numbers([tm.normalise(w) for w in transcript_text.split()])) + " "
    out, last = [], 0
    for m in _PLACEHOLDER.finditer(better):
        out.append(_fix_numbers(better[last:m.start()], said, spoken))
        out.append(m.group(0))
        last = m.end()
    out.append(_fix_numbers(better[last:], said, spoken))
    return "".join(out)


def _fix_numbers(text: str, said: set[str], spoken: str) -> str:
    def repl(m: re.Match) -> str:
        n = m.group(0).strip().rstrip(".,")
        words = number_words(n.rstrip("%"))
        if n in said or (words and f" {' '.join(words)} " in spoken):
            return m.group(0)
        return "[add: your number] "
    return _NUMBER.sub(repl, text)


# ---------------------------------------------------------------- AI judgement
def puzzle_solution(topic_id: str | None) -> str:
    """The verified solution for an Analytical puzzle topic, or ""."""
    if not topic_id or not topic_id.startswith("pz_"):
        return ""
    from app.engine.interview_engine import load_topics

    return next((t.solution for t in load_topics("analytical") if t.id == topic_id), "")


def _answers_prompt(answers: list[AnswerIn], offset: int) -> str:
    blocks = []
    for i, a in enumerate(answers):
        extra = f"\nPossibly misheard (don't penalise): {a.unclear_term}" if a.unclear_term else ""
        ref = puzzle_solution(a.topic_id)
        if ref:
            extra += (f"\nReference solution (verified correct; judge against it and accept any "
                      f"other valid route to a correct result): {ref}")
        blocks.append(f"[index {offset + i}] ({a.question_type}) Q: {a.question}\n"
                      f"A: {a.transcript.text.strip() or '(no answer)'}{extra}")
    return "\n\n".join(blocks)


async def judge(llm: FallbackLlm, role: str, level: str, answers: list[AnswerIn]
                ) -> tuple[dict[int, AnswerJudgement], list[str]]:
    system = PROMPT.read_text(encoding="utf-8").format(level=level, role_label=ROLE_LABEL[role])
    sem = asyncio.Semaphore(PARALLEL_CHUNKS)
    providers: list[str] = []

    async def one(offset: int) -> list[AnswerJudgement]:
        part = answers[offset:offset + CHUNK]
        async with sem:
            res = await llm.generate_json(system, _answers_prompt(part, offset), Judgements,
                                          TOKENS_PER_ANSWER * len(part) + 200, 0.2)
        providers.append(res.provider + (" (backup)" if res.used_fallback else ""))
        return res.value.answers  # type: ignore[attr-defined]

    chunks = await asyncio.gather(*(one(o) for o in range(0, len(answers), CHUNK)))
    return {j.index: j for chunk in chunks for j in chunk}, providers


# ---------------------------------------------------------------- build
def _evidence_text(m: tm.TextMetrics) -> dict[str, str]:
    top = {}
    for fl in m.fillers:
        top[fl.word] = top.get(fl.word, 0) + 1
    common = max(top, key=top.get) if top else ""
    return {
        "fillers": f"'{common}' x{top.get(common, 0)}" if common else "",
        "hedges": m.hedges[0][1] if m.hedges else "",
    }


async def build_report(llm: FallbackLlm, role: str, level: str, answers: list[AnswerIn]) -> dict:
    # Skip turns with no real words (Whisper sometimes returns just "." for silence).
    answers = [a for a in answers if any(ch.isalnum() for ch in a.transcript.text)]
    if not answers:
        return {"prompt_version": PROMPT_VERSION, "scores": None, "fix_first": None, "answers": []}
    judged, providers = await judge(llm, role, level, answers)
    return assemble(answers, judged, providers)


def assemble(answers: list[AnswerIn], judged: dict, providers: list[str]) -> dict:
    """Metrics + scores + "Fix this first" from the AI judgements (no LLM call here)."""
    rows = []
    for i, a in enumerate(answers):
        m = tm.compute(a.transcript)
        ac = a.acoustic or {}
        pitch = (ac.get("pitch") or {}).get("sd_st")
        enough = m.duration_s >= MIN_ANSWER_S  # else: "not enough speech to judge delivery"
        subs = {
            "pace": f.pace_score(m.wpm) if enough else None,
            "fillers": f.filler_score(m.fpm) if enough else None,
            "pauses": f.pause_score(m.mpm) if enough else None,
            "pitch": f.pitch_score(pitch) if enough else None,
            "length": f.length_score(m.duration_s),
        }
        conf, signals, deliv = None, [], None
        if enough:
            conf, signals = f.confidence(m.fpm, m.hpm, m.mpm, m.rpm, subs["pace"], m.accel,
                                         m.wpm_last, ac.get("trailing_ratio"),
                                         ac.get("statements", 0), _evidence_text(m))
            deliv = f.delivery(subs["pace"], subs["pitch"], subs["pauses"], subs["fillers"])
        j = judged.get(i)
        content = None
        if j is not None:
            names = STAR if a.question_type == "behavioural" else TECH
            parts = {n: {"status": verify_quote(getattr(j, n), a.transcript.text),
                         "quote": getattr(j, n).quote} for n in names}
            structure = f.structure_score(a.question_type, {k: v["status"] for k, v in parts.items()})
            ans = f.answer_score(a.question_type, j.correctness, j.relevance, j.specifics, j.reasoning,
                                 structure, subs["length"])
            content = {
                "rubric": {
                    "relevance": j.relevance, "specifics": j.specifics, "reasoning": j.reasoning,
                    "correctness": None if a.question_type == "behavioural" else j.correctness,
                    "reasons": {"relevance": j.relevance_reason, "specifics": j.specifics_reason,
                                "reasoning": j.reasoning_reason,
                                "correctness": j.correctness_reason},
                },
                "structure": {"type": "star" if a.question_type == "behavioural" else "technical",
                              "parts": parts, "score": round(structure)},
                "key_mistake": j.key_mistake.strip(),
                # Only behavioural stories get invented numbers removed (their experience);
                # technical and puzzle answers keep facts like "7.5 degrees" (owner report).
                "better_version": (strip_invented_numbers(j.better_version, a.transcript.text)
                                   if a.question_type == "behavioural" else j.better_version),
                "answer_score": round(ans),
            }
        rows.append({"answer": a, "metrics": m, "subs": subs, "confidence": conf,
                     "signals": signals, "delivery": deliv, "content": content})

    weights = [max(r["metrics"].duration_s, 5) for r in rows]
    answer_vals = [(r["content"]["answer_score"], w) for r, w in zip(rows, weights) if r["content"]]
    answer_s = f.weighted_mean(answer_vals) if answer_vals else None
    session = session_speech(rows)
    deliv_s, conf_s = session["delivery"], session["confidence"]
    if answer_s is None:
        overall = None
    elif deliv_s is None or conf_s is None:
        overall = answer_s  # all answers too short to judge delivery: content only
    else:
        overall = f.overall(answer_s, deliv_s, conf_s)

    return {
        "prompt_version": PROMPT_VERSION,
        "judged_by": providers,
        "scores": {"overall": _r(overall), "answer": _r(answer_s), "delivery": _r(deliv_s),
                   "confidence": _r(conf_s)},
        "fix_first": fix_first(rows, session),
        "speech": {
            "seconds": round(session["pooled"].duration_s),
            "judged": session["enough"],
            "feedback": speech_feedback(session["pooled"], session["acoustic"])
            if session["enough"] else [],
        },
        "answers": [_answer_out(i, r) for i, r in enumerate(rows)],
    }


def session_speech(rows: list[dict]) -> dict:
    """Whole-session delivery + confidence from POOLED metrics: total count / total
    speaking time over every answer, not an average of per-answer rates or scores.
    Pitch is averaged weighted by answer length; trailing off is pooled over statements.
    """
    pooled = tm.pool([r["metrics"] for r in rows])
    enough = pooled.duration_s >= MIN_SESSION_S
    sds = [(((r["answer"].acoustic or {}).get("pitch") or {}).get("sd_st"), r["metrics"].duration_s)
           for r in rows]
    sds = [(v, w) for v, w in sds if v is not None]
    sd = f.weighted_mean(sds) if sds else None
    trail = sum((r["answer"].acoustic or {}).get("trailing", 0) for r in rows)
    stmts = sum((r["answer"].acoustic or {}).get("statements", 0) for r in rows)
    acoustic = {"pitch": {"sd_st": round(sd, 2)} if sd is not None else None,
                "trailing": trail, "statements": stmts,
                "trailing_ratio": trail / stmts if stmts else None}
    out = {"pooled": pooled, "enough": enough, "acoustic": acoustic, "pitch_sd": sd,
           "delivery": None, "confidence": None, "signals": []}
    if not enough:
        return out
    pace = f.pace_score(pooled.wpm)
    # speed-up is per answer (needs >= 30 s); the worst one counts
    sped = [r["metrics"] for r in rows if r["metrics"].accel is not None]
    worst = max(sped, key=lambda m: m.accel, default=None)
    conf, signals = f.confidence(pooled.fpm, pooled.hpm, pooled.mpm, pooled.rpm, pace,
                                 worst.accel if worst else None, worst.wpm_last if worst else None,
                                 acoustic["trailing_ratio"], stmts, _evidence_text(pooled))
    out.update(confidence=conf, signals=signals,
               delivery=f.delivery(pace, f.pitch_score(sd), f.pause_score(pooled.mpm),
                                   f.filler_score(pooled.fpm)))
    return out


def _r(x: float | None) -> int | None:
    return None if x is None else round(x)


def _answer_out(i: int, r: dict) -> dict:
    a: AnswerIn = r["answer"]
    ac = a.acoustic or {}
    return {
        "index": i, "id": a.id, "question": a.question, "question_type": a.question_type,
        "transcript": a.transcript.text.strip(),
        "metrics": r["metrics"].as_dict(),
        "acoustic": ac,
        "subscores": {k: _r(v) for k, v in r["subs"].items()},
        "delivery": _r(r["delivery"]),
        "confidence": {"score": _r(r["confidence"]),
                       "top_problems": [s.name for s in r["signals"] if s.cost > 0.02][:2]},
        "enough_speech": r["metrics"].duration_s >= MIN_ANSWER_S,  # rates judged per answer
        "speech_summary": count_summary(r["metrics"]),
        "speech_feedback": speech_feedback(r["metrics"], ac,
                                           rates=r["metrics"].duration_s >= MIN_ANSWER_S),
        "unclear_term": a.unclear_term,
        **(r["content"] or {"rubric": None, "structure": None, "key_mistake": "",
                            "better_version": "", "answer_score": None}),
    }


# ---------------------------------------------------------------- "Fix this first" (§7.7)
def _cw(name: str) -> float:
    """A confidence signal's normalised weight (weights sum to 1)."""
    return f.CONFIDENCE_WEIGHTS[name] / sum(f.CONFIDENCE_WEIGHTS.values())


def fix_first(rows: list[dict], session: dict) -> dict | None:
    """Pick the problem that costs the most Overall points, and say it with the
    candidate's own numbers. Templates, not AI, so tips are always specific.

    Points lost on Overall (0.50 answer + 0.25 delivery + 0.25 confidence):
      confidence signal  = 25 * weight * badness
      delivery sub-score = 25 * delivery weight * (1 - sub/100)
      missing STAR Result = 50 * 0.15 (structure) * 0.30 (result) * share of answers
      content mistake     = 50 * 0.25 (correctness) * (1 - correctness/100) / answers
    """
    cands: list[tuple[float, str, str, int | None]] = []  # (points lost, signal, text, answer)
    judged = [r for r in rows if r["content"]]

    # Content first-class candidates: not answering the question, no specifics.
    if judged:
        rel = sum(r["content"]["rubric"]["relevance"] for r in judged) / len(judged)
        off = sum(1 for r in judged if r["content"]["rubric"]["relevance"] <= 2)
        cands.append((50 * 0.20 * (1 - f.rubric_to_100(round(rel)) / 100), "relevance",
                      f"{off} of {len(judged)} answers didn't really answer the question. Start "
                      f"with a one-sentence direct answer, then explain.", None))
        spec = sum(r["content"]["rubric"]["specifics"] for r in judged) / len(judged)
        cands.append((50 * 0.15 * (1 - f.rubric_to_100(round(spec)) / 100), "specifics",
                      "Most answers stayed general. Add one concrete detail each time: a number, "
                      "a tool you used, or a real example.", None))

    # Rate-based tips use the POOLED session numbers (every answer, total count / total
    # speaking time), and only when the whole session has enough speech.
    pooled = session["pooled"]
    if not session["enough"]:
        rows = []
    minutes = pooled.speaking_min or 1

    fillers = [fl for r in rows for fl in r["metrics"].fillers]
    if fillers:
        top = max({x.word for x in fillers}, key=lambda w: sum(1 for x in fillers if x.word == w))
        fpm = len(fillers) / minutes
        lost = 25 * _cw("fillers") * f.clamp01((fpm - 1) / 7) + \
            25 * 0.20 * (1 - f.filler_score(fpm) / 100)
        cands.append((lost, "fillers", f"You said '{top}' {_times(sum(1 for x in fillers if x.word == top))} "
                      f"({fpm:.1f} fillers a minute). When you need time to think, pause "
                      f"silently instead.", None))
    hedges = [h for r in rows for h in r["metrics"].hedges]
    if hedges:
        hpm = len(hedges) / minutes
        lost = 25 * _cw("hedges") * f.clamp01((hpm - 0.5) / 3.5)
        cands.append((lost, "hedges", f"You hedged {_times(len(hedges))} (like \"{hedges[0][1]}\"). "
                      f"State it plainly: \"I would…\", not \"I think maybe…\".", None))
    mids = sum(r["metrics"].mid_pauses for r in rows)
    if mids:
        mpm = mids / minutes
        lost = 25 * _cw("pauses") * f.clamp01((mpm - 1) / 5) + \
            25 * 0.20 * (1 - f.pause_score(mpm) / 100)
        cands.append((lost, "pauses", f"{mids} long pauses came in the middle of a sentence. Finish "
                      f"the sentence first, then pause.", None))
    for i, r in enumerate(rows):
        m = r["metrics"]
        if m.speed_up:
            cands.append((25 * _cw("pace") * 0.8, "speed_up",
                          f"In answer {i + 1} you sped up from {m.wpm_first:.0f} to {m.wpm_last:.0f} "
                          f"words a minute. When you notice you're rushing, finish the sentence and "
                          f"take a breath.", i))
    wpm = pooled.wpm
    pace = f.pace_score(wpm) if rows else 100
    if pace < 100:
        cands.append((25 * (_cw("pace") + 0.30) * (1 - pace / 100), "pace",
                      f"Your overall pace was {wpm:.0f} words a minute; aim for 130-160. "
                      + pace_tip(wpm, pooled.articulation_rate), None))
    sd = session["pitch_sd"] if rows else None
    pitch = f.pitch_score(sd)
    if pitch is not None and pitch < 60:
        cands.append((25 * 0.30 * (1 - pitch / 100), "pitch",
                      f"Your voice stayed quite flat (pitch varied by about {sd:.1f} "
                      f"semitones). Stress the key word in each sentence.", None))
    trail = sum((r["answer"].acoustic or {}).get("trailing", 0) for r in rows)
    stmts = sum((r["answer"].acoustic or {}).get("statements", 0) for r in rows)
    if stmts >= 3 and trail / stmts > 0.2:
        cands.append((25 * _cw("trailing") * f.clamp01((trail / stmts - 0.2) / 0.5),
                      "trailing", f"{trail} of {stmts} statements faded out at the end. Keep your "
                      f"volume up on the last word.", None))
    stories = [r for r in judged if r["content"]["structure"]["type"] == "star"]
    no_result = [r for r in stories if r["content"]["structure"]["parts"]["result"]["status"] == "missing"]
    if no_result:
        cands.append((50 * 0.15 * 0.30 * len(no_result) / max(len(judged), 1), "star_result",
                      f"{len(no_result)} of {len(stories)} stories had no Result. End with what "
                      f"changed: a number, time saved, or a user outcome.", None))
    for i, r in enumerate(judged):
        c = r["content"]
        if c and c["key_mistake"] and (c["rubric"]["correctness"] or 5) <= 2:
            cands.append((50 * 0.25 * (1 - f.rubric_to_100(c["rubric"]["correctness"]) / 100)
                          / len(judged), "mistake", f"Question {i + 1}: {c['key_mistake']}", i))
    if not cands:
        return None
    lost, signal, text, answer = max(cands, key=lambda c: c[0])
    if lost < 0.5:
        return None
    return {"signal": signal, "text": text, "answer_index": answer, "points": round(lost, 1)}
