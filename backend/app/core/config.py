"""Settings, read from environment variables or a local .env file."""
from functools import lru_cache
from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    # Ollama and the model.
    ollama_url: str = "http://localhost:11434"
    ollama_model: str = "Supa-AI/gemma2-9b-cpt-sahabatai-v1-instruct:q4_k_m"
    raw_mode: Literal["auto", "on", "off"] = "auto"
    request_timeout_s: float = 45.0
    keep_alive: str = "30m"
    num_ctx: int = 8192

    # Contract.
    prompt_version: str = "v3"
    schema_version: int = 1

    # Input limits.
    max_lines: int = 80
    max_chars: int = 12_000

    # Privacy and access.
    log_requests: bool = False
    log_dir: str = "logs"
    api_token: str | None = None


@lru_cache
def get_settings() -> Settings:
    return Settings()
