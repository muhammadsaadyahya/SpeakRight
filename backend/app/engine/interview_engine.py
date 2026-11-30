"""The interview engine (TRD §4.5): RULES live in code, WORDING comes from the LLM.

Per turn:
1. Deterministic checks first (no LLM call, so instant): time up → close;
   empty or < 3 words → a gentle re-prompt once, then move on.
2. The engine computes the ALLOWED actions (after 2 follow-ups only
   next_question is allowed) and pre-picks the next topic.
3. ONE fast LLM call returns {assessment, action, message, question_type}
   under a strict JSON schema. One call, not "assess, then ask", because two
   sequential calls would double the LLM latency.
4. The engine enforces the rules on the reply (e.g. overrides a disallowed
   action, removes a leaked "for a junior developer") and updates the state:
   difficulty +1 for strong, -1 for stuck, follow-up/redirect counters, topics.

Prompt v2 (week 2, owner feedback after a blind A/B test): redirect once when
an answer is wrong or off-question; vary acknowledgements; never mention the
candidate's level or role; exactly one question per turn.
"""

from __future__ import annotations

import json
import logging
import random
import re
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

from app.engine.personas import PERSONAS, persona_block
from app.engine.models import (
    ROLE_LABEL,
    START_DIFFICULTY,
    HistoryItem,
    InterviewState,
    Level,
    ClosingReply,
    OpeningReply,
    Role,
    Topic,
    TurnReply,
)
from app.providers.fallback import FallbackLlm, LlmResult
from app.providers.groq_stt import FILLER_PROMPT

log = logging.getLogger("speakright.engine")

ENGINE_DIR = Path(__file__).parent
PROMPT_DIR = ENGINE_DIR.parent / "prompts"
PROMPT_VERSION = "interviewer_v7"  # v6 + clarifying questions answered (owner 2026-11-30)

MAX_FOLLOWUPS = 2
MAX_REDIRECTS = 1
MAX_CLARIFY = 1  # "Just to check, did you mean Redis cache?" at most once per question
MIN_ANSWER_WORDS = 3
MAX_ANSWER_WORDS_IN_PROMPT = 350  # ~2.5 min of speech; longer answers are trimmed from the start
SCENARIO_SHARE = 1 / 3  # owner feedback: scenarios sometimes; mostly direct theory questions
WRAP_UP_S = 45  # last 45 s: finish the current topic, don't start a new one
MAX_AVOID_QUESTIONS = 12  # earlier-session questions shown to the AI (keeps the prompt short)
RECENT_OPENINGS = 3  # don't reuse the last 3 reactions ("Got it", "I see", ...)
LIVE_MAX_TOKENS = 300  # was 160; raised after cut-off questions on 2026-11-26 (only used tokens are billed)
LIVE_TEMPERATURE = 0.7

# Week-2 fix ("intern and senior feel the same"): what each level should be asked.
LEVEL_GUIDE = {
    "intern": "fundamentals and definitions, simple concrete examples, how they learn; "
              "no system design.",
    "junior": "practical use of common tools, debugging, small design choices and why; "
              "light trade-offs.",
    "mid": "design decisions and trade-offs, performance, failure cases, owning a feature end "
           "to end.",
    "senior": "architecture at scale, trade-offs under constraints, reliability, decisions with "
              "incomplete information, leading and influencing others.",
}

# Mix mode opens like a real interview, word for word (no LLM call needed).
ABOUT_YOU_OPENING = ("Hi, I'm your interviewer today, thanks for joining. Let's start with you: "
                     "tell me a bit about yourself.")

def about_you_opening(persona: str = "") -> str:
    """Mix mode's fixed first line; a named interviewer introduces themselves."""
    if persona in PERSONAS:
        return ABOUT_YOU_OPENING.replace("I'm your interviewer", f"I'm {PERSONAS[persona][0]}, your interviewer")
    return ABOUT_YOU_OPENING


CLOSE_MESSAGE = ("That's all the questions I have for today. Thank you for your time; "
                 "your feedback report will be ready in a moment.")
REPROMPT_MESSAGE = ("Take your time. Even a partial answer is fine; tell me what you know, "
                    "or tap Repeat to hear the question again.")


_SPEECH_REPLACEMENTS = {
    "‐": "-", "‑": "-", "‒": "-", "–": "-", "—": ", ",
    "‘": "'", "’": "'", "“": "", "”": "", " ": " ", " ": " ",
    "*": "", "#": "", "`": "",
}

# Safety net for rule "never mention level/role" (seen in the A/B test:
# "...outweighs the speedup for a junior backend developer?").
_LEVEL_LEAK = re.compile(
    r",?\s*\b(?:for|as)\s+(?:a|an)\s+(?:intern|junior|mid(?:-level)?|senior)\b"
    r"(?:\s+[\w/-]+){0,3}?\s+(?:developer|engineer|candidate|manager|role|position)s?\b",
    re.IGNORECASE,
)


def for_speech(text: str) -> str:
    """Clean LLM text before TTS reads it: plain hyphens/quotes, no markdown symbols,
    no leaked level/role. Found in week 2: gpt-oss writes non-breaking hyphens ('B‑tree')."""
    for a, b in _SPEECH_REPLACEMENTS.items():
        text = text.replace(a, b)
    cleaned = _LEVEL_LEAK.sub("", text)
    if cleaned != text:
        log.info("removed a level/role mention from the interviewer message")
        cleaned = re.sub(r"\s+([,?.!])", r"\1", cleaned)  # no space before punctuation
        cleaned = re.sub(r"^\s*[,;]\s*", "", cleaned)  # no message starting with ","
        cleaned = re.sub(r"([.?!])\s*[,;]\s*", r"\1 ", cleaned)  # no sentence starting with ","
        cleaned = re.sub(r"(^|[.?!]\s+)([a-z])", lambda m: m.group(1) + m.group(2).upper(), cleaned)
    return " ".join(cleaned.split())


# Safety net for rule "exactly one question": "... which X, and how does Y?" → "... which X?"
_SECOND_QUESTION = re.compile(
    r",?\s+and\s+(?:how|what|why|which|when|where|who|would|could|can|do|does|is|are)\b[^?]*\?\s*$",
    re.IGNORECASE,
)


def one_question(message: str) -> str:
    """Keep only the first question if the model joined two with 'and' (seen in week 2)."""
    parts = re.split(r"(?<=\?)\s+", message.strip())
    if len(parts) > 1 and all(p.endswith("?") for p in parts[-2:]):
        message = " ".join(parts[:-1])  # two separate questions: drop the last one
    head = _SECOND_QUESTION.sub("?", message)
    question = head.rsplit(". ", 1)[-1]
    if head != message and len(question.split()) >= 5:  # don't leave a stub like "Why?"
        log.info("trimmed a two-part question")
        return head
    return message


def opening_words(message: str) -> str | None:
    """The acknowledgement at the start of a message ('Got it.', 'I see,'), if any."""
    m = re.match(r"^\s*([A-Za-z' ]{2,24}?)[.,!]", message)
    if not m or "?" in m.group(0):
        return None
    words = m.group(1).strip()
    return words if 1 <= len(words.split()) <= 4 else None


@lru_cache
def load_topics(role: str) -> list[Topic]:
    raw = json.loads((ENGINE_DIR / "topics" / f"{role}.json").read_text(encoding="utf-8"))
    return [Topic(**t) for t in raw]


@lru_cache
def system_prompt_template() -> str:
    return (PROMPT_DIR / f"{PROMPT_VERSION}.md").read_text(encoding="utf-8")


def _recent_openings(state: InterviewState) -> list[str]:
    out: list[str] = []
    for h in reversed(state.history):
        if h.speaker == "ai" and (o := opening_words(h.text)):
            out.append(o)
        if len(out) >= RECENT_OPENINGS:
            break
    return out


def system_prompt(state: InterviewState) -> str:
    """Prompt v3 (week 2, owner feedback "it doesn't say I'm wrong, feels robotic"): the
    interviewer opens with an honest reaction to the actual answer, then one question.
    (The app's generic spoken "Okay." was removed: the real reaction replaces it.)"""
    recent = ", ".join(f'"{o}"' for o in _recent_openings(state)) or "none yet"
    return system_prompt_template().format(
        level=state.level, role_label=ROLE_LABEL[state.role], difficulty=state.difficulty,
        recent=recent, level_guide=LEVEL_GUIDE[state.level],
        persona=persona_block(state.persona),
    )


def topics_for_level(role: str, level: str) -> list[Topic]:
    return [t for t in load_topics(role) if level in t.levels]


def build_topic_order(role: str, level: str, recent_topics: list[str],
                      rng: random.Random | None = None) -> list[str]:
    """Random order for THIS interview (week-2 fix for "same questions every time"):
    only topics that suit the level, shuffled, and topics from the candidate's recent
    sessions moved to the back so they come up last."""
    ids = [t.id for t in topics_for_level(role, level)]
    (rng or random.Random()).shuffle(ids)
    recent = set(recent_topics)
    return [i for i in ids if i not in recent] + [i for i in ids if i in recent]


def topic_lookup(state: InterviewState) -> dict[str, Topic]:
    """Role bank + this interview's extra topics (CV, JD, fundamentals, closing)."""
    out = {t.id: t for t in load_topics(state.role)}
    out.update({t.id: t for t in state.extra_topics})
    return out


def pick_next_topic(state: InterviewState) -> Topic | None:
    """Next unused topic in this interview's order; None when all are used."""
    by_id = topic_lookup(state)
    order = state.topic_order or [t.id for t in topics_for_level(state.role, state.level)]
    for tid in order:
        if tid not in state.topics_used and tid in by_id:
            return by_id[tid]
    return None


def _avoid_line(state: InterviewState) -> str:
    if not state.avoid_questions:
        return ""
    qs = " | ".join(state.avoid_questions[:MAX_AVOID_QUESTIONS])
    return (f"Questions already asked in the candidate's earlier sessions (never repeat or "
            f"closely rephrase them): {qs}\n")


def _topic_line(t: Topic | None) -> str:
    if t is None:
        return "any new sub-topic of this role that hasn't been covered yet"
    if t.source == "cv":
        return (f"{t.title}, from the candidate's CV ({t.hint}). Ask about THEIR own work: what "
                f"they did, why, and the numbers they claim; usually a {t.type} question")
    if t.source == "jd":
        return (f"{t.title}, a requirement in the job description ({t.hint}). Test whether they "
                f"can do it; usually a {t.type} question")
    if t.statement:
        return (f"{t.title}. Ask this puzzle COMPLETELY, with every number and rule, in your "
                f"own words: \"{t.statement}\"")
    return f"{t.title} ({t.hint}); usually a {t.type} question"


def _topic_words(t: Topic) -> set[str]:
    text = f"{t.title} {t.hint} {t.statement}".lower()
    return {w for w in re.findall(r"[a-z]{4,}", text)}


def still_on_current(message: str, current: Topic | None, nxt: Topic) -> bool:
    """True when a "next question" reply plainly talks about the CURRENT topic, not the next."""
    if current is None:
        return False
    words = set(re.findall(r"[a-z]{4,}", message.lower()))
    on_cur, on_next = len(words & _topic_words(current)), len(words & _topic_words(nxt))
    return on_cur >= 2 and on_cur > on_next


def _reference_line(s: InterviewState) -> str:
    """Puzzle topics: the verified solution, so a correct answer is never marked wrong."""
    t = topic_lookup(s).get(s.current_topic or "")
    if t is None or not t.solution:
        return ""
    return ("Reference solution for the current puzzle (verified correct; use it ONLY to judge "
            "the answer, never reveal or hint it): " + t.solution + "\n"
            "If the candidate's approach reaches a correct result, it IS correct, even if worded "
            "differently or by another valid route: say so plainly.\n")


def _topic_title(state: InterviewState, topic_id: str | None) -> str:
    t = topic_lookup(state).get(topic_id or "")
    return t.title if t else (topic_id or "opening")


def _summary(state: InterviewState) -> str:
    """Short summary of EARLIER turns, built in code (no extra LLM call, no latency).
    Why not the full transcript: long answers make the prompt slow and expensive;
    the interviewer only needs what was covered and how it went."""
    done = "; ".join(state.topic_log) or "nothing yet"
    return (f"Topics finished so far (how the candidate did): {done}. "
            f"Follow-ups asked on the current topic: {state.followups_on_current}. "
            f"Already redirected on the current question: "
            f"{'yes' if state.redirects_on_current >= MAX_REDIRECTS else 'no'}. "
            f"Already asked to clarify a misheard word on it: "
            f"{'yes' if state.clarified_on_current >= MAX_CLARIFY else 'no'}.")


def _last_question(state: InterviewState) -> str:
    for h in reversed(state.history):
        if h.speaker == "ai":
            return h.text
    return "(none)"


def _trim(answer: str) -> str:
    words = answer.split()
    if len(words) <= MAX_ANSWER_WORDS_IN_PROMPT:
        return answer
    return "… " + " ".join(words[-MAX_ANSWER_WORDS_IN_PROMPT:])


@dataclass
class EngineResult:
    message: str
    question_type: str
    assessment: str | None
    action: str  # main | follow_up | next_question | reprompt | close
    state: InterviewState
    ended: bool
    llm: LlmResult | None  # None when no LLM call was made


def new_state(role: Role, level: Level, length_min: int, recent_topics: list[str] | None = None,
              recent_questions: list[str] | None = None,
              rng: random.Random | None = None, mode: str = "general",
              cv_topics: list[Topic] | None = None,
              jd_topics: list[Topic] | None = None, persona: str = "") -> InterviewState:
    from app.engine.question_sources import build_plan  # avoids an import cycle

    order, extra = build_plan(mode, role, level, length_min, cv_topics or [], jd_topics or [],  # type: ignore[arg-type]
                              recent_topics or [], rng or random.Random())
    return InterviewState(
        role=role, level=level, length_min=length_min,  # type: ignore[arg-type]
        difficulty=START_DIFFICULTY[level], prompt_version=PROMPT_VERSION,
        topic_order=order, extra_topics=extra, mode=mode,  # type: ignore[arg-type]
        avoid_questions=[q[:300] for q in (recent_questions or [])][:20],
        persona=persona if persona in PERSONAS else "",
    )


async def start(role: Role, level: Level, length_min: int, llm: FallbackLlm,
                recent_topics: list[str] | None = None, recent_questions: list[str] | None = None,
                rng: random.Random | None = None, mode: str = "general",
                cv_topics: list[Topic] | None = None,
                jd_topics: list[Topic] | None = None, persona: str = "") -> EngineResult:
    state = new_state(role, level, length_min, recent_topics, recent_questions, rng, mode,
                      cv_topics, jd_topics, persona)
    topic = pick_next_topic(state)
    if topic is not None and topic.id == "about_you":
        state.topics_used.append(topic.id)
        state.current_topic = topic.id
        state.current_question_type = "behavioural"
        state.history.append(HistoryItem(speaker="ai", text=about_you_opening(state.persona), kind="main"))
        return EngineResult(about_you_opening(state.persona), "behavioural", None, "main", state, False, None)
    user = (
        "Open the interview. First a short, friendly greeting sentence such as "
        + (f"\"Hi, I'm {PERSONAS[state.persona][0]}, your interviewer today, thanks for joining.\" "
           if state.persona in PERSONAS else
           "\"Hi, I'm your interviewer today, thanks for joining.\" (don't invent a name), ")
        + f"then ask the first question in this style: {question_style()}.\n"
        f"{_avoid_line(state)}"
        f"First topic: {_topic_line(topic)}"
    )
    res = await _generate(llm, system_prompt(state), user, OpeningReply, needs_question=True)
    reply: OpeningReply = res.value  # type: ignore[assignment]
    reply.message = one_question(for_speech(reply.message))  # the opening is one question too
    if topic:
        state.topics_used.append(topic.id)
        state.current_topic = topic.id
    state.current_question_type = reply.question_type
    state.history.append(HistoryItem(speaker="ai", text=reply.message, kind="main"))
    return EngineResult(reply.message, reply.question_type, None, "main", state, False, res)


def is_complete(message: str) -> bool:
    """Ends like a finished sentence. Owner's interview 2026-11-26: several lines stopped
    mid-sentence ("...because every request") although the JSON was valid."""
    return message.strip().rstrip("\"')]").endswith((".", "?", "!"))


_ASK_STARTS = ("tell me", "describe", "explain", "walk me", "talk me", "give me", "share",
               "imagine", "say ", "suppose", "let's say", "think of", "name ", "list ")


def asks_something(message: str) -> bool:
    """Contains a question, or ends with a prompt like "Tell me about yourself." """
    if "?" in message:
        return True
    last = re.split(r"(?<=[.!])\s+", message.strip())[-1].lower()
    return last.startswith(_ASK_STARTS)


async def _generate(llm: FallbackLlm, system: str, user: str, schema, needs_question: bool = False):
    """One live call; ask once more if the message is cut off, or (when the interview goes
    on) has no question at all: owner report 2026-11-30, "Right, that's the classic
    two-pointer cycle detection." and then silence."""
    res = await llm.generate_json(system, user, schema, LIVE_MAX_TOKENS, LIVE_TEMPERATURE)
    msg = res.value.message  # type: ignore[attr-defined]
    if not is_complete(msg) or (needs_question and not asks_something(msg)):
        log.warning("interviewer message incomplete (%s, %d chars, asks=%s); asking again",
                    res.provider, len(msg), asks_something(msg))
        retry_user = user if asks_something(msg) else (
            user + "\nYour reply MUST end with exactly one question for the candidate.")
        res = await llm.generate_json(system, retry_user, schema, LIVE_MAX_TOKENS, LIVE_TEMPERATURE)
    return res


async def turn(state: InterviewState, answer_text: str, llm: FallbackLlm) -> EngineResult:
    """One interview turn. `state` is the app's copy; we return an updated copy."""
    s = state.model_copy(deep=True)
    answer = answer_text.strip()
    last_question = _last_question(s)
    if answer:
        s.history.append(HistoryItem(speaker="user", text=answer, kind="answer", topic=s.current_topic))

    # 1. Time checks. Owner feedback: the old fixed close ignored the last answer and
    # felt rushed, so the closing now reacts to it first (one LLM call).
    remaining = s.length_min * 60 - s.elapsed_s
    if remaining <= 0:
        return await _close_with_reaction(s, last_question, answer, llm)
    too_short = len(answer.split()) < MIN_ANSWER_WORDS
    if too_short and s.reprompts_on_current == 0:
        s.reprompts_on_current += 1
        s.history.append(HistoryItem(speaker="ai", text=REPROMPT_MESSAGE, kind="reprompt"))
        return EngineResult(REPROMPT_MESSAGE, s.current_question_type, "stuck", "reprompt", s,
                            False, None)

    # 2. Allowed actions + next topic
    allowed = ["next_question"] if (s.followups_on_current >= MAX_FOLLOWUPS or too_short) \
        else ["follow_up", "next_question"]
    if remaining <= WRAP_UP_S:
        # Don't start a topic there's no time for: finish this one, or close now.
        if "follow_up" not in allowed:
            return await _close_with_reaction(s, last_question, answer, llm)
        allowed = ["follow_up"]
    next_topic = pick_next_topic(s)

    # 3. One LLM call
    user = build_turn_prompt(s, allowed, next_topic, last_question, answer)
    res = await _generate(llm, system_prompt(s), user, TurnReply, needs_question=True)
    reply: TurnReply = res.value  # type: ignore[assignment]
    reply.message = one_question(for_speech(reply.message))

    # 4. Enforce rules on the reply
    action = reply.action
    if action not in allowed:
        log.warning("LLM chose disallowed action %s (allowed %s); overriding", action, allowed)
        action = "next_question"
        if next_topic is not None:
            # Seen 2026-11-30: the kept follow-up got glued to the new topic ("Which sections
            # of a post-mortem…"). Ask once more for a real question about the new topic.
            retry_user = (user + "\nYou must now move on: react in a few words, then ask ONE "
                          "new question about this topic only: " + _topic_line(next_topic))
            res = await _generate(llm, system_prompt(s), retry_user, TurnReply, needs_question=True)
            reply = res.value  # type: ignore[assignment]
            reply.message = one_question(for_speech(reply.message))
    if reply.assessment in ("stuck", "off_topic") and action == "follow_up" and too_short:
        action = "next_question"
    if (action == "next_question" and next_topic is not None and "follow_up" in allowed
            and still_on_current(reply.message, topic_lookup(s).get(s.current_topic or ""), next_topic)):
        # Seen 2026-11-30: "next_question" while still asking about the bridge puzzle, so the
        # app moved to the next topic and tagged the answers with the wrong puzzle.
        log.info("reply is still about the current topic; treating it as a follow-up")
        action = "follow_up"
    unclear_term = reply.unclear_term.strip()[:80]
    clarifying = reply.assessment == "unclear" and bool(unclear_term) and action == "follow_up"
    if clarifying and s.clarified_on_current >= MAX_CLARIFY:
        log.info("already asked to clarify a misheard word on this question")
    asked_back = reply.assessment == "question"  # the candidate asked a clarifying question
    if asked_back and "follow_up" in allowed:
        action = "follow_up"  # answer it and let them continue; never "move on"
    missed = not clarifying and not asked_back and (
        reply.assessment in ("wrong", "off_topic") or not reply.answered_the_question)
    if missed and action == "follow_up" and s.redirects_on_current >= MAX_REDIRECTS:
        log.info("already redirected once on this question; moving on")
        action = "next_question"
    if (clarifying and s.clarified_on_current < MAX_CLARIFY
            and unclear_term.lower() not in answer.lower()          # it's the INTENDED term
            and unclear_term.lower() not in reply.message.lower()):  # ...but the model didn't ask
        # Seen in week 2: the model flagged "Redis cache" but asked something else. Ask in code.
        reply.message = f"Just to check, did you mean {unclear_term}?"
    if unclear_term and s.history and s.history[-1].speaker == "user":
        # Kept for the report: flagged as possibly unclear pronunciation, never as wrong.
        s.history[-1].unclear_term = unclear_term

    # 5. Update state
    if action == "follow_up":
        if clarifying and s.clarified_on_current < MAX_CLARIFY:
            s.clarified_on_current += 1  # the first clarification doesn't use up a follow-up
        elif asked_back:
            pass  # answering their question isn't a follow-up of ours
        else:
            s.followups_on_current += 1  # ...any further one does, so the 2-follow-up cap holds
        if missed:
            s.redirects_on_current += 1
        kind = "follow_up"
    else:
        s.topic_log.append(f"{_topic_title(s, s.current_topic)}: {reply.assessment}")
        if reply.assessment == "strong":
            s.difficulty = min(5, s.difficulty + 1)
        elif reply.assessment == "stuck":
            s.difficulty = max(1, s.difficulty - 1)
        if next_topic:
            s.topics_used.append(next_topic.id)
            s.current_topic = next_topic.id
        else:
            s.current_topic = "extra"
        s.followups_on_current = 0
        s.redirects_on_current = 0
        s.clarified_on_current = 0
        kind = "main"
    s.reprompts_on_current = 0
    s.current_question_type = reply.question_type
    s.history.append(HistoryItem(speaker="ai", text=reply.message, kind=kind))
    return EngineResult(reply.message, reply.question_type, reply.assessment, action, s, False, res)


def stt_prompt(state: InterviewState) -> str:
    """Whisper prompt for the answer to the current question: the topic's key terms first
    (helps spell technical words: Redis, TTL, idempotency), then the filler-heavy text that
    keeps "umm"s (TRD §4.4). Whisper reads the prompt as preceding transcript context."""
    t = topic_lookup(state).get(state.current_topic or "")
    if t:  # CV/JD topics bring the candidate's own project and technology names
        return f"{t.title}: {t.hint}. {FILLER_PROMPT}"
    return FILLER_PROMPT


def question_style(rng: random.Random | None = None) -> str:
    """Chosen in code (not by the LLM) so the mix stays predictable: about 1 in 3 new
    topics get a short scenario; the rest are direct theory/concept questions."""
    return "scenario" if (rng or random).random() < SCENARIO_SHARE else "direct"


def build_turn_prompt(s: InterviewState, allowed: list[str], next_topic: Topic | None,
                      last_question: str, answer: str, style: str | None = None) -> str:
    """The user message for one live turn: summary + last Q&A only (no full transcript)."""
    style_line = (f"Question style if you choose next_question: {style or question_style()}\n"
                  if "next_question" in allowed else "")
    return (
        f"Allowed actions: {', '.join(allowed)}\n"
        f"Current topic: {_topic_title(s, s.current_topic)}\n"
        f"{_reference_line(s)}"
        f"If you choose next_question, your question MUST be about this topic: "
        f"{_topic_line(next_topic)}\n"
        f"{_avoid_line(s) if 'next_question' in allowed else ''}"
        f"{style_line}"
        f"Summary so far: {_summary(s)}\n"
        f"Never repeat your last question in other words. If the candidate already gave an "
        f"example or answered it, build on what they said or move on.\n\n"
        f"Your last question: {last_question}\n"
        f"Candidate's last answer: {_trim(answer) if answer else '(no answer)'}"
    )


async def _close_with_reaction(s: InterviewState, last_question: str, answer: str,
                               llm: FallbackLlm) -> EngineResult:
    """React honestly to the last answer, then close warmly. Falls back to the fixed
    close if there's no answer or both LLMs fail (the interview must always end)."""
    if not answer:
        return _close(s)
    system = (PROMPT_DIR / "closing_v1.md").read_text(encoding="utf-8").format(
        level=s.level, role_label=ROLE_LABEL[s.role])
    user = (f"{_reference_line(s)}Your last question: {last_question}\n"
            f"Candidate's last answer: {_trim(answer)}")
    try:
        res = await _generate(llm, system, user, ClosingReply)
    except Exception:  # noqa: BLE001 - any failure: still end the interview politely
        log.warning("closing reaction failed; using the fixed close")
        return _close(s)
    message = for_speech(res.value.message)  # type: ignore[attr-defined]
    if not is_complete(message):
        return _close(s)  # still cut off: the fixed close is better than half a sentence
    s.ended = True
    s.history.append(HistoryItem(speaker="ai", text=message, kind="close"))
    return EngineResult(message, s.current_question_type, None, "close", s, True, res)


def _close(s: InterviewState) -> EngineResult:
    s.ended = True
    s.history.append(HistoryItem(speaker="ai", text=CLOSE_MESSAGE, kind="close"))
    return EngineResult(CLOSE_MESSAGE, s.current_question_type, None, "close", s, True, None)
