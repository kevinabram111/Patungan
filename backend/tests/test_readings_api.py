import json
from pathlib import Path

from app.core.errors import ModelNotInstalled, ModelTimeout, ModelUnavailable
from tests.conftest import model_item, model_line

CONTRACT = Path(__file__).parent.parent / "contract"
REQUEST = json.loads((CONTRACT / "reading_request.json").read_text())

GOOD = {"lines": [
    model_line(1, [model_item("sate ayam", price="30rb")]),
    model_line(2, [model_item("sop buntut", price="45rb")]),
    model_line(3, [model_item("soto", price="25rb")], cancels=["sate"]),
    model_line(4, [model_item("es jeruk", 3, "@7rb")]),
    model_line(5),
]}


def error_of(response):
    return response.json()["error"]


def test_happy_path_returns_camel_case_reading(make_client):
    http, fake = make_client([GOOD])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 200
    body = r.json()
    assert body["requestId"] == REQUEST["requestId"]
    assert body["model"] == "fake-model" and body["promptVersion"] == "v3"
    assert isinstance(body["durationMs"], int)
    assert [l["line"] for l in body["lines"]] == [1, 2, 3, 4, 5]
    assert body["lines"][2]["cancels"] == ["sate"]
    assert body["lines"][3]["items"][0] == {"name": "es jeruk", "quantity": 3, "priceText": "@7rb",
                                            "priceIsForAllUnits": False, "forNames": []}
    assert fake.ensure_ready_calls == 1


def test_prompt_tags_each_line_with_its_sender(make_client):
    http, fake = make_client([GOOD])
    http.post("/v1/readings", json={"requestId": "x", "lines": [
        {"number": 1, "sender": "Bareng", "text": "pizza 90rb"},
        {"number": 2, "sender": None, "text": "Service 5%"},
        {"number": 3, "sender": "Caca", "text": "samain kayak Budi"}]})
    prompt = fake.prompts[0]
    assert "1. [everyone] pizza 90rb" in prompt
    assert "2. [-] Service 5%" in prompt
    assert "3. [Caca] samain kayak Budi" in prompt
    assert '"sameAs"' in prompt  # The schema is in the prompt too.


def test_empty_strings_become_null_and_gaps_are_filled(make_client):
    answer = {"lines": [
        model_line(1, [model_item("bakso", price=""), model_item("  ", price="5rb")], same_as=""),
        model_line(1, [model_item("duplicate")]),            # A repeated line is ignored.
        model_line(99, [model_item("not requested")]),       # An unknown line is ignored.
    ]}
    http, _ = make_client([answer])
    body = http.post("/v1/readings", json={"requestId": "x", "lines": [
        {"number": 1, "sender": "Kiki", "text": "bakso"}, {"number": 2, "sender": "Lia", "text": "wkwk"}]}).json()
    assert body["lines"][0]["items"] == [{"name": "bakso", "quantity": 1, "priceText": None,
                                          "priceIsForAllUnits": False, "forNames": []}]
    assert body["lines"][0]["sameAs"] is None
    assert body["lines"][1] == {"line": 2, "items": [], "cancels": [], "sameAs": None}


def test_quantity_below_one_is_clamped(make_client):
    http, _ = make_client([{"lines": [model_line(1, [model_item("kopi", 0, "18rb")])]}])
    body = http.post("/v1/readings", json={"requestId": "x", "lines": [{"number": 1, "sender": "Eko", "text": "kopi 18rb"}]}).json()
    assert body["lines"][0]["items"][0]["quantity"] == 1


def test_one_retry_on_malformed_model_output(make_client):
    http, fake = make_client([{"oops": True}, GOOD])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 200
    assert len(fake.prompts) == 2


def test_malformed_twice_is_invalid_model_output(make_client):
    http, _ = make_client([{"oops": True}, {"lines": "nope"}])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 502
    assert error_of(r) | {"message": ""} == {"code": "invalid_model_output", "message": "", "retryable": True}


def test_ollama_down_is_model_unavailable(make_client):
    http, fake = make_client([ModelUnavailable()])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 503 and error_of(r)["code"] == "model_unavailable" and error_of(r)["retryable"]
    assert len(fake.prompts) == 1  # Not retried.


def test_model_not_pulled(make_client):
    http, _ = make_client([ModelNotInstalled()])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 503 and error_of(r)["code"] == "model_not_installed" and not error_of(r)["retryable"]


def test_timeout_is_not_retried(make_client):
    http, fake = make_client([ModelTimeout(), GOOD])
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 504 and error_of(r)["code"] == "model_timeout"
    assert len(fake.prompts) == 1


def test_too_many_lines_is_rejected_before_the_model(make_client):
    http, fake = make_client([GOOD], max_lines=3)
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 413 and error_of(r)["code"] == "input_too_large"
    assert fake.prompts == []


def test_too_many_characters_is_rejected(make_client):
    http, _ = make_client([GOOD], max_chars=20)
    r = http.post("/v1/readings", json=REQUEST)
    assert r.status_code == 413


def test_malformed_request_uses_the_envelope(make_client):
    http, _ = make_client([GOOD])
    r = http.post("/v1/readings", json={"requestId": "x", "lines": []})
    assert r.status_code == 422
    assert error_of(r)["code"] == "validation_error" and "lines" in error_of(r)["message"]


def test_token_is_required_only_when_configured(make_client):
    http, _ = make_client([GOOD, GOOD], api_token="s3cret")
    assert http.post("/v1/readings", json=REQUEST).status_code == 401
    assert error_of(http.post("/v1/readings", json=REQUEST, headers={"X-API-Token": "wrong"}))["code"] == "unauthorized"
    assert http.post("/v1/readings", json=REQUEST, headers={"X-API-Token": "s3cret"}).status_code == 200


def test_unknown_route_uses_the_envelope(make_client):
    http, _ = make_client()
    r = http.get("/v1/nope")
    assert r.status_code == 404 and error_of(r)["code"] == "not_found"


def test_health_ready(make_client):
    http, _ = make_client(ready=(True, None))
    body = http.get("/v1/health").json()
    assert body["status"] == "ok" and body["modelReady"] is True and body["schemaVersion"] == 1


def test_health_degraded_still_200(make_client):
    http, _ = make_client(ready=(False, "Ollama is not running"))
    r = http.get("/v1/health")
    assert r.status_code == 200
    assert r.json()["status"] == "degraded" and r.json()["detail"] == "Ollama is not running"
