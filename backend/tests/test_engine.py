"""Interview engine rules (TRD §4.5, §10.1). FakeLlm: no network, no keys."""

import random

import pytest

from app.core.errors import ProviderRateLimitError
from app.engine import interview_engine as engine
from app.engine.models import TurnReply
from app.providers.fakes import FakeLlm
from app.providers.fallback import FallbackLlm

pytestmark = pytest.mark.anyio


def reply(action="follow_up", assessment="ok", msg="How exactly did you measure it?",
          qtype="technical", answered=True, unclear=""):
    return TurnReply(answered_the_question=answered, assessment=assessment, unclear_term=unclear,
                     action=action, message=msg, question_type=qtype)


def llm(*replies):
    return FallbackLlm(FakeLlm(list(replies)), None)


async def started(role="backend", level="junior", length=15):
    first = FakeLlm([{"message": "Hi, I'm your interviewer today. How would you design a REST API?",
                      "question_type": "technical"}])
    return await engine.start(role, level, length, FallbackLlm(first, None),
                              rng=random.Random(42))  # fixed seed: same shuffle in every run


def title(topic_id, role="backend"):
    return next(t.title for t in engine.load_topics(role) if t.id == topic_id)


async def test_start_sets_difficulty_topic_and_history():
    res = await started(level="senior")
    s = res.state
    assert s.difficulty == 4
    first = s.topic_order[0]
    assert s.topics_used == [first] and s.current_topic == first
    # senior interviews only get topics tagged for senior
    assert all("senior" in t.levels for t in engine.load_topics("backend") if t.id in s.topic_order)
    assert s.history[-1].speaker == "ai" and s.history[-1].kind == "main"
    assert res.action == "main" and not res.ended


async def test_time_up_reacts_to_last_answer_then_closes():
    s = (await started(length=5)).state
    s.elapsed_s = 300
    fake = FakeLlm([{"message": "Hmm, encryption isn't how passwords are stored. Thanks for your time; "
                                "your report will be ready in a moment."}])
    res = await engine.turn(s, "I would encrypt the passwords with a key", FallbackLlm(fake, None))
    assert res.action == "close" and res.ended
    assert res.message.startswith("Hmm, encryption isn't")
    assert "Candidate's last answer: I would encrypt" in fake.calls[0]["user"]
    assert fake.calls[0]["schema"] == "ClosingReply"


async def test_time_up_without_answer_uses_fixed_close():
    s = (await started(length=5)).state
    s.elapsed_s = 300
    fake = FakeLlm([])
    res = await engine.turn(s, "", FallbackLlm(fake, None))
    assert res.ended and res.message == engine.CLOSE_MESSAGE and fake.calls == []


async def test_closing_still_ends_if_llm_fails():
    from app.core.errors import ProviderUnavailableError
    s = (await started(length=5)).state
    s.elapsed_s = 300
    bad = FakeLlm(error=ProviderUnavailableError("groq", "live_llm", "down"))
    res = await engine.turn(s, "a real answer here", FallbackLlm(bad, None))
    assert res.ended and res.message == engine.CLOSE_MESSAGE


async def test_last_45_seconds_finish_topic_instead_of_starting_new():
    s = (await started(length=5)).state
    s.elapsed_s = 270  # 30 s left
    fake = FakeLlm([reply("follow_up")])
    res = await engine.turn(s, "an answer that is long enough", FallbackLlm(fake, None))
    assert "Allowed actions: follow_up" in fake.calls[0]["user"]
    assert "next_question" not in fake.calls[0]["user"].split("\n")[0]
    assert res.action == "follow_up"
    # follow-ups used up in the last 45 s -> close (with a reaction), not a new topic
    s2 = res.state
    s2.followups_on_current = 2
    fake2 = FakeLlm([{"message": "Right, that covers it. Thanks for your time."}])
    res2 = await engine.turn(s2, "another long enough answer", FallbackLlm(fake2, None))
    assert res2.action == "close" and res2.ended


async def test_question_style_is_chosen_in_code_mostly_direct():
    rng = random.Random(0)
    styles = [engine.question_style(rng) for _ in range(300)]
    share = styles.count("scenario") / len(styles)
    assert 0.25 < share < 0.42  # about 1 in 3 scenarios, the rest direct theory questions
    s = (await started()).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "a long enough answer here", FallbackLlm(fake, None))
    assert "Question style if you choose next_question:" in fake.calls[0]["user"]
    assert '"direct" = a plain theory or concept question' in fake.calls[0]["system"]


async def test_empty_answer_reprompts_once_then_moves_on():
    s = (await started()).state
    fake = FakeLlm([reply(action="follow_up", assessment="stuck"),
                    reply(action="next_question", msg="Okay. What is a cache?")])
    r1 = await engine.turn(s, "", FallbackLlm(fake, None))
    assert r1.action == "reprompt" and fake.calls == []
    r2 = await engine.turn(r1.state, "uh", FallbackLlm(fake, None))
    assert r2.action == "next_question"  # disallowed follow_up overridden
    assert "Allowed actions: next_question" in fake.calls[0]["user"]


async def test_max_two_followups_then_forced_next_question():
    s = (await started()).state
    for _ in range(2):
        res = await engine.turn(s, "I would use JSON over HTTP with nouns", llm(reply()))
        assert res.action == "follow_up"
        s = res.state
    assert s.followups_on_current == 2
    fake = FakeLlm([reply(action="follow_up"),  # LLM ignores the rule...
                    reply(action="next_question", msg="Got it. What is idempotency?")])
    res = await engine.turn(s, "and status codes like 404", FallbackLlm(fake, None))
    assert "Allowed actions: next_question" in fake.calls[0]["user"]
    assert res.action == "next_question"  # ...engine enforces it
    assert res.state.followups_on_current == 0
    assert res.state.current_topic == s.topic_order[1]


async def test_difficulty_up_on_strong_down_on_stuck_with_bounds():
    s = (await started(level="senior")).state  # difficulty 4
    s = (await engine.turn(s, "a detailed correct answer with numbers",
                           llm(reply("next_question", "strong")))).state
    assert s.difficulty == 5
    s = (await engine.turn(s, "another excellent detailed answer",
                           llm(reply("next_question", "strong")))).state
    assert s.difficulty == 5  # capped
    s = (await engine.turn(s, "I am not sure about that one",
                           llm(reply("next_question", "stuck")))).state
    assert s.difficulty == 4


async def test_topics_never_repeat_and_run_out_gracefully():
    s = (await started()).state
    seen = set(s.topics_used)
    for _ in range(len(engine.topics_for_level("backend", "junior")) + 1):
        s = (await engine.turn(s, "an answer with enough words",
                               llm(reply("next_question")))).state
        assert len(s.topics_used) == len(set(s.topics_used))
        seen |= set(s.topics_used)
    assert len(seen) == len(engine.topics_for_level("backend", "junior"))
    assert s.current_topic == "extra"


async def test_prompt_contains_rules_context_and_role():
    s = (await started(role="aiml", level="mid")).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "I would use cross validation here", FallbackLlm(fake, None))
    call = fake.calls[0]
    assert "mid AI/ML Engineer" in call["system"] and "difficulty" in call["system"].lower()
    assert "Candidate's last answer: I would use cross validation here" in call["user"]
    assert f"Current topic: {title(s.topic_order[0], 'aiml')}" in call["user"]
    assert call["schema"] == "TurnReply"


async def test_fallback_used_when_primary_rate_limited():
    s = (await started()).state
    primary = FakeLlm(error=ProviderRateLimitError("groq", "live_llm", 5), name="groq")
    backup = FakeLlm([reply()], name="gemini")
    res = await engine.turn(s, "I would cache it in Redis", FallbackLlm(primary, backup))
    assert res.llm.used_fallback and res.llm.provider == "gemini"
    assert isinstance(res.llm.primary_error, ProviderRateLimitError)


async def test_no_fallback_configured_raises():
    s = (await started()).state
    primary = FakeLlm(error=ProviderRateLimitError("groq", "live_llm", 5), name="groq")
    with pytest.raises(ProviderRateLimitError):
        await engine.turn(s, "I would cache it in Redis", FallbackLlm(primary, None))


async def test_input_state_is_not_mutated():
    s = (await started()).state
    before = s.model_dump()
    await engine.turn(s, "a normal answer with words", llm(reply()))
    assert s.model_dump() == before


async def test_prompt_has_summary_and_last_qa_not_full_transcript():
    s = (await started()).state
    s = (await engine.turn(s, "FIRST ANSWER about resources and verbs", llm(reply("next_question", "vague")))).state
    s = (await engine.turn(s, "SECOND ANSWER about indexes on user id", llm(reply("follow_up")))).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "THIRD ANSWER with more detail", FallbackLlm(fake, None))
    u = fake.calls[0]["user"]
    assert "FIRST ANSWER" not in u and "SECOND ANSWER" not in u  # older answers summarised, not sent
    assert "Candidate's last answer: THIRD ANSWER with more detail" in u
    assert f"Topics finished so far (how the candidate did): {title(s.topic_log and s.topic_order[0])}: vague" in u
    assert "Follow-ups asked on the current topic: 1" in u
    assert "Your last question:" in u


def test_long_answer_is_trimmed_in_prompt():
    long = " ".join(f"w{i}" for i in range(1000))
    assert engine._trim(long).startswith("… w650") and len(engine._trim(long).split()) == 351


def test_for_speech_cleans_llm_text():
    assert engine.for_speech("When can a B‑tree index **hurt**?") == "When can a B-tree index hurt?"
    assert engine.for_speech("trade‑offs — why?") == "trade-offs , why?"


async def test_next_question_prompt_names_the_required_topic():
    s = (await started()).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "some answer with words", FallbackLlm(fake, None))
    assert f"MUST be about this topic: {title(s.topic_order[1])}" in fake.calls[0]["user"]


async def test_wrong_answer_gets_one_redirect_then_moves_on():
    s = (await started()).state
    r1 = await engine.turn(s, "relational databases are always the best for documents",
                           llm(reply("follow_up", "wrong", "That's relational; what about a document store?")))
    assert r1.action == "follow_up" and r1.state.redirects_on_current == 1
    fake = FakeLlm([reply("follow_up", "off_topic", "Back to the question?")])
    r2 = await engine.turn(r1.state, "banks use relational databases for security", FallbackLlm(fake, None))
    assert "Already redirected on the current question: yes" in fake.calls[0]["user"]
    assert r2.action == "next_question"  # engine: only one redirect per question
    assert r2.state.redirects_on_current == 0


async def test_recent_acknowledgements_are_listed_to_avoid():
    s = (await started()).state
    for msg in ("Got it. Why?", "I see. And how?"):
        s = (await engine.turn(s, "a long enough answer here", llm(reply(msg=msg)))).state
    # 3rd follow-up is over the limit, so the engine asks once more for a new-topic question
    fake = FakeLlm([reply(), reply(action="next_question", msg="Okay. What is caching?")])
    await engine.turn(s, "another long enough answer", FallbackLlm(fake, None))
    assert 'never reuse these recent openings: "I see", "Got it"' in fake.calls[0]["system"]


async def test_prompt_asks_for_honest_reaction():
    s = (await started()).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "a long enough answer here", FallbackLlm(fake, None))
    assert "honest reaction to what the candidate actually said" in fake.calls[0]["system"]
    assert "Can you explain" in fake.calls[0]["system"]  # told not to open with it


async def test_unclear_word_is_clarified_once_and_kept_for_report():
    s = (await started()).state
    r1 = await engine.turn(s, "I will place the Red sketch in front of the API",
                           llm(reply("follow_up", "unclear", "Just to check, did you mean Redis cache?",
                                     unclear="Redis cache", answered=False)))
    st = r1.state
    assert st.clarified_on_current == 1 and st.followups_on_current == 0  # no follow-up used
    assert st.redirects_on_current == 0  # not treated as a wrong answer
    assert st.history[-2].speaker == "user" and st.history[-2].unclear_term == "Redis cache"
    fake = FakeLlm([reply()])
    await engine.turn(st, "yes Redis cache in front of the API", FallbackLlm(fake, None))
    assert "Already asked to clarify a misheard word on it: yes" in fake.calls[0]["user"]


async def test_engine_asks_did_you_mean_when_model_forgets():
    s = (await started()).state
    r = await engine.turn(s, "I will place the Red sketch in front of the API",
                          llm(reply("follow_up", "unclear", "You've named the idea, but not how it works?",
                                    unclear="Redis cache")))
    assert r.message == "Just to check, did you mean Redis cache?"


async def test_did_you_mean_not_forced_when_term_is_what_was_heard():
    s = (await started()).state
    r = await engine.turn(s, "I will place the Red sketch in front of the API",
                          llm(reply("follow_up", "unclear", "Did you mean a Redis cache, and why there?",
                                    unclear="Red sketch")))
    assert r.message != "Just to check, did you mean Red sketch?"


async def test_repeated_clarifications_still_hit_the_followup_cap():
    s = (await started()).state
    for _ in range(3):
        s = (await engine.turn(s, "the Red sketch thing again and again",
                               llm(reply("follow_up", "unclear", "Did you mean Redis?", unclear="Redis")))).state
    assert s.clarified_on_current == 1 and s.followups_on_current == 2


def test_stt_prompt_has_topic_terms_and_fillers():
    st = engine.new_state("backend", "junior", 15)
    st.current_topic = "caching"
    p = engine.stt_prompt(st)
    assert p.startswith("Caching: where to cache, invalidation, TTLs, cache stampede, Redis.")
    assert "Umm, so, uh" in p


def test_level_and_role_leak_is_removed():
    leaked = ("Could you give me a scenario where the overhead outweighs the speedup "
              "for a junior backend developer?")
    assert engine.for_speech(leaked).endswith("outweighs the speedup?")
    assert engine.for_speech("As a senior engineer, what would you do?") == "What would you do?"
    assert engine.for_speech("What would you do, as a junior developer, first?") == \
        "What would you do, first?"
    assert engine.for_speech("I see. As an intern candidate, how would you start?") == \
        "I see. How would you start?"


def test_one_question_trims_two_part_questions():
    assert engine.one_question("Could you explain which locking mechanism you would use and how it works?")         == "Could you explain which locking mechanism you would use?"
    assert engine.one_question("What is a B-tree index, and when would it slow writes?") == "What is a B-tree index?"
    assert engine.one_question("Why? And how would you test it?") == "Why?"
    assert engine.one_question("How do you balance speed and quality?") == "How do you balance speed and quality?"
    assert engine.one_question("Got it. Why and how?") == "Got it. Why and how?"  # stub guard


async def test_not_answering_the_question_counts_as_a_redirect():
    s = (await started()).state
    r = await engine.turn(s, "I would talk about something else entirely",
                          llm(reply("follow_up", "ok", "That's a different question; what about X?", answered=False)))
    assert r.state.redirects_on_current == 1


async def test_opening_is_one_question_and_greets():
    first = FakeLlm([{"message": "Hi, I'm your interviewer today. How would you design a REST endpoint "
                                 "for new users and what status code would you return?",
                      "question_type": "technical"}])
    res = await engine.start("backend", "junior", 5, FallbackLlm(first, None))
    assert res.message == "Hi, I'm your interviewer today. How would you design a REST endpoint for new users?"
    assert "Hi, I'm your interviewer today" in first.calls[0]["user"]


def test_opening_words():
    assert engine.opening_words("Got it. Why?") == "Got it"
    assert engine.opening_words("I see, and how?") == "I see"
    assert engine.opening_words("Why would you cache it?") is None


def test_topic_order_is_shuffled_level_filtered_and_recent_last():
    a = engine.build_topic_order("backend", "junior", [], random.Random(1))
    b = engine.build_topic_order("backend", "junior", [], random.Random(2))
    assert a != b and sorted(a) == sorted(b)  # different order, same topics
    assert set(a) == {t.id for t in engine.topics_for_level("backend", "junior")}
    recent = a[:3]
    c = engine.build_topic_order("backend", "junior", recent, random.Random(3))
    assert set(c[-3:]) == set(recent)  # last session's topics come last


def test_levels_get_different_topics():
    intern = {t.id for t in engine.topics_for_level("backend", "intern")}
    senior = {t.id for t in engine.topics_for_level("backend", "senior")}
    assert "system_design" in senior and "system_design" not in intern
    assert "http_basics" in intern and "http_basics" not in senior


async def test_earlier_session_questions_are_passed_to_avoid():
    first = FakeLlm([{"message": "Hi, I'm your interviewer today. What is an index?",
                      "question_type": "technical"}])
    res = await engine.start("backend", "junior", 15, FallbackLlm(first, None),
                             recent_questions=["How would you design a REST endpoint for users?"],
                             rng=random.Random(5))
    assert "never repeat or closely rephrase them): How would you design a REST endpoint" in \
        first.calls[0]["user"]
    fake = FakeLlm([reply("next_question")])
    await engine.turn(res.state, "an answer that is long enough", FallbackLlm(fake, None))
    assert "earlier sessions" in fake.calls[0]["user"]


async def test_level_guidance_in_system_prompt():
    s = (await started(level="senior")).state
    fake = FakeLlm([reply()])
    await engine.turn(s, "a long enough answer here", FallbackLlm(fake, None))
    assert "architecture at scale" in fake.calls[0]["system"]


def test_every_role_has_ten_unique_topics():
    for role in ("frontend", "backend", "aiml", "hr", "product"):
        topics = engine.load_topics(role)
        assert len(topics) == 20 and len({t.id for t in topics}) == 20
        for level in ("intern", "junior", "mid", "senior"):
            assert len(engine.topics_for_level(role, level)) >= 6, (role, level)


def test_is_complete():
    assert engine.is_complete("What is a dirty read?") and engine.is_complete('He said "done."')
    assert not engine.is_complete("You have a catalog and the page is slow because every request")


async def test_cut_off_message_is_asked_again():
    s = (await started()).state
    fake = FakeLlm([reply(msg="You have a catalog and the page is slow because every request"),
                    reply(msg="Fair enough. What does a 403 tell the client?")])
    res = await engine.turn(s, "I would add an index on the column and check the query plan first.",
                            FallbackLlm(fake, None))
    assert res.message == "Fair enough. What does a 403 tell the client?"
    assert len(fake.calls) == 2


def test_persona_shapes_the_prompt_and_unknown_is_neutral():
    s = engine.new_state("backend", "junior", 15, persona="vikram")
    p = engine.system_prompt(s)
    assert "you are Vikram" in p and "devil's advocate" in p
    assert "keep every rule above" in p  # personality never overrides honesty rules
    assert engine.new_state("backend", "junior", 15, persona="nobody").persona == ""
    assert "Your personality" not in engine.system_prompt(engine.new_state("backend", "junior", 15))


def test_named_interviewer_introduces_themselves_in_mix_mode():
    assert engine.about_you_opening("ananya").startswith("Hi, I'm Ananya, your interviewer")
    assert engine.about_you_opening("").startswith("Hi, I'm your interviewer")


@pytest.mark.parametrize("role", ["frontend", "backend", "aiml", "ai_engineer", "hr", "product", "system_design", "lld", "analytical"])
def test_every_role_has_enough_topics_per_level(role):
    for level in ("intern", "junior", "mid", "senior"):
        assert len(engine.topics_for_level(role, level)) >= 6, (role, level)
    assert engine.ROLE_LABEL[role]


async def test_system_design_interview_starts():
    first = FakeLlm([{"message": "Hi, I'm Vikram, your interviewer today. How would you design a URL shortener?",
                      "question_type": "technical"}])
    res = await engine.start("system_design", "mid", 15, FallbackLlm(first, None),
                             rng=random.Random(1), persona="vikram")
    assert res.state.role == "system_design" and res.state.persona == "vikram"
    assert res.state.current_topic.startswith("sd_")



async def test_forced_topic_change_asks_a_fresh_question_about_the_new_topic():
    s = (await started()).state
    s.followups_on_current = engine.MAX_FOLLOWUPS  # only next_question is allowed now
    fake = FakeLlm([
        reply(action="follow_up", msg="Which parts would you skim?"),  # disallowed
        reply(action="next_question", msg="Fair. How would you design a REST API for orders?"),
    ])
    res = await engine.turn(s, "I would read the docs that matter for the project.", FallbackLlm(fake, None))
    assert res.action == "next_question" and res.message.startswith("Fair. How would you design")
    assert len(fake.calls) == 2 and "You must now move on" in fake.calls[1]["user"]


def test_turn_prompt_forbids_repeating_the_last_question():
    import random as rnd
    s = engine.new_state("hr", "junior", 15, rng=rnd.Random(1))
    p = engine.build_turn_prompt(s, ["follow_up"], None, "Which parts would you skim?", "CRUD and queries")
    assert "Never repeat your last question" in p
