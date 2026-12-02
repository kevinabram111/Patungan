"""Talks to Ollama's HTTP API with structured output (a JSON schema in `format`).

Some community model builds ship a chat template that drops the user's message, and the Sahabat-AI build on Ollama does.
`ensure_ready` runs an echo check once, asking the model to repeat a word from the prompt through /api/chat.
If it can't, prompts go to /api/generate as raw Gemma turns instead.
"""
import asyncio
import json
import logging
from typing import Literal

import httpx

from app.core.errors import InvalidModelOutput, ModelNotInstalled, ModelTimeout, ModelUnavailable

log = logging.getLogger("patungan.ollama")

ECHO_WORD = "rambutan"
ECHO_SCHEMA = {"type": "object", "required": ["word"], "properties": {"word": {"type": "string"}}}


class OllamaClient:
    def __init__(self, base_url: str, model: str, *, timeout_s: float = 45.0, keep_alive: str = "30m",
                 num_ctx: int = 8192, raw_mode: Literal["auto", "on", "off"] = "auto",
                 transport: httpx.AsyncBaseTransport | None = None):
        self.model = model
        self.keep_alive = keep_alive
        self.num_ctx = num_ctx
        self.raw_mode: bool | None = {"on": True, "off": False}.get(raw_mode)
        self._raw_setting = raw_mode
        self._ready = False
        self._ready_lock = asyncio.Lock()
        self._http = httpx.AsyncClient(base_url=base_url, transport=transport,
                                       timeout=httpx.Timeout(timeout_s, connect=3.0))

    async def aclose(self) -> None:
        await self._http.aclose()

    # Readiness.

    async def status(self) -> tuple[bool, str | None]:
        """(model ready, reason if not). Cheap: no generation."""
        try:
            tags = await self._request("GET", "/api/tags")
        except ModelUnavailable:
            return False, "Ollama is not running"
        if self._ready:
            return True, None   # A warm-up already got answers from this model, so it is installed.
        names = {_normalize(m.get(key, "")) for m in tags.get("models", []) for key in ("name", "model")}
        if _normalize(self.model) not in names:
            return False, f"Model not pulled: run `ollama pull {self.model}`"
        if not self._ready:
            return False, "Model not warmed up yet; the first reading will load it"
        return True, None

    async def ensure_ready(self) -> None:
        """Load the model and decide how prompts reach it. Runs once; safe to call before every request."""
        if self._ready:
            return
        async with self._ready_lock:
            if self._ready:
                return
            if self._raw_setting == "auto":
                try:
                    self.raw_mode = False
                    if not await self._echo_ok():
                        self.raw_mode = True
                        if not await self._echo_ok():
                            raise InvalidModelOutput("The model does not see the prompt, even as raw Gemma turns.")
                        log.warning("chat template drops the prompt; using raw Gemma turns")
                except Exception:
                    self.raw_mode = None   # Unknown until a warm-up succeeds.
                    raise
            else:
                await self._echo_ok()  # This still loads the model into memory.
            self._ready = True
            log.info("model %s ready (raw_mode=%s)", self.model, self.raw_mode)

    async def _echo_ok(self) -> bool:
        reply = await self.generate_json(
            f'The secret word is "{ECHO_WORD}". Reply with JSON: {{"word": "<the secret word>"}}', ECHO_SCHEMA)
        return ECHO_WORD in str(reply.get("word", "")).lower()

    # Generation.

    async def generate_json(self, prompt: str, schema: dict) -> dict:
        options = {"temperature": 0, "num_ctx": self.num_ctx}
        if self.raw_mode:
            body = {"model": self.model, "stream": False, "keep_alive": self.keep_alive, "format": schema,
                    "raw": True, "options": options,
                    "prompt": f"<start_of_turn>user\n{prompt}<end_of_turn>\n<start_of_turn>model\n"}
            data = await self._request("POST", "/api/generate", json=body)
            content = data.get("response", "")
        else:
            body = {"model": self.model, "stream": False, "keep_alive": self.keep_alive, "format": schema,
                    "options": options, "messages": [{"role": "user", "content": prompt}]}
            data = await self._request("POST", "/api/chat", json=body)
            content = (data.get("message") or {}).get("content", "")
        try:
            parsed = json.loads(content)
        except (json.JSONDecodeError, TypeError) as exc:
            raise InvalidModelOutput("The model did not return valid JSON.") from exc
        if not isinstance(parsed, dict):
            raise InvalidModelOutput("The model did not return a JSON object.")
        return parsed

    async def _request(self, method: str, path: str, **kwargs) -> dict:
        try:
            response = await self._http.request(method, path, **kwargs)
        except httpx.ConnectError as exc:
            raise ModelUnavailable() from exc
        except httpx.TimeoutException as exc:
            raise ModelTimeout() from exc
        except httpx.HTTPError as exc:
            raise ModelUnavailable(f"Ollama request failed: {exc}") from exc
        if response.status_code == 404 and "not found" in response.text.lower():
            raise ModelNotInstalled(f"Model not pulled: run `ollama pull {self.model}`")
        if response.status_code >= 400:
            raise ModelUnavailable(f"Ollama returned {response.status_code}: {response.text[:200]}")
        try:
            return response.json()
        except json.JSONDecodeError as exc:
            raise ModelUnavailable("Ollama returned a non-JSON response.") from exc


def _normalize(name: str) -> str:
    """Ollama may list a model lowercased, with its registry prefix, or with an implied :latest tag."""
    name = name.strip().lower()
    for prefix in ("registry.ollama.ai/", "library/"):
        if name.startswith(prefix):
            name = name[len(prefix):]
    return name if ":" in name.rsplit("/", 1)[-1] else f"{name}:latest"
