"""Роутер профиля, клиентских настроек и атомарной смены никнейма (1-я бесплатно, далее 50 кристаллов)."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.profile import (
    ClientSettingsDTO,
    PlayerProfileDTO,
    ProfileOverviewResponse,
    RenamePlayerRequest,
    RenamePlayerResponse,
    UpdateSettingsRequest,
)
from app.services.datacenter_economy import recompute_full_simulation
from app.services.leaderboard_service import sync_player_leaderboards

router = APIRouter(prefix="/profile", tags=["profile"])


@router.get("", response_model=ApiResponse[ProfileOverviewResponse])
async def get_profile_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[ProfileOverviewResponse]:
    """Возвращает актуальный профиль игрока, валюты и настройки."""
    async with repo.lock_player_state(player_id) as state:
        recompute_full_simulation(state, utc_now_ts())
        await sync_player_leaderboards(redis, state)
        payload = ProfileOverviewResponse(
            profile=PlayerProfileDTO.model_validate(state["profile"]),
            currencies=CurrencyBalances.model_validate(state["currencies"]),
            settings=ClientSettingsDTO.model_validate(state["settings"]),
        )
    return ApiResponse.success(data=payload, request_id=x_request_id)


@router.patch("/settings", response_model=ApiResponse[dict[str, ClientSettingsDTO]])
async def update_settings_endpoint(
    body: UpdateSettingsRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, ClientSettingsDTO]]:
    """Идемпотентно сохраняет настройки звука, вибрации, экономии заряда 30 FPS и канала обновлений."""

    async def _run() -> dict[str, ClientSettingsDTO]:
        async with repo.lock_player_state(player_id) as state:
            patch_data = body.payload.model_dump(exclude_none=True)
            state["settings"].update(patch_data)
            return {"settings": ClientSettingsDTO.model_validate(state["settings"])}

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/rename", response_model=ApiResponse[RenamePlayerResponse])
async def rename_player_endpoint(
    body: RenamePlayerRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[RenamePlayerResponse]:
    """Атомарная смена никнейма под блокировкой строки кошелька (1-я бесплатно, далее 50 кристаллов)."""

    async def _run() -> RenamePlayerResponse:
        clean_name = body.payload.new_nickname.strip()
        if len(clean_name) < 3 or len(clean_name) > 16:
            raise HTTPException(status_code=400, detail="INVALID_NICKNAME: Имя должно содержать от 3 до 16 символов.")
        async with repo.lock_player_state(player_id) as state:
            prof = state["profile"]
            cur = state["currencies"]
            old_nick = str(prof["nickname"])
            cost = 0 if bool(prof.get("free_rename_available", False)) else int(prof.get("rename_cost_crystals", 50))
            if int(cur["crystals"]) < cost:
                raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов для смены имени.")

            cur["crystals"] = int(cur["crystals"]) - cost
            prof["nickname"] = clean_name
            prof["free_rename_available"] = False
            for m in state["clan"].get("members", []):
                if str(m.get("player_id")) == player_id:
                    m["nickname"] = clean_name
            for pchip in state["clan"].get("pool_chips", []):
                if str(pchip.get("owner_nickname")) == old_nick:
                    pchip["owner_nickname"] = clean_name
            state["_tx_logs"].append({
                "request_id": str(body.request_id),
                "action_kind": "rename_player",
                "crystals_delta": -cost,
                "meta": {"new_nickname": clean_name},
            })
            await sync_player_leaderboards(redis, state)
            return RenamePlayerResponse(
                profile=PlayerProfileDTO.model_validate(prof),
                currencies=CurrencyBalances.model_validate(cur),
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
