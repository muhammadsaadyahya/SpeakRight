import httpx

from tests.conftest import GEMINI_KEY, GROQ_KEY, key_headers, ok_handler

ALL = ("stt", "live_llm", "live_llm_fallback", "report_llm")


def test_all_four_capabilities_valid(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers=key_headers(*ALL))
    assert r.status_code == 200
    body = r.json()
    assert set(body) == set(ALL)
    assert all(v["ok"] for v in body.values())
    assert body["stt"]["provider"] == "groq" and body["report_llm"]["provider"] == "gemini"
    assert len(seen) == 4


def test_keys_travel_in_headers_never_in_urls(make_client):
    client, seen = make_client(ok_handler)
    client.post("/v1/keys/verify", headers=key_headers("stt", "report_llm"))
    groq = next(r for r in seen if r.url.host == "api.groq.com")
    gemini = next(r for r in seen if r.url.host == "generativelanguage.googleapis.com")
    assert groq.headers["authorization"] == f"Bearer {GROQ_KEY}"
    assert gemini.headers["x-goog-api-key"] == GEMINI_KEY
    for req in seen:
        assert GROQ_KEY not in str(req.url) and GEMINI_KEY not in str(req.url)
        assert "key=" not in str(req.url)


def test_only_sent_capabilities_are_checked(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers=key_headers("stt"))
    assert list(r.json()) == ["stt"]
    assert len(seen) == 1


def test_no_keys_is_validation_error(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify")
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "VALIDATION_ERROR"
    assert seen == []


def test_unsupported_provider_rejected(make_client):
    client, seen = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers={"X-Report-LLM-Provider": "groq",
                                                 "X-Report-LLM-Key": GROQ_KEY})
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "UNSUPPORTED_PROVIDER"
    assert seen == []


def test_missing_provider_header_rejected(make_client):
    client, _ = make_client(ok_handler)
    r = client.post("/v1/keys/verify", headers={"X-STT-Key": GROQ_KEY})
    assert r.json()["error"]["code"] == "UNSUPPORTED_PROVIDER"


def test_invalid_and_rate_limited(make_client):
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return httpx.Response(401, json={"error": {"message": "Invalid API Key"}})
        return httpx.Response(429, headers={"retry-after": "12"}, json={})

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers=key_headers("stt", "live_llm", "report_llm"))
    body = r.json()
    assert body["stt"]["code"] == "STT_KEY_INVALID"
    assert body["live_llm"]["code"] == "LIVE_LLM_KEY_INVALID"
    assert body["live_llm"]["message"] == "Groq rejected the live interviewer key."
    assert body["report_llm"]["code"] == "REPORT_LLM_RATE_LIMITED"


def test_gemini_bad_key_400_is_key_invalid(make_client):
    """Real Google behaviour: a bad key is HTTP 400 + reason API_KEY_INVALID."""
    google_body = {"error": {"code": 400, "status": "INVALID_ARGUMENT",
                             "details": [{"reason": "API_KEY_INVALID"}]}}
    client, _ = make_client(lambda req: httpx.Response(400, json=google_body))
    r = client.post("/v1/keys/verify", headers=key_headers("live_llm_fallback"))
    assert r.json()["live_llm_fallback"]["code"] == "LIVE_LLM_FALLBACK_KEY_INVALID"


def test_gemini_other_400_is_not_key_invalid(make_client):
    client, _ = make_client(lambda req: httpx.Response(400, json={"error": {"details": []}}))
    r = client.post("/v1/keys/verify", headers=key_headers("report_llm"))
    assert r.json()["report_llm"]["code"] == "PROVIDER_UNAVAILABLE"


def test_provider_down_is_unavailable(make_client):
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("connection refused")

    client, _ = make_client(handler)
    r = client.post("/v1/keys/verify", headers=key_headers("stt"))
    assert r.json()["stt"]["code"] == "PROVIDER_UNAVAILABLE"
