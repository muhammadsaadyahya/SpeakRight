"""Gemini text-to-speech, streamed (premium interviewer voice, week 4).

Measured 2026-11-27 from the dev laptop with gemini-3.8-flash-lite-tts: first audio
after ~0.7-0.9 s, a 10 s sentence fully generated in ~2.3 s, read word for word.

How Google wants it prompted (their TTS guide): the `text` part is read VERBATIM; the
delivery goes in `speechMetadata.style` (short); accent comes from the VOICE, not the
style, so we use Google's Indian English library voices (ids like "en-in-advisor-6").

Output while streaming: raw PCM, 16-bit little-endian, mono, 24 kHz, in base64 chunks.
Free keys: 10 requests/day per model, then HTTP 429 -> the app falls back to the phone's
own voice. Errors use our provider error types; keys and bodies are never logged.
"""

from __future__ import annotations

import base64
import json
from collections.abc import AsyncIterator

import httpx

from app.core.errors import ProviderBadResponseError
from app.providers.http_errors import network_errors, raise_for_provider_status

SAMPLE_RATE = 24000


class GeminiTts:
    name = "gemini"
    capability = "tts"

    def __init__(self, key: str, client: httpx.AsyncClient, base_url: str, model: str,
                 timeout_s: float, style: str):
        self._key, self._client, self._base = key, client, base_url
        self.model, self._timeout, self._style = model, timeout_s, style

    async def stream(self, text: str, voice: str) -> AsyncIterator[bytes]:
        """Yields PCM chunks as Google produces them."""
        body = {
            "contents": [{"parts": [{"text": text, "speechMetadata": {"style": self._style}}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {"voiceConfig": {"voice": voice}},
            },
        }
        async with network_errors(self.name, "tts"):
            async with self._client.stream(
                "POST", f"{self._base}/models/{self.model}:streamGenerateContent",
                params={"alt": "sse"}, headers={"x-goog-api-key": self._key}, json=body,
                timeout=self._timeout,
            ) as resp:
                if resp.status_code >= 400:
                    await resp.aread()
                    raise_for_provider_status(resp, self.name, "tts")
                async for line in resp.aiter_lines():
                    if not line.startswith("data:"):
                        continue
                    try:
                        parts = json.loads(line[5:])["candidates"][0].get("content", {}).get("parts", [])
                        for p in parts:
                            if "inlineData" in p:
                                yield base64.b64decode(p["inlineData"]["data"])
                    except (ValueError, KeyError, IndexError):
                        raise ProviderBadResponseError(self.name, "tts", "unexpected stream") from None
