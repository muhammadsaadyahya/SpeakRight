"""Interview state and LLM reply shapes (TRD §4.5).

The backend is stateless: the app sends this state with every turn and gets
the updated state back. Limits keep a tampered or runaway state from
growing without bound.
"""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field

Role = Literal["frontend", "backend", "aiml", "ai_engineer", "hr", "product", "system_design", "lld", "analytical"]
Level = Literal["intern", "junior", "mid", "senior"]
QuestionType = Literal["technical", "behavioural"]
Assessment = Literal["strong", "ok", "vague", "wrong", "stuck", "off_topic", "unclear", "question"]
LiveSpeed = Literal["thorough", "fast", "deep", "deep_gemini"]
Action = Literal["follow_up", "next_question"]
MessageKind = Literal["main", "follow_up", "reprompt", "close", "answer"]

ROLE_LABEL: dict[str, str] = {
    "frontend": "Frontend Developer",
    "backend": "Backend Developer",
    "aiml": "AI/ML Engineer",
    # owner 2026-12-01: separate from AI/ML (LLM applications, not model training)
    "ai_engineer": "AI Engineer (building LLM applications: prompting, RAG, agents, evals)",
    "hr": "general (HR / behavioural)",
    "product": "Product Manager",
    # week 4 (owner request): design interviews, spoken; the interviewer probes step by step
    "system_design": "Software Engineer (system design round)",
    "lld": "Software Engineer (low-level design round)",
    "analytical": "candidate (programming-interview puzzle round: logic puzzles and brain teasers; ask the puzzle, let them think out loud, probe the reasoning, never give the answer)",
}
START_DIFFICULTY: dict[str, int] = {"intern": 1, "junior": 2, "mid": 3, "senior": 4}


class Topic(BaseModel):
    id: str
    title: str = Field(max_length=120)
    hint: str = Field(max_length=400)
    type: QuestionType
    levels: list[Level]  # which levels this topic suits (e.g. system design: mid, senior)
    source: Literal["bank", "cv", "jd"] = "bank"  # cv/jd = extracted from the candidate's texts
    category: Literal["role", "fundamentals", "analytical"] = "role"
    # Puzzles (Analytical bank): the verified correct solution. Shown to the interviewer and
    # the report judge ONLY to judge answers; never read out (owner report 2026-11-30: a
    # correct weighing answer was marked wrong).
    solution: str = Field("", max_length=1500)
    # Puzzles: the full question with every number and rule; asked completely
    # (owner report: "fastest way to get all four people across" without the times).
    statement: str = Field("", max_length=600)


class HistoryItem(BaseModel):
    speaker: Literal["ai", "user"]
    text: str = Field(max_length=6000)
    kind: MessageKind = "answer"
    # On a candidate answer: a key term the interviewer thinks speech-to-text misheard
    # ("Redis cache" for "Red sketch"). The week-3 report flags it as possibly unclear
    # pronunciation, never as wrong.
    unclear_term: str | None = Field(None, max_length=80)
    # On a candidate answer: the topic it answered (lets the report find a puzzle's solution).
    topic: str | None = Field(None, max_length=80)


class InterviewState(BaseModel):
    role: Role
    level: Level
    length_min: Literal[5, 15, 30]
    elapsed_s: float = Field(0, ge=0, le=4 * 3600)  # measured by the app
    difficulty: int = Field(2, ge=1, le=5)
    persona: str = Field("", max_length=20)  # interviewer personality id (week 4), "" = neutral
    topics_used: list[str] = Field(default_factory=list, max_length=100)
    current_topic: str | None = None
    current_question_type: QuestionType = "technical"
    followups_on_current: int = Field(0, ge=0, le=10)
    reprompts_on_current: int = Field(0, ge=0, le=10)
    redirects_on_current: int = Field(0, ge=0, le=10)  # "that wasn't the question" follow-ups
    clarified_on_current: int = Field(0, ge=0, le=10)  # "did you mean Redis cache?" (max 1)
    history: list[HistoryItem] = Field(default_factory=list, max_length=300)
    # This interview's topic order: shuffled at start, filtered by level, topics from the
    # candidate's recent sessions moved to the back (week-2 fix for "same questions").
    topic_order: list[str] = Field(default_factory=list, max_length=60)
    # Main questions from recent sessions (same role): the AI must not repeat them.
    avoid_questions: list[str] = Field(default_factory=list, max_length=20)
    # Question mode (general / resume / jd / mix) and the topics this interview uses that
    # aren't in the role bank (extracted from CV/JD, fundamentals, closing question).
    mode: Literal["general", "resume", "jd", "mix"] = "general"
    extra_topics: list[Topic] = Field(default_factory=list, max_length=40)
    # One short line per finished topic, e.g. "Caching: vague", for the prompt summary.
    topic_log: list[str] = Field(default_factory=list, max_length=100)
    ended: bool = False
    prompt_version: str = "interviewer_v5"


# ---- LLM reply shapes (flat on purpose: strict JSON Schema, TRD §3) ----


class OpeningReply(BaseModel):
    message: str  # short greeting + the first question
    question_type: QuestionType


class ClosingReply(BaseModel):
    """Time is up: an honest reaction to the last answer + a natural close (no new question)."""
    message: str


class TurnReply(BaseModel):
    # Filled in FIRST (strict schema keeps field order): forces the model to check whether
    # the answer addressed the question before it decides what to do (owner feedback #4).
    answered_the_question: bool
    assessment: Assessment
    unclear_term: str  # "" unless assessment is "unclear"
    action: Action
    message: str  # read aloud by TTS: <= 2 sentences, exactly one question
    question_type: QuestionType


