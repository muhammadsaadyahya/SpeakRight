"""Key-leak test (TRD §10.1): force every kind of failure and check that the
secret strings appear in NO log output and NO response body."""

import logging

import httpx
import pytest

PATTERN_GROQ = "gsk_TESTSECRET1234567890"
PATTERN_GOOGLE = "AIzaTESTSECRET1234567890"
PLAIN = "plainsecretvalue987654"  # doesn't look like a key: only exact-match redaction catches it
SECRETS = [PATTERN_GROQ, PATTERN_GOOGLE, PLAIN]


def assert_no_secrets(text: str):
    for s in SECRETS:
        assert s not in text, f"secret leaked: {s[:8]}..."


@pytest.mark.parametrize("llm_key", [PATTERN_GOOGLE, PLAIN])
def test_no_leak_when_provider_rejects_key(make_client, caplog, llm_key):
    caplog.set_level(logging.DEBUG)
    client, _ = make_client(lambda req: httpx.Response(401, json={"error": "bad key " + llm_key}))
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": PATTERN_GROQ, "X-LLM-Key": llm_key})
    assert r.status_code == 200
    assert_no_secrets(r.text)
    assert_no_secrets(caplog.text)


@pytest.mark.parametrize("llm_key", [PATTERN_GOOGLE, PLAIN])
def test_no_leak_on_unhandled_exception_with_key_in_message(make_client, caplog, llm_key):
    """Worst case: an exception whose message contains the key itself."""
    caplog.set_level(logging.DEBUG)

    def handler(request: httpx.Request) -> httpx.Response:
        raise RuntimeError(f"boom {dict(request.headers)}")

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": PATTERN_GROQ, "X-LLM-Key": llm_key})
    assert r.status_code == 500
    assert r.json()["error"]["code"] == "INTERNAL"
    assert_no_secrets(r.text)
    assert "Traceback" not in r.text
    assert "Unhandled error" in caplog.text  # the error WAS logged...
    assert "RuntimeError" in caplog.text  # ...with its traceback...
    assert_no_secrets(caplog.text)  # ...but redacted


def test_no_leak_on_404_and_validation(make_client, caplog):
    caplog.set_level(logging.DEBUG)
    client, _ = make_client(lambda req: httpx.Response(200, json={}))
    for path in ("/v1/nope", "/v1/keys/verify"):
        r = client.get(path, headers={"X-STT-Key": PATTERN_GROQ, "X-LLM-Key": PLAIN})
        assert_no_secrets(r.text)
    assert_no_secrets(caplog.text)
