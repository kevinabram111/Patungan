from fastapi import APIRouter, Depends

from app.api.deps import get_reading_service, require_token
from app.schemas.error import ErrorResponse
from app.schemas.reading import ReadingRequest, ReadingResponse
from app.services.reading_service import ReadingService

router = APIRouter(tags=["readings"])

ERRORS = {code: {"model": ErrorResponse} for code in (401, 413, 422, 502, 503, 504)}


@router.post("/readings", response_model=ReadingResponse, responses=ERRORS,
             summary="Read chat lines", dependencies=[Depends(require_token)])
async def create_reading(request: ReadingRequest, service: ReadingService = Depends(get_reading_service)):
    """For each line: what it orders, cancels or copies, and which names it mentions.
    Owners, prices and fees are worked out by the app."""
    return await service.read(request)
