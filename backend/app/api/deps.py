import secrets

from fastapi import Header, Request

from app.clients.base import ModelClient
from app.core.config import Settings
from app.core.errors import Unauthorized
from app.services.reading_service import ReadingService


def get_settings(request: Request) -> Settings:
    return request.app.state.settings


def get_model_client(request: Request) -> ModelClient:
    return request.app.state.client


def get_reading_service(request: Request) -> ReadingService:
    return request.app.state.reading_service


def require_token(request: Request, x_api_token: str | None = Header(default=None)) -> None:
    """Only enforced when API_TOKEN is set (serving a real iPhone over Wi-Fi)."""
    expected = request.app.state.settings.api_token
    if expected and not (x_api_token and secrets.compare_digest(x_api_token, expected)):
        raise Unauthorized()
