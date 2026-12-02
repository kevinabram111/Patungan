from typing import Literal

from app.schemas.base import CamelModel


class HealthResponse(CamelModel):
    status: Literal["ok", "degraded"]
    model: str
    model_ready: bool
    prompt_version: str
    schema_version: int
    raw_mode: bool | None = None      # How prompts reach the model; null until the first echo check.
    detail: str | None = None         # Why the model is not ready.
