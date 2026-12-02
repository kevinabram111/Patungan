"""The JSON files in contract/ are the agreement with the iOS app; its ContractTests decode the same files."""
import json
from pathlib import Path

from app.schemas.error import ErrorResponse
from app.schemas.health import HealthResponse
from app.schemas.reading import ReadingRequest, ReadingResponse

CONTRACT = Path(__file__).parent.parent / "contract"


def load(name):
    return json.loads((CONTRACT / name).read_text())


def test_request_example_is_valid():
    request = ReadingRequest.model_validate(load("reading_request.json"))
    assert request.model_dump() == load("reading_request.json")


def test_response_example_round_trips():
    data = load("reading_response.json")
    assert ReadingResponse.model_validate(data).model_dump() == data


def test_error_example_round_trips():
    data = load("error_model_unavailable.json")
    assert ErrorResponse.model_validate(data).model_dump() == data


def test_health_example_round_trips():
    data = load("health_ok.json")
    assert HealthResponse.model_validate(data).model_dump() == data
