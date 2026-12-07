"""Interview endpoints with MockTransport playing Groq + Gemini."""

import io
import json
import wave

import httpx

from tests.conftest import key_headers

STATE = {"role": "backend", "level": "junior", "length_min": 15, "elapsed_s": 60,
         "difficulty": 2, "topics_used": ["rest_design"], "current_topic": "rest_design"}
TURN_JSON = {"answered_the_question": True, "assessment": "vague", "unclear_term": "", "action": "follow_up",
             "message": "What status code would you return there?", "question_type": "technical"}


def wav_bytes() -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000)
        w.writeframes(b"\x00\x00" * 1600)
    return buf.getvalue()


def groq_chat(content: dict) -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(content)}}]})


def gemini_reply(content: dict) -> httpx.Response:
    return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": json.dumps(content)}]}}]})


def stt_reply(text="I would return the user as JSON") -> httpx.Response:
    words = [{"word": w, "start": i * 0.3, "end": i * 0.3 + 0.25} for i, w in enumerate(text.split())]
    return httpx.Response(200, json={"text": text, "words": words,
                                     "segments": [{"text": text, "start": 0, "end": 2}], "duration": 2.0})


def provider_handler(groq_status=200, gemini_ok=True):
    def handler(req: httpx.Request) -> httpx.Response:
        if req.url.path.endswith("/audio/transcriptions"):
            return stt_reply()
        if req.url.host == "api.groq.com":
            return groq_chat(TURN_JSON) if groq_status == 200 else httpx.Response(groq_status, json={})
        return gemini_reply(TURN_JSON) if gemini_ok else httpx.Response(503, json={})
    return handler


def post_turn(client, headers, state=STATE, audio=True, no_answer=False):
    files = {"audio": ("a.wav", wav_bytes(), "audio/wav")} if audio else None
    return client.post("/v1/interview/turn", headers=headers,
                       data={"state": json.dumps(state), "no_answer": str(no_answer).lower()},
                       files=files)


def test_start_returns_first_question(make_client):
    opening = {"message": "Hi, I'm your interviewer today. What makes an API RESTful?",
               "question_type": "technical"}
    client, seen = make_client(lambda req: groq_chat(opening))
    r = client.post("/v1/interview/start", headers=key_headers("live_llm"),
                    json={"role": "backend", "level": "junior", "length_min": 15})
    assert r.status_code == 200
    body = r.json()
    assert body["message"].startswith("Hi")
    assert body["state"]["topics_used"] == body["state"]["topic_order"][:1]
    assert len(body["state"]["topic_order"]) == 13  # junior backend topics, shuffled
    assert body["llm"] == {"provider": "groq", "used_fallback": False, "warning": None}
    assert "llm;dur=" in r.headers["server-timing"]
    sent = json.loads(seen[0].content)
    assert sent["model"] == "openai/gpt-oss-120b" and sent["reasoning_effort"] == "low"
    assert sent["response_format"]["json_schema"]["strict"] is True


def test_fast_setting_uses_qwen_with_no_reasoning(make_client):
    client, seen = make_client(provider_handler())
    r = client.post("/v1/interview/turn", headers=key_headers("stt", "live_llm"),
                    data={"state": json.dumps(STATE), "live_speed": "fast"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200
    chat = json.loads(next(x for x in seen if x.url.path.endswith("/chat/completions")).content)
    assert chat["model"] == "qwen/qwen3.8-27b" and chat["reasoning_effort"] == "none"
    stt_body = next(x for x in seen if x.url.path.endswith("/audio/transcriptions")).content
    assert b"REST API design: resources, HTTP methods" in stt_body  # topic terms sent to Whisper


def test_deep_uses_gpt_oss_with_high_reasoning(make_client):
    client, seen = make_client(provider_handler())
    r = client.post("/v1/interview/turn", headers=key_headers("stt", "live_llm"),
                    data={"state": json.dumps(STATE), "live_speed": "deep"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200
    chat = json.loads(next(x for x in seen if x.url.path.endswith("/chat/completions")).content)
    assert chat["model"] == "openai/gpt-oss-120b" and chat["reasoning_effort"] == "high"
    assert chat["max_tokens"] >= 3000  # room to think AND answer (560 failed in week 2)


def deep_gemini_headers():
    # "Deep Gemini": primary = Gemini key, backup = Groq key (a different provider)
    return {"X-STT-Provider": "groq", "X-STT-Key": "gsk_unitTestKey1234567890",
            "X-Live-LLM-Provider": "gemini", "X-Live-LLM-Key": "AIzaUnitTestKey1234567890",
            "X-Live-LLM-Fallback-Provider": "groq", "X-Live-LLM-Fallback-Key": "gsk_unitTestKey1234567890"}


def test_deep_gemini_uses_38_flash_with_high_thinking(make_client):
    client, seen = make_client(provider_handler())
    r = client.post("/v1/interview/turn", headers=deep_gemini_headers(),
                    data={"state": json.dumps(STATE), "live_speed": "deep_gemini"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200 and r.json()["llm"]["provider"] == "gemini"
    g = next(x for x in seen if x.url.host.startswith("generativelanguage"))
    assert "gemini-3.8-flash" in g.url.path
    assert json.loads(g.content)["generationConfig"]["thinkingConfig"] == {"thinkingLevel": "high"}


def test_deep_gemini_overloaded_falls_back_to_groq_thorough(make_client):
    client, seen = make_client(provider_handler(gemini_ok=False))  # Gemini 503
    r = client.post("/v1/interview/turn", headers=deep_gemini_headers(),
                    data={"state": json.dumps(STATE), "live_speed": "deep_gemini"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    b = r.json()
    assert r.status_code == 200
    assert b["llm"] == {"provider": "groq", "used_fallback": True, "warning": "PROVIDER_UNAVAILABLE"}
    chat = json.loads(next(x for x in seen if x.url.path.endswith("/chat/completions")).content)
    assert chat["model"] == "openai/gpt-oss-120b" and chat["reasoning_effort"] == "low"  # Thorough


def test_bad_speed_value_rejected(make_client):
    client, _ = make_client(provider_handler())
    r = client.post("/v1/interview/start", headers=key_headers("live_llm"),
                    json={"role": "backend", "level": "junior", "length_min": 15, "live_speed": "turbo"})
    assert r.status_code == 422


def test_start_needs_only_live_key(make_client):
    client, _ = make_client(lambda req: groq_chat({}))
    r = client.post("/v1/interview/start", headers=key_headers("stt"),
                    json={"role": "backend", "level": "junior", "length_min": 15})
    assert r.status_code == 401 and r.json()["error"]["code"] == "LIVE_LLM_KEY_MISSING"


def test_turn_happy_path(make_client):
    client, seen = make_client(provider_handler())
    r = post_turn(client, key_headers("stt", "live_llm", "live_llm_fallback"))
    assert r.status_code == 200, r.text
    b = r.json()
    assert b["transcript"]["text"] == "I would return the user as JSON"
    assert b["action"] == "follow_up" and b["assessment"] == "vague"
    assert b["state"]["followups_on_current"] == 1
    assert b["llm"]["provider"] == "groq" and not b["llm"]["used_fallback"]
    assert set(b["timings_ms"]) == {"stt", "llm", "total"}
    assert not any(r.url.host.startswith("generativelanguage") for r in seen)  # fallback unused


def test_turn_falls_back_to_gemini_when_groq_rate_limited(make_client):
    client, seen = make_client(provider_handler(groq_status=429))
    r = post_turn(client, key_headers("stt", "live_llm", "live_llm_fallback"))
    assert r.status_code == 200
    b = r.json()
    assert b["llm"] == {"provider": "gemini", "used_fallback": True, "warning": "LIVE_LLM_RATE_LIMITED"}
    gemini_call = next(x for x in seen if x.url.host.startswith("generativelanguage"))
    assert "gemini-3.5-flash-lite" in gemini_call.url.path
    sent = json.loads(gemini_call.content)
    assert sent["generationConfig"]["thinkingConfig"] == {"thinkingLevel": "minimal"}


def test_turn_bad_groq_key_falls_back_and_warns(make_client):
    client, _ = make_client(provider_handler(groq_status=401))
    b = post_turn(client, key_headers("stt", "live_llm", "live_llm_fallback")).json()
    assert b["llm"]["used_fallback"] and b["llm"]["warning"] == "LIVE_LLM_KEY_INVALID"


def test_turn_without_fallback_reports_error(make_client):
    client, _ = make_client(provider_handler(groq_status=429))
    r = post_turn(client, key_headers("stt", "live_llm"))
    assert r.status_code == 429 and r.json()["error"]["code"] == "LIVE_LLM_RATE_LIMITED"


def test_both_fail_reports_unavailable(make_client):
    client, _ = make_client(provider_handler(groq_status=503, gemini_ok=False))
    r = post_turn(client, key_headers("stt", "live_llm", "live_llm_fallback"))
    assert r.status_code == 502 and r.json()["error"]["code"] == "PROVIDER_UNAVAILABLE"


def test_no_answer_needs_no_audio_or_stt(make_client):
    client, seen = make_client(provider_handler())
    r = post_turn(client, key_headers("live_llm"), audio=False, no_answer=True)
    assert r.status_code == 200
    assert r.json()["action"] == "reprompt"
    assert seen == []  # no STT, no LLM


def test_turn_requires_stt_key_when_audio_sent(make_client):
    client, _ = make_client(provider_handler())
    r = post_turn(client, key_headers("live_llm"))
    assert r.status_code == 401 and r.json()["error"]["code"] == "STT_KEY_MISSING"


def test_rejects_non_audio_and_ended_and_bad_state(make_client):
    client, _ = make_client(provider_handler())
    h = key_headers("stt", "live_llm")
    r = client.post("/v1/interview/turn", headers=h, data={"state": json.dumps(STATE)},
                    files={"audio": ("a.wav", b"not audio at all, just text....................", "audio/wav")})
    assert r.status_code == 415 and r.json()["error"]["code"] == "UNSUPPORTED_AUDIO"
    r = post_turn(client, h, state={**STATE, "ended": True})
    assert r.status_code == 409
    r = post_turn(client, h, state={**STATE, "role": "astronaut"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "VALIDATION_ERROR"


def test_ogg_accepted(make_client):
    client, seen = make_client(provider_handler())
    ogg = b"OggS" + b"\x00" * 200
    r = client.post("/v1/interview/turn", headers=key_headers("stt", "live_llm"),
                    data={"state": json.dumps(STATE)}, files={"audio": ("a.ogg", ogg, "audio/ogg")})
    assert r.status_code == 200
    stt_call = next(x for x in seen if x.url.path.endswith("/audio/transcriptions"))
    assert b"audio/ogg" in stt_call.content


def test_turn_snaps_word_times_to_phone_vad_regions(make_client):
    client, _ = make_client(provider_handler())
    # fake Whisper words: 0.0-0.25, 0.3-0.55, ...; the phone heard speech from 0.6 s (padded 0.45)
    r = client.post("/v1/interview/turn", headers=key_headers("stt", "live_llm", "live_llm_fallback"),
                    data={"state": json.dumps(STATE), "speech_regions": json.dumps([[600, 3000]])},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200, r.text
    words = r.json()["transcript"]["words"]
    assert words[1]["start"] == 0.45  # clipped to where speech really started (minus padding)
    assert words[0]["start"] == 0.0  # no overlap with speech: left as Whisper put it


def test_turn_ignores_bad_vad_regions(make_client):
    client, _ = make_client(provider_handler())
    r = client.post("/v1/interview/turn", headers=key_headers("stt", "live_llm", "live_llm_fallback"),
                    data={"state": json.dumps(STATE), "speech_regions": "not json"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200 and r.json()["transcript"]["words"][0]["start"] == 0.0


def tts_handler(tts_status=200):
    """Groq does STT + interviewer; Gemini streams two PCM chunks (SSE), or fails."""
    base = provider_handler()

    def handler(req: httpx.Request) -> httpx.Response:
        if req.url.path.endswith(":streamGenerateContent"):
            if tts_status != 200:
                return httpx.Response(tts_status, json={"error": {"message": "quota"}})
            import base64 as b64
            ev = lambda pcm: "data: " + json.dumps({"candidates": [{"content": {"parts": [
                {"inlineData": {"mimeType": "audio/L16;rate=24000", "data": b64.b64encode(pcm).decode()}}]}}]}) + "\r\n\r\n"
            return httpx.Response(200, text=ev(b"\x01\x00" * 4) + ev(b"\x02\x00" * 4),
                                  headers={"content-type": "text/event-stream"})
        return base(req)
    return handler


TTS_HEADERS = {"X-TTS-Provider": "gemini", "X-TTS-Key": "AIzaUnitTestKey1234567890"}


def test_turn_streams_the_gemini_voice_after_the_json(make_client):
    client, seen = make_client(tts_handler())
    r = client.post("/v1/interview/turn",
                    headers={**key_headers("stt", "live_llm", "live_llm_fallback"), **TTS_HEADERS},
                    data={"state": json.dumps(STATE), "tts_voice": "en-in-advisor-6"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    assert r.status_code == 200 and r.headers["content-type"].startswith("application/x-ndjson")
    lines = [json.loads(x) for x in r.text.splitlines()]
    assert lines[0]["message"] and lines[0]["audio"] == {"format": "pcm_s16le", "sample_rate": 24000}
    assert [list(x) for x in lines[1:]] == [["pcm"], ["pcm"], ["end"]]
    g = next(x for x in seen if x.url.path.endswith(":streamGenerateContent"))
    sent = json.loads(g.content)
    assert sent["generationConfig"]["speechConfig"]["voiceConfig"]["voice"] == "en-in-advisor-6"
    assert sent["contents"][0]["parts"][0]["text"] == lines[0]["message"]  # read verbatim
    assert "gemini-3.8-flash-lite-tts" in g.url.path


def test_tts_quota_error_tells_the_phone_to_use_its_own_voice(make_client):
    client, _ = make_client(tts_handler(tts_status=429))
    r = client.post("/v1/interview/turn",
                    headers={**key_headers("stt", "live_llm", "live_llm_fallback"), **TTS_HEADERS},
                    data={"state": json.dumps(STATE), "tts_voice": "en-in-advisor-6"},
                    files={"audio": ("a.wav", wav_bytes(), "audio/wav")})
    lines = [json.loads(x) for x in r.text.splitlines()]
    assert lines[0]["message"]  # the interview goes on
    assert lines[-1]["tts_error"]["code"] == "TTS_RATE_LIMITED"


def test_no_voice_means_plain_json_as_before(make_client):
    client, seen = make_client(tts_handler())
    r = post_turn(client, {**key_headers("stt", "live_llm", "live_llm_fallback"), **TTS_HEADERS})
    assert r.headers["content-type"].startswith("application/json")
    assert not any(x.url.path.endswith(":streamGenerateContent") for x in seen)


def test_voice_preview_streams_audio_and_needs_the_tts_key(make_client):
    client, _ = make_client(tts_handler())
    r = client.post("/v1/interview/voice-preview", headers=TTS_HEADERS,
                    json={"voice": "en-in-advisor-6", "text": "Hi, I'm Ananya."})
    lines = [json.loads(x) for x in r.text.splitlines()]
    assert lines[0]["audio"]["sample_rate"] == 24000 and lines[-1] == {"end": True}
    r = client.post("/v1/interview/voice-preview", json={"voice": "x", "text": "Hi"})
    assert r.status_code == 401 and r.json()["error"]["code"] == "TTS_KEY_MISSING"


def test_say_streams_a_long_question_and_needs_the_tts_key(make_client):
    client, _ = make_client(tts_handler())
    text = "Walk me through how you would design a rate limiter. " * 10  # > 300 chars
    r = client.post("/v1/interview/say", headers=TTS_HEADERS,
                    json={"voice": "en-in-advisor-6", "text": text})
    lines = [json.loads(x) for x in r.text.splitlines()]
    assert lines[0]["message"] == text and lines[-1] == {"end": True}
    r = client.post("/v1/interview/say", json={"voice": "x", "text": "Hi"})
    assert r.status_code == 401 and r.json()["error"]["code"] == "TTS_KEY_MISSING"


def test_turn_accepts_the_phones_own_transcript_without_audio_or_groq_key(make_client):
    client, seen = make_client(provider_handler())
    phone = {"text": "Um, I would add an index.", "duration_s": 2.0,
             "words": [{"text": "Um,", "start": 0.0, "end": 0.3}, {"text": "I", "start": 0.5, "end": 0.6},
                       {"text": "would", "start": 0.6, "end": 0.8}, {"text": "add", "start": 0.8, "end": 1.0},
                       {"text": "an", "start": 1.0, "end": 1.1}, {"text": "index.", "start": 1.1, "end": 1.5}],
             "segments": [{"text": "Um, I would add an index.", "start": 0.0, "end": 1.5}]}
    r = client.post("/v1/interview/turn", headers=key_headers("live_llm", "live_llm_fallback"),
                    data={"state": json.dumps(STATE), "transcript": json.dumps(phone)})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["transcript"]["text"] == "Um, I would add an index."
    assert body["stt_prompt"]  # for the phone's Whisper on the next answer
    assert not any(x.url.path.endswith("/audio/transcriptions") for x in seen)  # Groq not called


def test_a_bad_phone_transcript_is_rejected(make_client):
    client, _ = make_client(provider_handler())
    r = client.post("/v1/interview/turn", headers=key_headers("live_llm", "live_llm_fallback"),
                    data={"state": json.dumps(STATE), "transcript": "{not json"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "VALIDATION_ERROR"
