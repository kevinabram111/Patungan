"""Turns chat lines into line readings with the model.

Money, owners and fees are not handled here; they live in the app's Swift OrderResolver, shared with the on-device fallback.
"""
import asyncio
import json
import time
from pathlib import Path

from pydantic import ValidationError

from app.clients.base import ModelClient
from app.core.config import Settings
from app.core.errors import InputTooLarge, InvalidModelOutput
from app.core.logging import RequestLog
from app.schemas.model_output import MODEL_SCHEMA, ModelReading
from app.schemas.reading import ItemReading, LineIn, LineReading, ReadingRequest, ReadingResponse

PROMPTS = Path(__file__).parent / "prompts"
EVERYONE = {"bareng", "semua", "all", "everyone"}


def load_instructions(version: str) -> str:
    return (PROMPTS / f"reading_{version}.md").read_text(encoding="utf-8").strip()


def format_lines(lines: list[LineIn]) -> str:
    """Same format as the test kit: '3. [Caca] samain kayak Budi'."""
    out = []
    for line in lines:
        if line.sender is None:
            who = "-"
        elif line.sender.strip().lower() in EVERYONE:
            who = "everyone"
        else:
            who = line.sender.strip()
        out.append(f"{line.number}. [{who}] {line.text.strip()}")
    return "\n".join(out)


def build_prompt(instructions: str, lines: list[LineIn]) -> str:
    return (f"{instructions}\nReply with JSON that matches this schema:\n{json.dumps(MODEL_SCHEMA)}\n\n"
            f"Chat (numbered lines):\n{format_lines(lines)}")


def to_api_lines(reading: ModelReading, requested: list[LineIn]) -> list[LineReading]:
    """Keep one reading per requested line, in request order; fill gaps with empty readings; tidy fields."""
    by_number: dict[int, LineReading] = {}
    for line in reading.lines:
        if line.line in by_number:
            continue  # The model repeated a line, so the first one is kept.
        items = [
            ItemReading(
                name=item.name.strip(),
                quantity=max(1, item.quantity),
                price_text=item.priceText.strip() or None,
                price_is_for_all_units=item.priceIsForAllUnits,
                for_names=[n.strip() for n in item.forNames if n.strip()],
            )
            for item in line.items if item.name.strip()
        ]
        by_number[line.line] = LineReading(
            line=line.line, items=items,
            cancels=[c.strip() for c in line.cancels if c.strip()],
            same_as=line.sameAs.strip() or None,
        )
    return [by_number.get(l.number, LineReading(line=l.number)) for l in requested]


class ReadingService:
    def __init__(self, client: ModelClient, settings: Settings, request_log: RequestLog | None = None):
        self.client = client
        self.settings = settings
        self.instructions = load_instructions(settings.prompt_version)
        self.request_log = request_log or RequestLog(False, settings.log_dir)
        self._one_at_a_time = asyncio.Semaphore(1)   # A local model serves one request at a time anyway.

    def check_size(self, request: ReadingRequest) -> None:
        if len(request.lines) > self.settings.max_lines:
            raise InputTooLarge(f"{len(request.lines)} lines; the limit is {self.settings.max_lines}. "
                                "Send only the part of the chat with the orders.")
        if sum(len(l.text) for l in request.lines) > self.settings.max_chars:
            raise InputTooLarge("The chat is too long. Send only the part with the orders.")

    async def read(self, request: ReadingRequest) -> ReadingResponse:
        self.check_size(request)
        prompt = build_prompt(self.instructions, request.lines)
        started = time.perf_counter()
        async with self._one_at_a_time:
            await self.client.ensure_ready()
            reading = await self._generate_with_retry(prompt)
        duration_ms = round((time.perf_counter() - started) * 1000)
        response = ReadingResponse(
            request_id=request.request_id,
            lines=to_api_lines(reading, request.lines),
            model=self.client.model,
            prompt_version=self.settings.prompt_version,
            duration_ms=duration_ms,
        )
        self.request_log.write({"request": request.model_dump(), "response": response.model_dump(),
                                "rawMode": self.client.raw_mode})
        return response

    async def _generate_with_retry(self, prompt: str) -> ModelReading:
        """One retry, only for a malformed answer. Timeouts and connection errors are not retried."""
        for attempt in (1, 2):
            try:
                raw = await self.client.generate_json(prompt, MODEL_SCHEMA)
                return ModelReading.model_validate(raw)
            except (InvalidModelOutput, ValidationError):
                if attempt == 2:
                    raise InvalidModelOutput()
        raise InvalidModelOutput()  # Unreachable; this keeps type checkers happy.
