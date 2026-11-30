"""Build providers from (provider, key) header pairs + config. One place to add providers."""

from __future__ import annotations

import httpx

from app.api.deps import Creds
from app.core.config import Settings
from app.providers.fallback import FallbackLlm
from app.providers.gemini_llm import GeminiLlm
from app.providers.groq_llm import GroqLlm
from app.providers.groq_stt import GroqWhisperStt


def build_stt(c: Creds, client: httpx.AsyncClient, s: Settings):
    if c.provider == "groq":
        return GroqWhisperStt(c.key, client, s)
    raise ValueError(c.provider)  # unreachable: deps.SUPPORTED already validated it


def _groq(c: Creds, client, s: Settings, speed: str, timeout_s: float | None = None) -> GroqLlm:
    """User setting "Interviewer" → Groq model + reasoning effort + timeout, all from config."""
    if speed == "fast":
        model, effort, t = s.live_llm_model_fast, s.live_llm_fast_reasoning_effort, s.live_llm_timeout_s
    elif speed == "deep":
        model, effort, t = s.live_llm_model, s.live_llm_deep_reasoning_effort, s.live_llm_deep_timeout_s
    else:  # thorough (default)
        model, effort, t = s.live_llm_model, s.live_llm_reasoning_effort, s.live_llm_timeout_s
    return GroqLlm(c.key, client, s.groq_base_url, model, c.capability, timeout_s or t,
                   reasoning_effort=effort)


def _gemini(c: Creds, client, s: Settings, speed: str, timeout_s: float | None = None) -> GeminiLlm:
    if speed == "deep_gemini":
        model, level, t = (s.live_llm_deep_gemini_model, s.live_llm_deep_gemini_thinking_level,
                           s.live_llm_deep_gemini_timeout_s)
    else:  # Flash-Lite: the usual backup interviewer
        model, level, t = (s.live_llm_fallback_model, s.live_llm_fallback_thinking_level,
                           s.live_llm_fallback_timeout_s)
    return GeminiLlm(c.key, client, s.gemini_base_url, model, c.capability, timeout_s or t,
                     thinking_level=level)


def _build_llm(c: Creds, client, s: Settings, speed: str, timeout_s: float | None = None):
    if c.provider == "groq":
        return _groq(c, client, s, speed, timeout_s)
    if c.provider == "gemini":
        return _gemini(c, client, s, speed, timeout_s)
    raise ValueError(c.provider)


def build_live_llm(primary: Creds, fallback: Creds | None, client: httpx.AsyncClient,
                   s: Settings, speed: str = "thorough") -> FallbackLlm:
    """Primary = the model the user picked; fallback = a fast, reliable backup:
    Gemini Flash-Lite for the Groq modes, Groq Thorough for "Deep Gemini"."""
    p = _build_llm(primary, client, s, speed)
    f = None
    if fallback is not None:
        f = _build_llm(fallback, client, s, "thorough", timeout_s=s.live_llm_fallback_timeout_s)
    return FallbackLlm(p, f)


def build_report_llm(primary: Creds, fallback: Creds | None, client: httpx.AsyncClient,
                     s: Settings) -> FallbackLlm:
    """Report: Gemini 3.5 Flash-Lite, backup Groq gpt-oss-120b (week-3 decision)."""
    p = GeminiLlm(primary.key, client, s.gemini_base_url, s.report_llm_model, primary.capability,
                  s.report_llm_timeout_s, thinking_level=s.report_llm_thinking_level)
    f = None
    if fallback is not None:
        f = GroqLlm(fallback.key, client, s.groq_base_url, s.report_llm_fallback_model,
                    fallback.capability, s.report_llm_fallback_timeout_s,
                    reasoning_effort=s.report_llm_fallback_reasoning_effort)
    return FallbackLlm(p, f)


def build_verifier(c: Creds, client: httpx.AsyncClient, s: Settings):
    """Something with .verify() for /v1/keys/verify."""
    if c.capability == "stt":
        return build_stt(c, client, s)
    return _build_llm(c, client, s, "thorough", timeout_s=s.provider_timeout_s)


def build_tts(c: Creds, client: httpx.AsyncClient, s: Settings):
    """Premium interviewer voice: streamed Gemini TTS (week 4)."""
    from app.providers.gemini_tts import GeminiTts

    return GeminiTts(c.key, client, s.gemini_base_url, s.tts_model, s.tts_timeout_s, s.tts_style)
