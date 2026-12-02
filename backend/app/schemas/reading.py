"""The API contract for POST /v1/readings. Mirrors Domain/Models/ChatReading.swift in the app."""
from pydantic import Field

from app.schemas.base import CamelModel


class LineIn(CamelModel):
    number: int = Field(ge=1, description="Line number after the app's ChatPreprocessor")
    sender: str | None = Field(default=None, max_length=60, description="Name before 'Name:', or null")
    text: str = Field(max_length=1000, description="The message without the sender prefix")


class ReadingRequest(CamelModel):
    request_id: str = Field(min_length=1, max_length=64, description="Echoed back so the app can drop late answers")
    lines: list[LineIn] = Field(min_length=1)


class ItemReading(CamelModel):
    name: str
    quantity: int = Field(ge=1)
    price_text: str | None = Field(default=None, description="Exactly as written, e.g. '@7rb'; null if none")
    price_is_for_all_units: bool = False
    for_names: list[str] = Field(default_factory=list, description="Names written in this line")


class LineReading(CamelModel):
    line: int
    items: list[ItemReading] = Field(default_factory=list)
    cancels: list[str] = Field(default_factory=list)
    same_as: str | None = None


class ReadingResponse(CamelModel):
    request_id: str
    lines: list[LineReading]
    model: str
    prompt_version: str
    duration_ms: int
