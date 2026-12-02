from fastapi import APIRouter, Depends

from app.api.deps import get_model_client, get_settings
from app.clients.base import ModelClient
from app.core.config import Settings
from app.schemas.health import HealthResponse

router = APIRouter(tags=["health"])


@router.get("/health", response_model=HealthResponse, summary="Is the model ready?")
async def health(settings: Settings = Depends(get_settings), client: ModelClient = Depends(get_model_client)):
    """Always 200. The app reads `modelReady` to set its status chip and decide whether to fall back."""
    ready, detail = await client.status()
    return HealthResponse(
        status="ok" if ready else "degraded",
        model=client.model,
        model_ready=ready,
        prompt_version=settings.prompt_version,
        schema_version=settings.schema_version,
        raw_mode=client.raw_mode,
        detail=detail,
    )
