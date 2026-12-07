import httpx
import pytest

from app.core.errors import ProviderAuthError, ProviderBadResponseError, ProviderUnavailableError
from app.providers.groq_stt import FILLER_PROMPT, GroqWhisperStt

VERBOSE = {
    "text": " Um, I added an index.",
    "duration": 1.6,
    "segments": [{"text": " Um, I added an index.", "start": 0.0, "end": 1.6}],
    "words": [
        {"word": "Um", "start": 0.0, "end": 0.3},
        {"word": "I", "start": 0.6, "end": 0.7},
        {"word": "added", "start": 0.7, "end": 1.0},
        {"word": "an", "start": 1.0, "end": 1.1},
        {"word": "index", "start": 1.1, "end": 1.5},
    ],
}


@pytest.mark.anyio
async def test_transcribe_request_and_parse(settings):
    seen: list[httpx.Request] = []

    def handler(request):
        seen.append(request)
        return httpx.Response(200, json=VERBOSE)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        stt = GroqWhisperStt("gsk_k", client, settings)
        t = await stt.transcribe(b"RIFF....", "audio/wav")

    assert t.text == "Um, I added an index."
    assert [w.text for w in t.words] == ["Um", "I", "added", "an", "index"]
    assert t.words[0].end == 0.3 and t.duration_s == 1.6
    body = seen[0].content.decode("latin-1")
    assert seen[0].url.path.endswith("/audio/transcriptions")
    assert "whisper-large-v3-turbo" in body
    assert "verbose_json" in body
    assert body.count('name="timestamp_granularities[]"') == 2  # word + segment
    assert FILLER_PROMPT in body  # filler prompt sent by default


@pytest.mark.anyio
async def test_transcribe_401_raises_auth_error(settings):
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda r: httpx.Response(401, json={}))
    ) as client:
        with pytest.raises(ProviderAuthError):
            await GroqWhisperStt("bad", client, settings).transcribe(b"x", "audio/wav")


@pytest.mark.anyio
async def test_bad_response_shape(settings):
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda r: httpx.Response(200, json={"words": [{"x": 1}]}))
    ) as client:
        with pytest.raises(ProviderBadResponseError):
            await GroqWhisperStt("k", client, settings).transcribe(b"x", "audio/wav")


@pytest.mark.anyio
async def test_retries_once_when_groq_is_unavailable(settings):
    calls = []

    def handler(request):
        calls.append(request)
        if len(calls) == 1:
            raise httpx.ReadTimeout("slow", request=request)
        return httpx.Response(200, json=VERBOSE)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        t = await GroqWhisperStt("k", client, settings).transcribe(b"x", "audio/wav")
    assert len(calls) == 2 and t.text == "Um, I added an index."


@pytest.mark.anyio
async def test_gives_up_after_the_retry(settings):
    calls = []

    def handler(request):
        calls.append(request)
        return httpx.Response(503, json={})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        with pytest.raises(ProviderUnavailableError):
            await GroqWhisperStt("k", client, settings).transcribe(b"x", "audio/wav")
    assert len(calls) == 2


@pytest.mark.anyio
async def test_no_retry_for_a_bad_key(settings):
    calls = []

    def handler(request):
        calls.append(request)
        return httpx.Response(401, json={})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        with pytest.raises(ProviderAuthError):
            await GroqWhisperStt("k", client, settings).transcribe(b"x", "audio/wav")
    assert len(calls) == 1


def test_timeout_grows_with_the_answer(settings):
    stt = GroqWhisperStt("k", None, settings)
    assert stt.timeout_for(0) == 15.0
    assert stt.timeout_for(5_760_000) == pytest.approx(43.8)  # 3-min WAV
