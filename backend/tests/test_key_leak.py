"""Key-leak test (TRD §10.1): force every kind of failure and check that the
secret strings appear in NO log output and NO response body."""

import io
import json
import logging
import wave

import httpx
import pytest

PATTERN_GROQ = "gsk_TESTSECRET1234567890"
PATTERN_GOOGLE = "AIzaTESTSECRET1234567890"
PLAIN = "plainsecretvalue987654"  # no known prefix (like Google's newer keys)
SECRETS = [PATTERN_GROQ, PATTERN_GOOGLE, PLAIN]

STATE = {"role": "backend", "level": "junior", "length_min": 5, "elapsed_s": 10,
         "difficulty": 2, "topics_used": ["rest_design"], "current_topic": "rest_design"}


def wav_bytes() -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000)
        w.writeframes(b"\x00\x00" * 1600)
    return buf.getvalue()


def all_headers(fallback_key: str) -> dict:
    return {
        "X-STT-Provider": "groq", "X-STT-Key": PATTERN_GROQ,
        "X-Live-LLM-Provider": "groq", "X-Live-LLM-Key": PATTERN_GROQ,
        "X-Live-LLM-Fallback-Provider": "gemini", "X-Live-LLM-Fallback-Key": fallback_key,
        "X-Report-LLM-Provider": "gemini", "X-Report-LLM-Key": fallback_key,
    }


def assert_no_secrets(text: str):
    for s in SECRETS:
        assert s not in text, f"secret leaked: {s[:8]}..."


@pytest.mark.parametrize("gemini_key", [PATTERN_GOOGLE, PLAIN])
def test_no_leak_when_provider_rejects_key(make_client, caplog, gemini_key):
    caplog.set_level(logging.DEBUG)
    client, _ = make_client(lambda req: httpx.Response(401, json={"error": "bad key " + gemini_key}))
    r = client.post("/v1/keys/verify", headers=all_headers(gemini_key))
    assert r.status_code == 200
    assert_no_secrets(r.text)
    assert_no_secrets(caplog.text)


@pytest.mark.parametrize("gemini_key", [PATTERN_GOOGLE, PLAIN])
def test_no_leak_on_unhandled_exception_with_key_in_message(make_client, caplog, gemini_key):
    """Worst case: an exception whose message contains the key itself."""
    caplog.set_level(logging.DEBUG)

    def handler(request: httpx.Request) -> httpx.Response:
        raise RuntimeError(f"boom {dict(request.headers)}")

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers=all_headers(gemini_key))
    assert r.status_code == 500
    assert r.json()["error"]["code"] == "INTERNAL"
    assert_no_secrets(r.text)
    assert "Traceback" not in r.text
    assert "Unhandled error" in caplog.text and "RuntimeError" in caplog.text
    assert_no_secrets(caplog.text)


@pytest.mark.parametrize("gemini_key", [PATTERN_GOOGLE, PLAIN])
def test_no_leak_in_interview_turn_failures(make_client, caplog, gemini_key):
    """Turn with STT ok, live LLM failing, fallback crashing with the key in the message."""
    caplog.set_level(logging.DEBUG)

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.path.endswith("/audio/transcriptions"):
            return httpx.Response(200, json={"text": "I would add an index on user id", "words": [],
                                             "segments": [], "duration": 2.0})
        if request.url.host == "api.groq.com":
            return httpx.Response(429, json={"error": PATTERN_GROQ})
        raise RuntimeError(f"gemini exploded {dict(request.headers)}")

    client, _ = make_client(handler)
    r = client.post("/v1/interview/turn", headers=all_headers(gemini_key),
                    data={"state": json.dumps(STATE)},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 500
    assert_no_secrets(r.text)
    assert_no_secrets(caplog.text)


def test_no_leak_on_404_and_validation(make_client, caplog):
    caplog.set_level(logging.DEBUG)
    client, _ = make_client(lambda req: httpx.Response(200, json={}))
    h = all_headers(PLAIN)
    for method, path in (("get", "/v1/nope"), ("get", "/v1/keys/verify"),
                         ("post", "/v1/interview/turn"), ("post", "/v1/interview/start")):
        r = getattr(client, method)(path, headers=h)
        assert_no_secrets(r.text)
    r = client.post("/v1/interview/turn", headers=h, data={"state": "{not json"})
    assert r.status_code == 422
    assert_no_secrets(r.text)
    assert_no_secrets(caplog.text)
