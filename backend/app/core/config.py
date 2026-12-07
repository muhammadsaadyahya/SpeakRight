"""App configuration, read from backend/.env (TRD §2.1).

Why pydantic-settings: values are typed and validated at startup, so a typo
like PROVIDER_TIMEOUT_S=abc fails immediately with a clear error instead of
breaking a request later. Dev keys are SecretStr, so printing the settings
object shows '**********' instead of the key.

Model IDs live here, not in code: providers rename models often (TRD O6).
"""

from functools import lru_cache
from pathlib import Path

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env", env_file_encoding="utf-8", extra="ignore"
    )

    app_version: str = "0.2.0"
    log_level: str = "INFO"

    groq_base_url: str = "https://api.groq.com/openai/v1"
    gemini_base_url: str = "https://generativelanguage.googleapis.com/v1beta"

    # Speech-to-text (Groq)
    groq_stt_model: str = "whisper-large-v3-turbo"

    # Live interviewer (week 2 decision): Groq gpt-oss-120b, reasoning LOW,
    # with Gemini Flash-Lite as automatic fallback. Measured ~0.5-0.8 s vs
    # Gemini's 0.7-3.7 s on the free tier.
    # User setting "Interviewer: Thorough / Fast" picks one of these (default Thorough).
    live_llm_model: str = "openai/gpt-oss-120b"  # Thorough
    live_llm_reasoning_effort: str = "low"
    live_llm_model_fast: str = "qwen/qwen3.8-27b"  # Fast
    live_llm_fast_reasoning_effort: str = "none"
    # "Deep" (owner request, week 2): same Groq model, thinking hard. ~2-5 s per reply.
    live_llm_deep_reasoning_effort: str = "high"
    live_llm_deep_timeout_s: float = 20.0
    # "Deep Gemini": big Google model, thinking high. Often overloaded on free keys
    # (0/10 successes in a week-2 test), so its backup is Groq Thorough, not another Gemini.
    live_llm_deep_gemini_model: str = "gemini-3.8-flash"
    live_llm_deep_gemini_thinking_level: str = "high"
    live_llm_deep_gemini_timeout_s: float = 30.0
    live_llm_timeout_s: float = 3.0  # give up on the primary fast, use the fallback
    live_llm_fallback_model: str = "gemini-3.5-flash-lite"
    live_llm_fallback_thinking_level: str = "minimal"
    live_llm_fallback_timeout_s: float = 6.0

    # Report (week-3 decision): Gemini 3.5 Flash-Lite (3/3 reliable, 2.8 s in a benchmark;
    # bigger Gemini models failed or timed out on the free tier), Groq gpt-oss-120b as backup.
    report_llm_model: str = "gemini-3.5-flash-lite"
    # Premium interviewer voice (week 4): streamed Gemini TTS, ~0.8 s to first sound.
    # Free keys get only 10 requests/day per model, so it needs a key with billing.
    tts_model: str = "gemini-3.8-flash-lite-tts"
    tts_style: str = "warm, professional and friendly, natural intonation, moderate pace"
    tts_timeout_s: float = 15.0
    report_llm_thinking_level: str = "low"
    report_llm_timeout_s: float = 45.0
    report_llm_fallback_model: str = "openai/gpt-oss-120b"
    report_llm_fallback_reasoning_effort: str = "medium"
    report_llm_fallback_timeout_s: float = 60.0

    provider_timeout_s: float = 8.0
    # Free Indian voice on our server (owner 2026-12-03, app/providers/indic_tts.py).
    indic_tts_dir: Path = BACKEND_DIR / ".cache" / "indic_tts"  # ~90 MB, git-ignored
    indic_tts_threads: int = 2  # CPU threads per line (the dev laptop has 2 cores)
    indic_tts_preload: bool = True  # download + load in the background at startup
    # Transcription (owner incident 2026-11-26): a flat 8 s failed on long answers, since
    # the laptop must upload the whole WAV to Groq first (~32 KB per second of speech).
    # Wait 15 s + 5 s per MB instead (45 s answer ~1.4 MB -> ~22 s; 3 min ~5.8 MB -> ~44 s).
    stt_timeout_s: float = 15.0
    stt_timeout_per_mb_s: float = 5.0
    max_audio_bytes: int = 10 * 1024 * 1024

    # Dev-only keys for scripts/. API endpoints never read these.
    dev_groq_api_key: SecretStr | None = None
    dev_gemini_api_key: SecretStr | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
