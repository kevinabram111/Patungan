import json

import httpx
import pytest

from app.clients.ollama_client import OllamaClient
from app.core.errors import InvalidModelOutput, ModelNotInstalled, ModelTimeout, ModelUnavailable

MODEL = "Supa-AI/gemma2-9b-cpt-sahabatai-v1-instruct:q4_k_m"


def client_with(handler, **kwargs) -> OllamaClient:
    return OllamaClient("http://ollama.test", MODEL, transport=httpx.MockTransport(handler), **kwargs)


def chat_reply(obj):
    return httpx.Response(200, json={"message": {"role": "assistant", "content": json.dumps(obj)}})


def generate_reply(obj):
    return httpx.Response(200, json={"response": json.dumps(obj)})


async def test_chat_mode_when_template_works():
    def handler(request):
        assert request.url.path == "/api/chat"
        body = json.loads(request.content)
        assert body["format"] and body["options"]["temperature"] == 0
        return chat_reply({"word": "rambutan"} if "secret word" in body["messages"][0]["content"] else {"ok": 1})

    client = client_with(handler)
    await client.ensure_ready()
    assert client.raw_mode is False
    assert await client.generate_json("hi", {"type": "object"}) == {"ok": 1}


async def test_switches_to_raw_gemma_turns_when_template_drops_the_prompt():
    def handler(request):
        if request.url.path == "/api/chat":
            return chat_reply({"word": "laptop"})          # The template lost our message.
        body = json.loads(request.content)
        assert body["raw"] is True and body["prompt"].startswith("<start_of_turn>user\n")
        assert body["prompt"].endswith("<start_of_turn>model\n")
        return generate_reply({"word": "Rambutan"})

    client = client_with(handler)
    await client.ensure_ready()
    assert client.raw_mode is True


async def test_fails_if_model_never_sees_the_prompt():
    client = client_with(lambda r: chat_reply({"word": "x"}) if r.url.path == "/api/chat" else generate_reply({"word": "y"}))
    with pytest.raises(InvalidModelOutput):
        await client.ensure_ready()


async def test_raw_mode_forced_on_skips_detection():
    paths = []

    def handler(request):
        paths.append(request.url.path)
        return generate_reply({"word": "rambutan"})

    client = client_with(handler, raw_mode="on")
    await client.ensure_ready()
    assert client.raw_mode is True and paths == ["/api/generate"]


async def test_failed_warm_up_leaves_mode_unknown():
    def handler(request):
        raise httpx.ConnectError("refused", request=request)

    client = client_with(handler)
    with pytest.raises(ModelUnavailable):
        await client.ensure_ready()
    assert client.raw_mode is None


async def test_connection_refused_is_model_unavailable():
    def handler(request):
        raise httpx.ConnectError("refused", request=request)

    with pytest.raises(ModelUnavailable):
        await client_with(handler).generate_json("hi", {})


async def test_timeout_is_model_timeout():
    def handler(request):
        raise httpx.ReadTimeout("slow", request=request)

    with pytest.raises(ModelTimeout):
        await client_with(handler).generate_json("hi", {})


async def test_missing_model_is_model_not_installed():
    handler = lambda r: httpx.Response(404, json={"error": f"model '{MODEL}' not found"})
    with pytest.raises(ModelNotInstalled):
        await client_with(handler).generate_json("hi", {})


async def test_non_json_answer_is_invalid_model_output():
    handler = lambda r: httpx.Response(200, json={"message": {"content": "sure! here is the JSON"}})
    with pytest.raises(InvalidModelOutput):
        await client_with(handler).generate_json("hi", {})


async def test_status_reports_missing_model_and_warm_up():
    tags = {"models": [{"name": "other:latest", "model": "other:latest"}]}
    client = client_with(lambda r: httpx.Response(200, json=tags))
    assert await client.status() == (False, f"Model not pulled: run `ollama pull {MODEL}`")

    tags = {"models": [{"name": MODEL, "model": MODEL}]}
    client = client_with(lambda r: httpx.Response(200, json=tags))
    ready, detail = await client.status()
    assert not ready and "warmed up" in detail


async def test_status_matches_names_the_way_ollama_lists_them():
    for listed in (MODEL.lower(), f"registry.ollama.ai/{MODEL}", MODEL):
        tags = {"models": [{"name": listed, "model": listed}]}
        ready, detail = await client_with(lambda r, t=tags: httpx.Response(200, json=t)).status()
        assert "warmed up" in detail, listed


async def test_status_is_ready_after_a_successful_warm_up():
    def handler(request):
        if request.url.path == "/api/tags":
            return httpx.Response(200, json={"models": []})
        return chat_reply({"word": "rambutan"})

    client = client_with(handler)
    await client.ensure_ready()
    assert await client.status() == (True, None)


async def test_status_when_ollama_is_down():
    def handler(request):
        raise httpx.ConnectError("refused", request=request)

    assert await client_with(handler).status() == (False, "Ollama is not running")
