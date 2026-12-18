"""Random practice questions for the Learn tab's randomizer (owner 2026-11-27): a random
question from the interview topic banks (Backend, Frontend, AI/ML, System design, LLD,
Analytical, Product…), phrased from varied templates. The track decides what is judged
(a random question in the Pace track still checks pace). No LLM call, no key.
"""

from __future__ import annotations

import random

from app.engine.interview_engine import load_topics
from app.engine.models import Level, Topic

TECH_ROLES = ["backend", "frontend", "aiml", "ai_engineer", "system_design", "lld", "analytical", "product"]

TECH_TEMPLATES = [
    "Explain {title} in your own words.",
    "What should someone know about {title}? Think about {hint}.",
    "Where does {title} matter in a real project? Give an example.",
    "What are common mistakes around {title}, and how do you avoid them?",
    "Explain {title} to a teammate who is new to the topic.",
    "What trade-offs come up with {title}?",
]
TASK_VERBS = {"design", "estimate", "diagnose", "measure", "prioritise", "prioritize", "root-cause",
              "interpret", "improve", "decide", "price", "find", "scale"}
TASK_FOLLOWUPS = [
    "Walk me through your approach out loud.",
    "Start with your assumptions, then explain step by step.",
    "Explain your first three steps.",
]
STORY_TEMPLATES = [
    "Tell me about a time related to {title}.",
    "Share an example from your experience: {title}.",
    "Walk me through a real situation about {title}. Think about {hint}.",
]


def _lower_first(s: str) -> str:
    return s[:1].lower() + s[1:] if s[:2] != s[:2].upper() else s  # keep "API", "SQL"


def random_question(level: Level, kind: str = "technical", role: str | None = None,
                    rng: random.Random | None = None) -> dict:
    """kind = technical | behavioural. `role` (the user's last role) is picked half the
    time; otherwise any technical role, so practice covers other sections too."""
    rng = rng or random.Random()
    if kind == "behavioural":
        pool: list[tuple[str, Topic]] = [("hr", t) for t in load_topics("hr")
                                         if t.type == "behavioural" and level in t.levels]
        templates = STORY_TEMPLATES
    else:
        roles = [role] if role in TECH_ROLES and rng.random() < 0.5 else TECH_ROLES
        pool = [(r, t) for r in roles for t in load_topics(r)
                if t.type == "technical" and level in t.levels]
        templates = TECH_TEMPLATES
    r, t = rng.choice(pool)
    title = t.title.removesuffix(" basics").removesuffix(" Basics")
    first = title.split()[0].lower()
    # Analytical topics are puzzles: ask the puzzle itself; never show the hint (it holds
    # the solution, for the interviewer only).
    if kind != "behavioural" and (r == "analytical" or first in TASK_VERBS):
        # task topics ("Design a URL shortener", "Estimate storage needs") are questions already
        q = f"{title}. {rng.choice(TASK_FOLLOWUPS)}"
    else:
        q = rng.choice(templates).format(title=_lower_first(title), hint=t.hint)
    return {"question": q, "topic": t.title, "role": r, "question_type": t.type}
