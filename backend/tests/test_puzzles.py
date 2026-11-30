"""Puzzle round (owner report 2026-11-30): a correct weighing answer was marked wrong, and
the report hid real answers behind "[add: your number]"."""

import random

import pytest

from app.engine import interview_engine as engine
from app.providers.fakes import FakeLlm
from app.providers.fallback import FallbackLlm
from app.report import builder as b
from app.engine.models import TurnReply

pytestmark = pytest.mark.anyio


def test_every_puzzle_has_a_verified_solution():
    for t in engine.load_topics("analytical"):
        assert len(t.solution) > 40, t.id
    clock = next(t for t in engine.load_topics("analytical") if t.id == "pz_clock_angle")
    assert "7.5 degrees" in clock.solution


async def test_interviewer_judges_against_the_solution_and_answers_record_their_topic():
    first = FakeLlm([{"message": "Hi, I'm Vikram. Eight balls, one heavier, two weighings: how?",
                      "question_type": "technical"}])
    res = await engine.start("analytical", "junior", 15, FallbackLlm(first, None), rng=random.Random(5))
    s = res.state
    s.current_topic = "pz_heavier_ball"
    turn_llm = FakeLlm([TurnReply(answered_the_question=True, assessment="strong", unclear_term="",
                                  action="next_question", message="Right. What is 2 plus 2?",
                                  question_type="technical")])
    out = await engine.turn(s, "Split 3, 3 and 2, weigh 3 against 3, then the remaining two.",
                            FallbackLlm(turn_llm, None))
    prompt = turn_llm.calls[0]["user"]
    assert "Reference solution for the current puzzle" in prompt and "3, 3 and 2" in prompt
    assert "never reveal" in prompt
    answer_item = [h for h in out.state.history if h.speaker == "user"][-1]
    assert answer_item.topic == "pz_heavier_ball"


def test_report_judge_gets_the_puzzle_solution():
    a = b.AnswerIn(question="Angle at 3:15?", question_type="technical", topic_id="pz_clock_angle",
                   transcript=b.Transcript(text="Zero degrees.", words=[], segments=[], duration_s=3))
    text = b._answers_prompt([a], 0)
    assert "Reference solution" in text and "7.5 degrees" in text
    plain = b.AnswerIn(question="What is REST?", question_type="technical",
                       transcript=b.Transcript(text="An API style.", words=[], segments=[], duration_s=3))
    assert "Reference solution" not in b._answers_prompt([plain], 0)


async def test_technical_better_version_keeps_real_numbers():
    from tests.test_report import judgement, answer
    j = judgement(0, better="At 3:15 the angle is 7.5 degrees because the hour hand moved.")
    rep = await b.build_report(FallbackLlm(FakeLlm([{"answers": [j]}]), None), "analytical", "junior",
                               [answer("It is zero degrees at three fifteen I think.", "technical")])
    assert "7.5 degrees" in rep["answers"][0]["better_version"]



def test_500_is_five_hundred():
    from app.analysis.numbers import number_words, spell_numbers
    from app.api.report import reading_accuracy
    assert number_words("500") == ["five", "hundred"]
    assert number_words("7.5") == ["seven", "point", "five"]
    assert number_words("1,250") == ["one", "thousand", "two", "hundred", "fifty"]
    assert spell_numbers(["five", "hundred", "and", "twelve"]) == ["five", "hundred", "twelve"]
    r = reading_accuracy("The app now handles more than five hundred members.",
                         "The app now handles more than 500 members.")
    assert r["accuracy"] == 100 and not r["changed"] and not r["missed"]


def test_spoken_number_in_a_story_is_not_called_invented():
    out = b.strip_invented_numbers("We grew to 500 users and cut costs by 30%.",
                                   "we grew to about five hundred users")
    assert "500 users" in out and "[add: your number]" in out  # 30% was never said


async def test_a_reply_without_a_question_is_asked_again():
    first = FakeLlm([{"message": "Hi, I'm Ananya. What is a linked list?", "question_type": "technical"}])
    res = await engine.start("backend", "junior", 15, FallbackLlm(first, None), rng=random.Random(2))
    turn_llm = FakeLlm([
        TurnReply(answered_the_question=True, assessment="strong", unclear_term="",
                  action="next_question", message="Right, that's the classic approach.",
                  question_type="technical"),
        TurnReply(answered_the_question=True, assessment="strong", unclear_term="",
                  action="next_question", message="Right. How would you reverse it?",
                  question_type="technical"),
    ])
    out = await engine.turn(res.state, "Nodes that point to the next node, in order.",
                            FallbackLlm(turn_llm, None))
    assert out.message.endswith("?") and len(turn_llm.calls) == 2
    assert "MUST end with exactly one question" in turn_llm.calls[1]["user"]


def test_asks_something_accepts_prompts_and_questions():
    assert engine.asks_something("Good. Tell me about yourself.")
    assert engine.asks_something("Right. How would you reverse it?")
    assert engine.asks_something("Nice. Walk me through your approach.")
    assert not engine.asks_something("Right, that's the classic two-pointer cycle detection.")


def test_every_puzzle_has_a_full_statement_used_in_the_prompt():
    bridge = next(t for t in engine.load_topics("analytical") if t.id == "pz_bridge_torch")
    assert "1, 2, 5 and 10 minutes" in bridge.statement and "one torch" in bridge.statement
    line = engine._topic_line(bridge)
    assert "Ask this puzzle COMPLETELY" in line and "1, 2, 5 and 10" in line
    assert all(t.statement for t in engine.load_topics("analytical"))


async def test_clarifying_question_is_answered_and_not_counted_as_a_miss():
    first = FakeLlm([{"message": "Hi, I'm Ananya. Four people must cross a bridge... What is the shortest time?",
                      "question_type": "technical"}])
    res = await engine.start("analytical", "junior", 15, FallbackLlm(first, None), rng=random.Random(5))
    reply = TurnReply(answered_the_question=False, assessment="question", unclear_term="",
                      action="next_question",
                      message="There's no time limit; the goal is the shortest total time. How would you start?",
                      question_type="technical")
    out = await engine.turn(res.state, "What's the time limit?", FallbackLlm(FakeLlm([reply]), None))
    assert out.action == "follow_up"  # never moves on after a clarifying question
    assert out.state.redirects_on_current == 0 and out.state.followups_on_current == 0
    assert out.state.current_topic == res.state.current_topic


def test_next_question_that_still_talks_about_the_current_puzzle_is_a_follow_up():
    topics = {t.id: t for t in engine.load_topics("analytical")}
    msg = "That's not right, the two slowest shouldn't cross first. Which pair would you send across the bridge first?"
    assert engine.still_on_current(msg, topics["pz_bridge_torch"], topics["pz_cycle_detection"])
    nxt = "Good. How would you detect a cycle in a linked list with constant memory?"
    assert not engine.still_on_current(nxt, topics["pz_bridge_torch"], topics["pz_cycle_detection"])


def test_report_v3_does_not_penalise_clarifying_questions():
    assert "clarifying question to the interviewer" in b.PROMPT.read_text(encoding="utf-8")
