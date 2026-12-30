from uuid import UUID

from fastapi import APIRouter, Header

from app.core.config import settings
from app.schemas.common import ApiResponse, HealthStatus

router = APIRouter(tags=["system"])


@router.get("/ping", response_model=ApiResponse[HealthStatus])
async def ping_v1(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[HealthStatus]:
    """Проверка доступности API v1 и синхронизация UTC-часов клиента."""
    payload = HealthStatus(
        service=settings.app_name,
        api_version="v1",
    )
    return ApiResponse.success(data=payload, request_id=x_request_id)
