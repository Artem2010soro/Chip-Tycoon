"""Роутер авторизации: гостевой вход с выдачей JWT и привязка Google Play Games / Apple Game Center."""

from __future__ import annotations

import hashlib

from fastapi import APIRouter, Depends, Request

from app.core.idempotency import execute_idempotent
from app.core.rate_limit import enforce_rate_limit
from app.core.runtime import get_redis, get_repo
from app.core.security import create_access_token, require_authenticated_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.profile import (
    BindPlatformRequest,
    BindPlatformResponse,
    ClientSettingsDTO,
    GuestAuthRequest,
    GuestAuthResponse,
    PlayerProfileDTO,
)
from app.services.datacenter_economy import recompute_full_simulation
from app.services.laboratory_service import settle_due_lab_timers
from app.services.leaderboard_service import sync_player_leaderboards

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/guest", response_model=ApiResponse[GuestAuthResponse])
async def auth_guest_endpoint(
    body: GuestAuthRequest,
    request: Request,
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[GuestAuthResponse]:
    """Создаёт или восстанавливает гостевую сессию устройства и выпускает подписанный JWT."""
    await enforce_rate_limit(request, redis, "auth_guest", limit=30, window_sec=60)
    state, is_new = await repo.get_or_create_guest(body.device_fingerprint, body.locale)
    pid = str(state["profile"]["player_id"])

    async def _run() -> GuestAuthResponse:
        async with repo.lock_player_state(pid) as locked:
            now_utc = utc_now_ts()
            settle_due_lab_timers(locked, now_utc)
            recompute_full_simulation(locked, now_utc)
            await sync_player_leaderboards(redis, locked)
            token = create_access_token(pid, {"platform": body.platform})
            return GuestAuthResponse(
                access_token=token,
                is_new_account=is_new,
                profile=PlayerProfileDTO.model_validate(locked["profile"]),
                currencies=CurrencyBalances.model_validate(locked["currencies"]),
                settings=ClientSettingsDTO.model_validate(locked["settings"]),
            )

    return await execute_idempotent(redis, pid, body.request_id, _run)


@router.post("/bind-platform", response_model=ApiResponse[BindPlatformResponse])
async def bind_platform_endpoint(
    body: BindPlatformRequest,
    request: Request,
    player_id: str = Depends(require_authenticated_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[BindPlatformResponse]:
    """Привязывает Google Play Games или Apple Game Center к текущему профилю игрока."""
    await enforce_rate_limit(request, redis, "auth_bind", subject=player_id, limit=10, window_sec=60)

    async def _run() -> BindPlatformResponse:
        sub_hash = hashlib.sha256(body.payload.platform_token.encode("utf-8")).hexdigest()[:32]
        updated = await repo.bind_platform(player_id, body.payload.provider, f"{body.payload.provider}_{sub_hash}")
        token = create_access_token(player_id, {"provider": body.payload.provider, "cloud": True})
        return BindPlatformResponse(
            access_token=token,
            provider=body.payload.provider,
            cloud_linked=True,
            profile=PlayerProfileDTO.model_validate(updated["profile"]),
            settings=ClientSettingsDTO.model_validate(updated["settings"]),
        )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
