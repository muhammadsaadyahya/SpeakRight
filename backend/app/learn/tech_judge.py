"""Checks one spoken answer in Technical prep against the question's checklist.

The LLM only says which checklist points were covered (yes / partly / no) and writes the
feedback text; the score and the weak/good/strong rating are computed here in Python,
like every other score in SpeakRight (TRD: scores are computed, not generated).
"""

from __future__ import annotations

from pathlib import Path
from typing import Literal

from pydantic import BaseModel

from app.learn.tech_bank import TechQuestion, TechTopic
from app.providers.fallback import FallbackLlm

PROMPT_VERSION = "tech_check_v1"
PROMPT = Path(__file__).parent.parent / "prompts" / f"{PROMPT_VERSION}.md"
MAX_TOKENS = 1400
# Rating thresholds on the 0-1 coverage score ("partly" counts half).
STRONG_AT = 0.8
GOOD_AT = 0.5


# No length limits here: strict_schema strips them before the model sees the schema, so a
# limit would only turn a slightly long reply into a failure. We trim in check_answer.
class PointCheck(BaseModel):
    covered: Literal["yes", "partly", "no"]
    note: str


class TechCheck(BaseModel):
    points: list[PointCheck]
    mistakes: list[str]
    feedback: str
    model_answer: str


def coverage(points: list[PointCheck]) -> float:
    if not points:
        return 0.0
    got = sum(1.0 if p.covered == "yes" else 0.5 if p.covered == "partly" else 0.0 for p in points)
    return round(got / len(points), 2)


def rating(score: float, mistakes: int) -> str:
    """weak / good / strong. A wrong statement caps the rating at good."""
    r = "strong" if score >= STRONG_AT else "good" if score >= GOOD_AT else "weak"
    return "good" if r == "strong" and mistakes else r


def _user_prompt(topic: TechTopic, q: TechQuestion, transcript: str) -> str:
    checklist = "\n".join(f"{i}. {c}" for i, c in enumerate(q.covers, 1))
    return (f"Topic: {topic.title}\nQuestion ({q.depth}, {q.type.replace('_', ' ')}): {q.q}\n\n"
            f"Checklist ({len(q.covers)} points):\n{checklist}\n\n"
            f"Learner's answer (transcript):\n{transcript.strip() or '(no answer)'}")


async def check_answer(llm: FallbackLlm, topic: TechTopic, q: TechQuestion, transcript: str) -> dict:
    res = await llm.generate_json(PROMPT.read_text(encoding="utf-8"),
                                  _user_prompt(topic, q, transcript), TechCheck, MAX_TOKENS, 0.2)
    check: TechCheck = res.value  # type: ignore[assignment]
    # The model must return one verdict per checklist point; pad/trim defensively.
    pts = list(check.points[:len(q.covers)])
    while len(pts) < len(q.covers):
        pts.append(PointCheck(covered="no", note=""))
    score = coverage(pts)
    return {
        "points": [{"point": c, "covered": p.covered, "note": p.note[:300]} for c, p in zip(q.covers, pts)],
        "covered": sum(p.covered == "yes" for p in pts),
        "partly": sum(p.covered == "partly" for p in pts),
        "total": len(pts),
        "score": score,
        "rating": rating(score, len(check.mistakes)),
        "mistakes": [m[:300] for m in check.mistakes[:6]],
        "feedback": check.feedback[:800],
        "model_answer": check.model_answer[:1500],
        "judged_by": res.provider + (" (backup)" if res.used_fallback else ""),
        "prompt_version": PROMPT_VERSION,
    }
