"""Роутер PvP-взломов ЦОД: матчмейкинг, сессии battle_id в Redis (TTL 15 мин), эксплойты и ELO (technical GDD 3.5)."""

from __future__ import annotations

from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException, Request

from app.core.idempotency import execute_idempotent
from app.core.rate_limit import enforce_rate_limit
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.pvp import (
    BuyExploitRequest,
    ExecuteHackRequest,
    PvpMutationResponse,
    PvpStateDTO,
    RerollTargetsRequest,
)
from app.services.leaderboard_service import sync_player_leaderboards
from app.services.monetization_service import advance_daily_quest
from app.services.pvp_service import (
    buy_exploit_pack,
    execute_authoritative_hack,
    generate_target_pool,
    start_or_recover_pvp_session,
)

router = APIRouter(prefix="/pvp", tags=["pvp"])


@router.get("", response_model=ApiResponse[PvpStateDTO])
async def get_pvp_state_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[PvpStateDTO]:
    """Возвращает пул целей взлома, инвентарь эксплойтов и журнал защит игрока."""
    async with repo.lock_player_state(player_id) as state:
        dto = PvpStateDTO.model_validate(state["pvp"])
    return ApiResponse.success(data=dto, request_id=x_request_id)


@router.post("/reroll", response_model=ApiResponse[PvpMutationResponse])
async def reroll_pvp_targets_endpoint(
    body: RerollTargetsRequest,
    request: Request,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[PvpMutationResponse]:
    """Обновление списка целей взлома из корзин рейтинга (за Деньги или Rewarded Ad) с Rate Limit."""
    await enforce_rate_limit(request, redis, "pvp_reroll", subject=player_id, limit=25, window_sec=60)

    async def _run() -> PvpMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            pvp = state["pvp"]
            cur = state["currencies"]
            if body.payload.mode == "money":
                cost = float(pvp.get("reroll_cost_money", 50000000.0))
                if float(cur["money"]) < cost:
                    raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Недостаточно средств на поиск целей.")
                cur["money"] = float(cur["money"]) - cost
            else:
                advance_daily_quest(state, "q_watch_ads", 1)

            dc_pwr = float(state["profile"].get("datacenter_power", 14200.0))
            pvp["targets"] = generate_target_pool(int(pvp.get("hack_rating", 1484)), dc_pwr, body.request_id.hex)
            return PvpMutationResponse(
                pvp=PvpStateDTO.model_validate(pvp),
                currencies=CurrencyBalances.model_validate(cur),
                shop=state["shop"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/buy-exploit", response_model=ApiResponse[PvpMutationResponse])
async def buy_pvp_exploit_endpoint(
    body: BuyExploitRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[PvpMutationResponse]:
    """Компиляция пакета скриптов-эксплойтов (+2 заряда) за Деньги."""

    async def _run() -> PvpMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            buy_exploit_pack(state, body.payload.exploit_id)
            return PvpMutationResponse(
                pvp=PvpStateDTO.model_validate(state["pvp"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/start-session", response_model=ApiResponse[dict[str, Any]])
async def start_pvp_battle_session_endpoint(
    body: ExecuteHackRequest,
    request: Request,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Открывает или восстанавливает сессию взлома pvp:battle:{battle_id} в Redis с TTL 15 минут."""
    await enforce_rate_limit(request, redis, "pvp_session", subject=player_id, limit=20, window_sec=60)

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            return await start_or_recover_pvp_session(
                redis,
                state,
                body.payload.target_id,
                body.payload.exploit_id,
                body.request_id,
                utc_now_ts(),
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.get("/session/{battle_id}", response_model=ApiResponse[dict[str, Any]])
async def get_pvp_battle_session_endpoint(
    battle_id: str,
    player_id: str = Depends(get_current_player_id),
    redis: RedisGateway = Depends(get_redis),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[dict[str, Any]]:
    """Восстановление параметров активного взлома после потери мобильной сети (TTL 15 мин)."""
    saved, ttl = await redis.get_pvp_battle(battle_id)
    if saved is None or str(saved.get("player_id")) != player_id:
        raise HTTPException(status_code=404, detail="BATTLE_EXPIRED_OR_NOT_FOUND: Сессия взлома не найдена или истекла.")
    return ApiResponse.success(data={**saved, "ttl_seconds_left": ttl}, request_id=x_request_id)


@router.post("/hack", response_model=ApiResponse[PvpMutationResponse])
async def execute_pvp_hack_endpoint(
    body: ExecuteHackRequest,
    request: Request,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[PvpMutationResponse]:
    """Авторитарный расчёт взлома по 3 векторам, обновление ELO и выдача наград."""
    await enforce_rate_limit(request, redis, "pvp_hack", subject=player_id, limit=20, window_sec=60)

    async def _run() -> PvpMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            await execute_authoritative_hack(
                redis,
                state,
                body.payload.target_id,
                body.payload.exploit_id,
                body.request_id,
                utc_now_ts(),
                body.payload.battle_id,
            )
            advance_daily_quest(state, "q_pvp_hacks", 1)
            await sync_player_leaderboards(redis, state)
            return PvpMutationResponse(
                pvp=PvpStateDTO.model_validate(state["pvp"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                clan=state["clan"],
                profile=state["profile"],
                shop=state["shop"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
