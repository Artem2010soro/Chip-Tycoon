from typing import Generic, Literal, TypeVar
from uuid import UUID, uuid4

from pydantic import BaseModel, ConfigDict, Field

from app.core.time_utils import utc_now_ts

T = TypeVar("T")


class BaseActionRequest(BaseModel):
    """Базовый идемпотентный запрос от мобильного клиента (соответствует ApiEnvelope в Godot)."""

    model_config = ConfigDict(extra="forbid")

    request_id: UUID = Field(
        ...,
        description="Уникальный UUID v4 действия для защиты от повторного списания при обрывах сети.",
    )
    client_utc: int | None = Field(
        default=None,
        description="Локальная метка клиента (справочно; сервер использует исключительно server_utc).",
    )


class ApiErrorDetail(BaseModel):
    """Структурированное описание ошибки API."""

    code: str = Field(..., examples=["INSUFFICIENT_FUNDS", "IDEMPOTENCY_CONFLICT"])
    message: str
    retryable: bool = False


class CurrencyBalances(BaseModel):
    """Текущие балансы трех основных валют игрока."""

    money: float = Field(..., ge=0.0, description="Мягкая валюта ($)")
    crystals: int = Field(..., ge=0, description="Твердая валюта (Кристаллы)")
    tech_points: int = Field(..., ge=0, description="Очки технологий (P)")


class CurrencyDelta(BaseModel):
    """Изменение валют в результате операции."""

    money_delta: float = 0.0
    crystals_delta: int = 0
    tech_points_delta: int = 0


class ApiResponse(BaseModel, Generic[T]):
    """Единый JSON-конверт всех ответов сервера (синхронизирован с ApiEnvelope на клиенте)."""

    ok: bool = True
    request_id: UUID = Field(default_factory=uuid4)
    server_utc: int = Field(default_factory=utc_now_ts)
    data: T | None = None
    error: ApiErrorDetail | None = None

    @classmethod
    def success(cls, data: T, request_id: UUID | None = None) -> "ApiResponse[T]":
        return cls(
            ok=True,
            request_id=request_id or uuid4(),
            server_utc=utc_now_ts(),
            data=data,
            error=None,
        )

    @classmethod
    def failure(
        cls,
        code: str,
        message: str,
        *,
        request_id: UUID | None = None,
        retryable: bool = False,
    ) -> "ApiResponse[None]":
        return ApiResponse[None](
            ok=False,
            request_id=request_id or uuid4(),
            server_utc=utc_now_ts(),
            data=None,
            error=ApiErrorDetail(code=code, message=message, retryable=retryable),
        )


class HealthStatus(BaseModel):
    """Статус работоспособности API-сервера."""

    status: Literal["healthy"] = "healthy"
    service: str
    api_version: str
    server_utc: int = Field(default_factory=utc_now_ts)
