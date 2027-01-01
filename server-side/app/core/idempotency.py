"""Дедупликация критических мобильных запросов по request_id (UUID v4) в Redis (TTL 24 ч)."""

from __future__ import annotations

from collections.abc import Awaitable, Callable
from typing import TYPE_CHECKING, Any, TypeVar
from uuid import UUID

from app.schemas.common import ApiResponse

if TYPE_CHECKING:
    from app.db.redis_client import RedisGateway

T = TypeVar("T")


def build_idempotency_key(player_id: str, request_id: UUID) -> str:
    """Ключ дедупликации критических мобильных запросов в Redis."""
    return f"idem:{player_id}:{request_id}"


async def execute_idempotent(
    redis: "RedisGateway",
    player_id: str,
    request_id: UUID,
    handler: Callable[[], Awaitable[T]],
) -> ApiResponse[Any]:
    """Возвращает кэшированный ответ при повторном request_id после обрыва связи либо выполняет мутацию 1 раз."""
    cached = await redis.get_idempotent_response(player_id, request_id)
    if cached is not None:
        return ApiResponse[Any].model_validate(cached)

    result = await handler()
    envelope = ApiResponse.success(data=result, request_id=request_id)
    await redis.set_idempotent_response(
        player_id=player_id,
        request_id=request_id,
        envelope=envelope.model_dump(mode="json"),
    )
    return envelope
