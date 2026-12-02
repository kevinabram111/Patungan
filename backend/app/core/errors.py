"""One error envelope for every failure: {"error": {"code", "message", "retryable"}}.

The iOS app switches on `code`, never on the message.
"""
import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

log = logging.getLogger("patungan.errors")


class APIError(Exception):
    status_code = 500
    code = "internal_error"
    retryable = False

    def __init__(self, message: str | None = None):
        self.message = message or self.__class__.__doc__ or self.code
        super().__init__(self.message)


class ModelUnavailable(APIError):
    """Ollama is not running or cannot be reached."""
    status_code, code, retryable = 503, "model_unavailable", True


class ModelNotInstalled(APIError):
    """The model is not pulled in Ollama."""
    status_code, code, retryable = 503, "model_not_installed", False


class ModelTimeout(APIError):
    """The model took too long to answer."""
    status_code, code, retryable = 504, "model_timeout", True


class InvalidModelOutput(APIError):
    """The model's answer did not match the reading schema, even after a retry."""
    status_code, code, retryable = 502, "invalid_model_output", True


class InputTooLarge(APIError):
    """The chat is too long; send only the part with the orders."""
    status_code, code, retryable = 413, "input_too_large", False


class Unauthorized(APIError):
    """Missing or wrong X-API-Token header."""
    status_code, code, retryable = 401, "unauthorized", False


def error_body(code: str, message: str, retryable: bool) -> dict:
    return {"error": {"code": code, "message": message, "retryable": retryable}}


def install_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(APIError)
    async def handle_api_error(_: Request, exc: APIError):
        return JSONResponse(error_body(exc.code, exc.message, exc.retryable), status_code=exc.status_code)

    @app.exception_handler(RequestValidationError)
    async def handle_validation(_: Request, exc: RequestValidationError):
        first = exc.errors()[0] if exc.errors() else {}
        where = ".".join(str(p) for p in first.get("loc", []))
        message = f"{where}: {first.get('msg', 'invalid request')}" if where else "invalid request"
        return JSONResponse(error_body("validation_error", message, False), status_code=422)

    @app.exception_handler(StarletteHTTPException)
    async def handle_http(_: Request, exc: StarletteHTTPException):
        code = {404: "not_found", 405: "method_not_allowed"}.get(exc.status_code, "http_error")
        return JSONResponse(error_body(code, str(exc.detail), False), status_code=exc.status_code)

    @app.exception_handler(Exception)
    async def handle_unexpected(_: Request, exc: Exception):
        log.exception("unexpected error", exc_info=exc)
        return JSONResponse(error_body("internal_error", "Unexpected server error.", True), status_code=500)
