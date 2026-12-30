from uuid import UUID

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.responses import JSONResponse

from app.api.v1.router import api_v1_router
from app.core.config import settings
from app.schemas.common import ApiResponse, HealthStatus


def create_app() -> FastAPI:
    application = FastAPI(
        title=settings.app_name,
        version=settings.app_version,
        description="Authoritative backend API for Chip Tycoon Simulator (REST/JSON + Gzip)",
    )

    # Минимизация мобильного трафика согласно technical GDD (раздел 5)
    application.add_middleware(GZipMiddleware, minimum_size=settings.gzip_minimum_size)

    @application.exception_handler(HTTPException)
    async def http_exception_handler(request: Request, exc: HTTPException) -> JSONResponse:
        raw_req_id = request.headers.get("X-Request-ID")
        parsed_uuid: UUID | None = None
        if raw_req_id:
            try:
                parsed_uuid = UUID(raw_req_id)
            except ValueError:
                parsed_uuid = None

        envelope = ApiResponse.failure(
            code=f"HTTP_{exc.status_code}",
            message=str(exc.detail),
            request_id=parsed_uuid,
            retryable=exc.status_code >= 500,
        )
        return JSONResponse(status_code=exc.status_code, content=envelope.model_dump(mode="json"))

    @application.get("/health", response_model=ApiResponse[HealthStatus], tags=["health"])
    async def healthcheck() -> ApiResponse[HealthStatus]:
        return ApiResponse.success(
            HealthStatus(
                service=settings.app_name,
                api_version="v1",
            )
        )

    application.include_router(api_v1_router, prefix=settings.api_v1_prefix)
    return application


app = create_app()
