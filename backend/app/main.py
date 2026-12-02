"""Patungan backend. Run it with `uv run fastapi dev app/main.py`, then open http://127.0.0.1:8000/docs."""
import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI

from app.api.v1.router import router as v1_router
from app.clients.base import ModelClient
from app.clients.ollama_client import OllamaClient
from app.core.config import Settings, get_settings
from app.core.errors import APIError, install_error_handlers
from app.core.logging import RequestLog, setup_logging
from app.services.reading_service import ReadingService

log = logging.getLogger("patungan")


def create_app(settings: Settings | None = None, client: ModelClient | None = None, warm_up: bool = True) -> FastAPI:
    settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        model_client = client or OllamaClient(
            settings.ollama_url, settings.ollama_model, timeout_s=settings.request_timeout_s,
            keep_alive=settings.keep_alive, num_ctx=settings.num_ctx, raw_mode=settings.raw_mode)
        app.state.settings = settings
        app.state.client = model_client
        app.state.reading_service = ReadingService(
            model_client, settings, RequestLog(settings.log_requests, settings.log_dir))
        if warm_up:
            try:
                await model_client.ensure_ready()
            except APIError as exc:
                # Start anyway: /v1/health reports the problem and the first reading retries the warm-up.
                log.warning("model not ready at startup: %s", exc.message)
        yield
        await model_client.aclose()

    setup_logging()
    app = FastAPI(title="Patungan backend", version="0.1.0", lifespan=lifespan,
                  description="Reads Indonesian group-order chats line by line with a local model.")
    install_error_handlers(app)
    app.include_router(v1_router)
    return app


app = create_app()
