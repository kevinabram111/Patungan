# Patungan backend

Reads Indonesian group-order chats **line by line** with a local model (Sahabat-AI 9B through Ollama) for the Patungan iOS app.
It only reports what each line orders, cancels or copies. Owners, prices, fees and the split are worked out in the app,
by the same Swift code that handles the on-device fallback.

```
iPhone app ──POST /v1/readings──▶ FastAPI (this) ──▶ Ollama ──▶ Sahabat-AI 9B Q4
```

## Setup

```bash
brew install uv                      # once
uv sync                              # installs Python 3.12 and the dependencies into .venv
cp .env.example .env                 # optional: every setting has a default
ollama pull Supa-AI/gemma2-9b-cpt-sahabatai-v1-instruct:q4_k_m
```

## Run

```bash
uv run fastapi dev app/main.py                      # simulator: http://127.0.0.1:8000
uv run fastapi run app/main.py --host 0.0.0.0       # real iPhone on the same Wi-Fi (set API_TOKEN in .env)
```

API docs: http://127.0.0.1:8000/docs

On startup the server loads the model and checks that it can see the prompt (an "echo check"). The Sahabat-AI build on
Ollama has a chat template that drops the user's message, so the server switches to raw Gemma turns automatically; the
log says `using raw Gemma turns`. If Ollama isn't running, the server still starts and `/v1/health` says why.

## Endpoints

| Endpoint | What it does |
| --- | --- |
| `GET /v1/health` | Always 200. `modelReady`, `rawMode`, `promptVersion`, `schemaVersion`, and `detail` when not ready |
| `POST /v1/readings` | Lines in, one reading per line out. Example request and response in `contract/` |

```bash
curl -s localhost:8000/v1/health

curl -s -X POST localhost:8000/v1/readings -H 'Content-Type: application/json' \
  -d @contract/reading_request.json
```

Every error has the same shape, and the app switches on `code`:

```json
{"error": {"code": "model_unavailable", "message": "Ollama is not running or cannot be reached.", "retryable": true}}
```

| Code | HTTP | Meaning |
| --- | --- | --- |
| `model_unavailable` | 503 | Ollama not running or unreachable |
| `model_not_installed` | 503 | Model not pulled |
| `model_timeout` | 504 | No answer within `REQUEST_TIMEOUT_S` (not retried) |
| `invalid_model_output` | 502 | The answer didn't match the schema, even after one retry |
| `input_too_large` | 413 | More than `MAX_LINES` lines or `MAX_CHARS` characters |
| `validation_error` | 422 | Malformed request |
| `unauthorized` | 401 | Missing or wrong `X-API-Token` (only when `API_TOKEN` is set) |

## Tests

```bash
uv run pytest            # no model or Ollama needed: a fake model client and a mocked HTTP transport
```

`contract/` holds the JSON both sides agree on; the iOS `ContractTests` decode the same files.

## Layout

```
app/
  main.py                 create_app(): settings, Ollama client, warm-up, routes, error handlers
  core/                   config (.env), the error envelope, logging
  api/v1/                 thin routes: health.py, readings.py
  schemas/                the API contract (camelCase on the wire) and the model's output schema
  services/               reading_service.py: prompt, one retry, clean-up; prompts/reading_v3.md
  clients/                ollama_client.py: chat vs raw mode, echo check, error mapping
contract/                 example JSON shared with the iOS tests
tests/                    API, Ollama client and contract tests
```

## Privacy

Chats only go to Ollama on this Mac. `LOG_REQUESTS=true` writes chats and readings to `logs/` for evaluation; it is off by
default and `logs/` is git-ignored.
