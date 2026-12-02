import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings
from app.core.errors import APIError
from app.main import create_app


class FakeModelClient:
    """Stands in for Ollama. `answers` is a list of dicts (returned in turn) or APIError instances (raised)."""

    model = "fake-model"

    def __init__(self, answers=None, ready=(True, None)):
        self.answers = list(answers or [])
        self.raw_mode = False
        self.ready = ready
        self.prompts: list[str] = []
        self.ensure_ready_calls = 0

    async def ensure_ready(self):
        self.ensure_ready_calls += 1

    async def generate_json(self, prompt, schema):
        self.prompts.append(prompt)
        answer = self.answers.pop(0)
        if isinstance(answer, APIError):
            raise answer
        return answer

    async def status(self):
        return self.ready

    async def aclose(self):
        pass


@pytest.fixture
def make_client():
    """make_client(answers, **settings) -> (TestClient, FakeModelClient). Runs the app's lifespan."""
    opened = []

    def make(answers=None, ready=(True, None), **overrides):
        fake = FakeModelClient(answers, ready)
        settings = Settings(_env_file=None, **overrides)
        http = TestClient(create_app(settings=settings, client=fake, warm_up=False))
        http.__enter__()
        opened.append(http)
        return http, fake

    yield make
    for http in opened:
        http.__exit__(None, None, None)


def model_line(line, items=(), cancels=(), same_as=""):
    return {"line": line, "items": list(items), "cancels": list(cancels), "sameAs": same_as}


def model_item(name, quantity=1, price="", all_units=False, for_names=()):
    return {"name": name, "quantity": quantity, "priceText": price, "priceIsForAllUnits": all_units,
            "forNames": list(for_names)}
