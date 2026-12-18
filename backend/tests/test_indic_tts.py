"""Free Indian voice: streaming format, Gemini -> Indian fallback, keyless use.
The real model is replaced by a fake, so tests never download anything."""

import base64
import json

import numpy as np
import pytest

from app.providers import indic_tts
from app.providers.indic_tts import fallback_voice, is_indic, split_sentences

from .test_interview_api import TTS_HEADERS, tts_handler


class FakeModel:
    def __init__(self):
        self.calls = []

    def synthesize(self, text, voice):
        self.calls.append((text, voice))
        return np.full(2400, 0.5, dtype=np.float32)  # 0.1 s


@pytest.fixture
def fake_model(monkeypatch):
    m = FakeModel()
    monkeypatch.setattr(indic_tts, "load_model", lambda settings: m)
    return m


def _lines(r):
    return [json.loads(x) for x in r.text.splitlines()]


def test_helpers():
    assert is_indic("indic-female") and not is_indic("en-in-advisor-6")
    assert fallback_voice("Male") == "indic-male" and fallback_voice("Female") == "indic-female"
    assert split_sentences("Good. Now, what is a cache? Explain!") == ["Good.", "Now, what is a cache?", "Explain!"]


def test_indian_voice_needs_no_key_and_streams_per_sentence(make_client, fake_model):
    client, seen = make_client(tts_handler())
    r = client.post("/v1/interview/say", json={"voice": "indic-male", "text": "Good. What is a cache?"})
    lines = _lines(r)
    assert lines[0]["audio"]["sample_rate"] == 24000 and lines[-1] == {"end": True}
    pcm = [base64.b64decode(x["pcm"]) for x in lines if "pcm" in x]
    assert len(pcm) == 3  # sentence, pause, sentence
    assert np.frombuffer(pcm[0], "<i2")[0] == 16383  # 0.5 -> 16-bit
    assert fake_model.calls == [("Good.", "male"), ("What is a cache?", "male")]
    assert not seen  # no provider call at all


def test_rag_is_read_as_a_word_but_shown_in_capitals(make_client, fake_model):
    client, _ = make_client(tts_handler())
    r = client.post("/v1/interview/say", json={"voice": "indic-male", "text": "What is RAG? Use storage."})
    assert _lines(r)[0]["message"] == "What is RAG? Use storage."
    assert [c[0] for c in fake_model.calls] == ["What is rag?", "Use storage."]


def test_gemini_voice_still_needs_the_key(make_client, fake_model):
    client, _ = make_client(tts_handler())
    r = client.post("/v1/interview/say", json={"voice": "en-in-advisor-6", "text": "Hi"})
    assert r.status_code == 401 and r.json()["error"]["code"] == "TTS_KEY_MISSING"


def test_gemini_fails_then_the_indian_voice_says_the_line(make_client, fake_model):
    client, _ = make_client(tts_handler(tts_status=429))
    r = client.post("/v1/interview/say", headers=TTS_HEADERS,
                    json={"voice": "en-in-advisor-6", "text": "Hi there.", "fallback": "indic-female"})
    lines = _lines(r)
    assert lines[1]["voice_fallback"] == {"code": "TTS_RATE_LIMITED", "voice": "indic-female"}
    assert any("pcm" in x for x in lines) and lines[-1] == {"end": True}
    assert fake_model.calls == [("Hi there.", "female")]


def test_no_fallback_given_means_tts_error_as_before(make_client, fake_model):
    client, _ = make_client(tts_handler(tts_status=429))
    r = client.post("/v1/interview/say", headers=TTS_HEADERS,
                    json={"voice": "en-in-advisor-6", "text": "Hi there."})
    assert _lines(r)[-1]["tts_error"]["code"] == "TTS_RATE_LIMITED"
    assert fake_model.calls == []


def test_indian_voice_broken_gives_tts_error(make_client, monkeypatch):
    def boom(settings):
        raise OSError("no network")

    monkeypatch.setattr(indic_tts, "load_model", boom)
    client, _ = make_client(tts_handler())
    r = client.post("/v1/interview/say", json={"voice": "indic-female", "text": "Hi."})
    assert _lines(r)[-1]["tts_error"]["code"] == "PROVIDER_UNAVAILABLE"  # phone voice takes over
