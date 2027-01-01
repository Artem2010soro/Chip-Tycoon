"""Защита чувствительных эндпоинтов от спама (Rate Limiting по real_ip / player_id в Redis)."""

from __future__ import annotations

from fastapi import HTTPException, Request

from app.core.security import extract_client_ip
from app.db.redis_client import RedisGateway


async def enforce_rate_limit(
    request: Request,
    redis: RedisGateway,
    scope: str,
    *,
    subject: str | None = None,
    limit: int = 20,
    window_sec: int = 60,
) -> None:
    """Проверяет частоту обращений в окне window_sec и выбрасывает HTTP 429 при превышении лимита."""
    actor = subject or extract_client_ip(request)
    allowed, count = await redis.check_rate_limit(scope, actor, limit, window_sec)
    if not allowed:
        raise HTTPException(
            status_code=429,
            detail=f"RATE_LIMITED: Слишком много запросов к '{scope}' ({count}/{limit} за {window_sec}с).",
        )
