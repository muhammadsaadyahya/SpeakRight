"""Report builder and endpoints (TRD §7.5-7.8)."""

import io
import json
import wave

import httpx
import numpy as np
import pytest

from app.core.errors import ProviderUnavailableError
from app.providers.base import Segment, Transcript, Word
from app.providers.fakes import FakeLlm
from app.providers.fallback import FallbackLlm
from app.report import builder as b

pytestmark = pytest.mark.anyio


def answer(text, qtype="technical", acoustic=None, unclear=None, wps=2.5):
    ws, t = [], 0.0
    for w in text.replace(",", "").replace(".", "").replace("?", "").split():
        ws.append(Word(text=w, start=t, end=t + 0.3))
        t += 1 / wps
    return b.AnswerIn(question="Q?", question_type=qtype, unclear_term=unclear, acoustic=acoustic,
                      transcript=Transcript(text=text, words=ws,
                                            segments=[Segment(text=text, start=0, end=t)], duration_s=t))


def part(status="present", quote=""):
    return {"status": status, "quote": quote}


def judgement(i, quote_action="added an index", result="missing", correctness=3, mistake="",
              better="I added an index on user_id and latency fell from [add: before] to [add: after]."):
    return {"index": i, "relevance": 4, "relevance_reason": "on point", "specifics": 2,
            "specifics_reason": "no numbers", "reasoning": 3, "reasoning_reason": "some why",
            "correctness": correctness, "correctness_reason": "ok",
            "situation": part("present", "the API was slow"), "task": part("partial", ""),
            "action": part("present", quote_action), "result": part(result, ""),
            "answer_first": part("present", "I added an index"), "explains_why": part("missing"),
            "example": part("partial", "the API"), "key_mistake": mistake, "better_version": better}


STORY = "So um the API was slow and um I think maybe the database was the issue so I added an index."


def test_verify_quote_downgrades_invented_evidence():
    assert b.verify_quote(b.Part(status="present", quote="added an index"), STORY) == "present"
    assert b.verify_quote(b.Part(status="present", quote="cut latency by 90%"), STORY) == "partial"
    assert b.verify_quote(b.Part(status="partial", quote="nonsense"), STORY) == "missing"


def test_invented_numbers_are_removed_but_placeholders_kept():
    out = b.strip_invented_numbers("Latency fell 80% from 2 s, [add: before 3 s].", "it took 2 s")
    assert "80%" not in out and "2 s" in out and "[add: before 3 s]" in out


async def test_report_scores_fix_first_and_checks():
    fake = FakeLlm([{"answers": [judgement(0, result="missing"),
                                 judgement(1, quote_action="not in the answer at all")]}])
    # each answer < 30 s (no per-answer rates), but together >= 30 s: session is scored (pooled)
    answers = [answer(STORY, "behavioural", wps=1.0, acoustic={"pitch": {"sd_st": 2.5}, "statements": 1,
                                                                 "trailing": 0, "trailing_ratio": 0.0}),
               answer("I would hash passwords with bcrypt and a salt so they can't be reversed.",
                      unclear="bcrypt", wps=1.0)]
    rep = await b.build_report(FallbackLlm(fake, None), "backend", "junior", answers)
    assert rep["prompt_version"] == "report_v3" and rep["judged_by"] == ["fake-llm"]
    s = rep["scores"]
    assert all(0 <= s[k] <= 100 for k in ("overall", "answer", "delivery", "confidence"))
    a0, a1 = rep["answers"]
    assert a0["structure"]["type"] == "star" and a0["structure"]["parts"]["result"]["status"] == "missing"
    assert a0["metrics"]["fillers"] == 2 and [h["phrase"] for h in a0["metrics"]["hedges"]] == ["i think", "maybe"]
    assert a0["rubric"]["correctness"] is None  # behavioural: no "correct" story
    assert a1["structure"]["type"] == "technical" and a1["unclear_term"] == "bcrypt"
    assert rep["fix_first"] and rep["fix_first"]["text"]
    assert "one LLM call" and len(fake.calls) == 1
    assert a0["enough_speech"] is False and a0["delivery"] is None  # < 30 s: counts only
    fb = {i["key"]: i for i in a0["speech_feedback"]}
    assert fb["fillers"]["status"] == "info" and fb["fillers"]["value"].startswith("2 in ")
    assert rep["speech"]["judged"] is True and rep["speech"]["feedback"]


async def test_session_rates_are_pooled_not_averaged():
    # one "uh" in each of three ~20 s answers: 3/min per answer, ~3/min pooled too,
    # but one filler in ONE 20 s answer among three must pool to ~1/min, not average 1/min of rates
    calm = " ".join(["word"] * 40)
    answers = [answer("uh " + calm, wps=2.0), answer(calm, wps=2.0), answer(calm, wps=2.0)]
    fake = FakeLlm([{"answers": [judgement(i) for i in range(3)]}])
    rep = await b.build_report(FallbackLlm(fake, None), "backend", "junior", answers)
    fb = {i["key"]: i for i in rep["speech"]["feedback"]}
    assert fb["fillers"]["value"] == "1 (1.0 a minute)"
    assert fb["fillers"]["status"] == "good"  # <= 1/min: not a problem for the session
    assert rep["answers"][0]["speech_summary"].startswith("1 filler, 0 pauses mid-sentence in ")
    assert rep["fix_first"] is None or rep["fix_first"]["signal"] != "fillers"


async def test_report_chunks_and_falls_back():
    answers = [answer(f"Answer number {i} with enough words to count properly here.") for i in range(8)]
    primary = FakeLlm(error=ProviderUnavailableError("gemini", "report_llm", "503"), name="gemini")
    backup = FakeLlm([{"answers": [judgement(i) for i in range(6)]},
                      {"answers": [judgement(i) for i in range(6, 8)]}], name="groq")
    rep = await b.build_report(FallbackLlm(primary, backup), "backend", "mid", answers)
    assert len(backup.calls) == 2  # 8 answers -> chunks of 6 + 2
    assert all(p == "groq (backup)" for p in rep["judged_by"])
    assert len(rep["answers"]) == 8


async def test_short_answers_get_no_rate_scores_and_content_can_be_fix_first():
    bad = judgement(0, correctness=1, mistake="")
    bad.update({"relevance": 1, "specifics": 1})
    fake = FakeLlm([{"answers": [bad]}])
    rep = await b.build_report(FallbackLlm(fake, None), "backend", "junior",
                               [answer("And we're doing well uh?", wps=3)])
    a = rep["answers"][0]
    assert a["enough_speech"] is False and a["subscores"]["pace"] is None
    assert a["confidence"]["score"] is None and a["delivery"] is None
    assert rep["scores"]["overall"] == rep["scores"]["answer"]  # content only
    assert rep["fix_first"]["signal"] == "relevance"  # not "you said 'uh' 1 times"


def test_plural_times():
    assert b._times(1) == "1 time" and b._times(3) == "3 times"


async def test_empty_answers_are_skipped():
    rep = await b.build_report(FallbackLlm(FakeLlm([]), None), "backend", "junior",
                               [answer(" ").model_copy(update={"transcript": Transcript(
                                   text="", words=[], segments=[], duration_s=0)})])
    assert rep["answers"] == [] and rep["scores"] is None


async def test_mistake_can_be_fix_first():
    fake = FakeLlm([{"answers": [judgement(0, correctness=1,
                                           mistake="Passwords should be hashed, not encrypted.")]}])
    rep = await b.build_report(FallbackLlm(fake, None), "backend", "junior",
                               [answer("I would encrypt the passwords with a key and decrypt them to compare at login.")])
    assert "hashed, not encrypted" in rep["fix_first"]["text"]


# ---------------------------------------------------------------- endpoints
def wav_tone(seconds=2.0, freq=180.0):
    t = np.arange(int(16000 * seconds)) / 16000
    y = (0.3 * np.sin(2 * np.pi * freq * t) * 32767).astype(np.int16)
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000); w.writeframes(y.tobytes())
    return buf.getvalue()


def test_acoustic_endpoint_needs_no_keys(make_client):
    client, seen = make_client(lambda req: httpx.Response(500))
    tr = {"text": "hello there friend.", "words": [{"text": "hello", "start": 0, "end": 0.4},
          {"text": "there", "start": 0.5, "end": 0.9}, {"text": "friend", "start": 1.0, "end": 1.5}],
          "segments": [], "duration_s": 1.5}
    r = client.post("/v1/analysis/acoustic", data={"transcript": json.dumps(tr)},
                    files={"audio": ("a.wav", wav_tone(), "audio/wav")})
    assert r.status_code == 200, r.text
    assert r.json()["pitch"]["median_hz"] == pytest.approx(180, abs=5)
    assert "acoustic;dur=" in r.headers["server-timing"]
    assert seen == []  # never calls a provider


def test_report_endpoint_gemini_then_groq_backup(make_client):
    def handler(req: httpx.Request) -> httpx.Response:
        if req.url.host.startswith("generativelanguage"):
            return httpx.Response(503, json={})
        content = json.dumps({"answers": [judgement(0)]})
        return httpx.Response(200, json={"choices": [{"message": {"content": content}}]})
    client, seen = make_client(handler)
    body = {"role": "backend", "level": "junior",
            "answers": [json.loads(answer(STORY, "behavioural").model_dump_json())]}
    headers = {"X-Report-LLM-Provider": "gemini", "X-Report-LLM-Key": "AIzaUnitTestKey1234567890",
               "X-Report-LLM-Fallback-Provider": "groq", "X-Report-LLM-Fallback-Key": "gsk_unitTestKey1234567890"}
    r = client.post("/v1/report", headers=headers, json=body)
    assert r.status_code == 200, r.text
    assert r.json()["judged_by"] == ["groq (backup)"]
    g = next(x for x in seen if x.url.host.startswith("generativelanguage"))
    assert "gemini-3.5-flash-lite" in g.url.path
    assert not any(x.url.path.endswith("/audio/transcriptions") for x in seen)  # report never sends audio


def test_report_requires_report_key(make_client):
    client, _ = make_client(lambda req: httpx.Response(200, json={}))
    r = client.post("/v1/report", headers={}, json={"role": "backend", "level": "junior", "answers": []})
    assert r.status_code == 401 and r.json()["error"]["code"] == "REPORT_LLM_KEY_MISSING"


async def test_punctuation_only_turns_are_skipped():
    fake = FakeLlm([{"answers": [judgement(0)]}])
    rep = await b.build_report(FallbackLlm(fake, None), "backend", "junior",
                               [answer("."), answer("I would hash passwords with bcrypt and a salt.")])
    assert len(rep["answers"]) == 1 and rep["answers"][0]["transcript"].startswith("I would")


def retry_handler(text="I would hash passwords with bcrypt and a salt so they can't be reversed."):
    def handler(req: httpx.Request) -> httpx.Response:
        if req.url.path.endswith("/audio/transcriptions"):
            words = [{"word": w, "start": i * 0.4, "end": i * 0.4 + 0.3} for i, w in enumerate(text.split())]
            return httpx.Response(200, json={"text": text, "words": words, "duration": 6.0,
                                             "segments": [{"text": text, "start": 0, "end": 6}]})
        if req.url.host.startswith("generativelanguage"):
            return httpx.Response(503, json={})
        content = json.dumps({"answers": [judgement(0)]})
        return httpx.Response(200, json={"choices": [{"message": {"content": content}}]})
    return handler


RETRY_HEADERS = {"X-STT-Provider": "groq", "X-STT-Key": "gsk_unitTestKey1234567890",
                 "X-Report-LLM-Provider": "gemini", "X-Report-LLM-Key": "AIzaUnitTestKey1234567890",
                 "X-Report-LLM-Fallback-Provider": "groq", "X-Report-LLM-Fallback-Key": "gsk_unitTestKey1234567890"}


def test_evaluate_answer_returns_one_report_answer(make_client):
    client, seen = make_client(retry_handler())
    r = client.post("/v1/answers/evaluate", headers=RETRY_HEADERS,
                    data={"question": "How should passwords be stored?", "question_type": "technical",
                          "role": "backend", "level": "junior", "speech_regions": json.dumps([[0, 6000]])},
                    files={"audio": ("a.wav", wav_tone(6.0), "audio/wav")})
    assert r.status_code == 200, r.text
    b_ = r.json()
    a = b_["answer"]
    assert a["transcript"].startswith("I would hash") and a["answer_score"] is not None
    assert a["acoustic"]["pitch"]["median_hz"] == pytest.approx(180, abs=5)  # pitch ran too
    assert b_["judged_by"] == ["groq (backup)"]
    stt = next(x for x in seen if x.url.path.endswith("/audio/transcriptions"))
    assert b"How should passwords be stored?" in stt.content  # question helps Whisper spell terms


def test_evaluate_answer_needs_stt_and_report_keys(make_client):
    client, _ = make_client(retry_handler())
    h = {k: v for k, v in RETRY_HEADERS.items() if not k.startswith("X-STT")}
    r = client.post("/v1/answers/evaluate", headers=h,
                    data={"question": "Q?", "role": "backend", "level": "junior"},
                    files={"audio": ("a.wav", wav_tone(), "audio/wav")})
    assert r.status_code == 401 and r.json()["error"]["code"] == "STT_KEY_MISSING"


def test_evaluate_answer_with_no_speech(make_client):
    client, _ = make_client(retry_handler(text="."))
    r = client.post("/v1/answers/evaluate", headers=RETRY_HEADERS,
                    data={"question": "Q?", "role": "backend", "level": "junior"},
                    files={"audio": ("a.wav", wav_tone(), "audio/wav")})
    assert r.status_code == 422 and r.json()["error"]["code"] == "NO_SPEECH"


def test_practice_speech_returns_feedback_without_an_ai_judge(make_client):
    long = " ".join(["so um the index helps the database find rows quickly"] * 8)
    client, seen = make_client(retry_handler(text=long))
    r = client.post("/v1/practice/speech", headers={"X-STT-Provider": "groq", "X-STT-Key": "gsk_unitTestKey1234567890"},
                    data={"prompt": "Explain an index."},
                    files={"audio": ("a.wav", wav_tone(4.0), "audio/wav")})
    assert r.status_code == 200, r.text
    b_ = r.json()
    keys = {i["key"] for i in b_["feedback"]}
    assert {"pace", "fillers", "pauses"} <= keys and b_["metrics"]["fillers"] == 8
    assert not any("chat/completions" in str(x.url) or "generativelanguage" in str(x.url) for x in seen)


def test_reading_accuracy_finds_skipped_and_changed_words():
    from app.api.report import reading_accuracy
    r = reading_accuracy("The quick brown fox jumps over the lazy dog.",
                         "The um quick fox jumps over a lazy dog")
    assert r["words"] == 9 and r["missed"] == ["brown"]
    assert r["changed"] == ["the → a"] and r["accuracy"] == 78


def test_reading_practice_does_not_prompt_whisper_with_the_text(make_client):
    client, seen = make_client(retry_handler(text="The quick fox jumps over the lazy dog."))
    r = client.post("/v1/practice/speech", headers={"X-STT-Provider": "groq", "X-STT-Key": "gsk_unitTestKey1234567890"},
                    data={"reference_text": "The quick brown fox jumps over the lazy dog."},
                    files={"audio": ("a.wav", wav_tone(3.0), "audio/wav")})
    assert r.status_code == 200, r.text
    assert r.json()["reading"]["missed"] == ["brown"]
    stt = next(x for x in seen if x.url.path.endswith("/audio/transcriptions"))
    assert b"brown fox" not in stt.content  # would hide skipped words


def test_random_practice_question_comes_from_the_topic_banks(make_client):
    import random as rnd
    from app.engine.practice_questions import random_question
    seen = {random_question("junior", rng=rnd.Random(i))["role"] for i in range(40)}
    assert len(seen) >= 4  # spread across sections, not one bank
    b_ = random_question("mid", "behavioural", rng=rnd.Random(1))
    assert b_["question_type"] == "behavioural" and b_["role"] == "hr"
    client, _ = make_client(lambda req: httpx.Response(500))
    r = client.get("/v1/practice/random-question", params={"level": "senior", "role": "backend"})
    assert r.status_code == 200 and r.json()["question"].endswith(("?", "."))


def test_analytical_random_questions_are_puzzles_without_the_solution():
    import random as rnd
    from app.engine.practice_questions import random_question
    for i in range(30):
        q = random_question("mid", role="analytical", rng=rnd.Random(i))
        if q["role"] != "analytical":
            continue
        assert "Think about" not in q["question"]  # the hint (solution) is never shown
        assert q["question"].endswith(("out loud.", "step by step.", "three steps."))


def test_report_prompt_v2_demands_the_real_answer():
    text = b.PROMPT.read_text(encoding="utf-8")
    assert "state the CORRECT answer" in text and "double-check any arithmetic" in text
