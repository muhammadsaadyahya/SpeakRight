"""App configuration, read from backend/.env (TRD §2.1).

Why pydantic-settings: values are typed and validated at startup, so a typo
like PROVIDER_TIMEOUT_S=abc fails immediately with a clear error instead of
breaking a request later. Dev keys are SecretStr, so printing the settings
object shows '**********' instead of the key.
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

    app_version: str = "0.1.0"
    log_level: str = "INFO"

    groq_base_url: str = "https://api.groq.com/openai/v1"
    groq_stt_model: str = "whisper-large-v3-turbo"
    gemini_base_url: str = "https://generativelanguage.googleapis.com/v1beta"
    gemini_fast_model: str = ""
    gemini_smart_model: str = ""

    provider_timeout_s: float = 8.0
    max_audio_bytes: int = 10 * 1024 * 1024

    # Dev-only keys for scripts/. API endpoints never read these.
    dev_groq_api_key: SecretStr | None = None
    dev_gemini_api_key: SecretStr | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
