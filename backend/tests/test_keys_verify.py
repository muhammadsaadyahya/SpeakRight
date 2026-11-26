import httpx

from tests.conftest import ok_handler

GROQ_KEY = "gsk_unitTestKey1234567890"
GEMINI_KEY = "AIzaUnitTestKey1234567890"


def test_both_keys_valid(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY, "X-LLM-Key": GEMINI_KEY})
    assert r.status_code == 200
    assert r.json() == {"stt": {"ok": True, "code": None, "message": None},
                        "llm": {"ok": True, "code": None, "message": None}}
    assert len(seen) == 2


def test_keys_travel_in_headers_never_in_urls(make_client):
    client, seen = make_client(ok_handler)
    client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY, "X-LLM-Key": GEMINI_KEY})
    groq = next(r for r in seen if r.url.host == "api.groq.com")
    gemini = next(r for r in seen if r.url.host == "generativelanguage.googleapis.com")
    assert groq.headers["authorization"] == f"Bearer {GROQ_KEY}"
    assert gemini.headers["x-goog-api-key"] == GEMINI_KEY
    for req in seen:
        assert GROQ_KEY not in str(req.url) and GEMINI_KEY not in str(req.url)
        assert "key=" not in str(req.url)


def test_only_stt_key(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY})
    assert r.json()["stt"]["ok"] is True
    assert r.json()["llm"] is None
    assert len(seen) == 1


def test_no_keys_is_validation_error(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify")
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "VALIDATION_ERROR"
    assert seen == []


def test_invalid_and_rate_limited(make_client):
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return httpx.Response(401, json={"error": {"message": "Invalid API Key"}})
        return httpx.Response(429, headers={"retry-after": "12"}, json={})

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY, "X-LLM-Key": GEMINI_KEY})
    body = r.json()
    assert r.status_code == 200
    assert body["stt"] == {"ok": False, "code": "STT_KEY_INVALID", "message": "Groq rejected the key."}
    assert body["llm"]["ok"] is False and body["llm"]["code"] == "LLM_RATE_LIMITED"


def test_gemini_bad_key_400_is_key_invalid(make_client):
    """Real Google behaviour: a bad key is HTTP 400 + reason API_KEY_INVALID."""
    google_body = {"error": {"code": 400, "status": "INVALID_ARGUMENT",
                             "details": [{"reason": "API_KEY_INVALID"}]}}
    client, _ = make_client(lambda req: httpx.Response(400, json=google_body))
    r = client.post("/v1/keys/verify", headers={"X-LLM-Key": GEMINI_KEY})
    assert r.json()["llm"] == {"ok": False, "code": "LLM_KEY_INVALID", "message": "Gemini rejected the key."}


def test_gemini_other_400_is_not_key_invalid(make_client):
    client, _ = make_client(lambda req: httpx.Response(400, json={"error": {"details": []}}))
    r = client.post("/v1/keys/verify", headers={"X-LLM-Key": GEMINI_KEY})
    assert r.json()["llm"]["code"] == "PROVIDER_UNAVAILABLE"


def test_provider_down_is_unavailable(make_client):
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("connection refused")

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY})
    assert r.json()["stt"]["code"] == "PROVIDER_UNAVAILABLE"
