"""Роутер бутстрапа игрового мира и ленивого начисления дохода (0 фоновых тиков сервера)."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse
from app.schemas.monetization import ClaimAfkRequest, EmptyPayloadRequest
from app.services.datacenter_economy import apply_lazy_idle_economy
from app.services.laboratory_service import settle_due_lab_timers
from app.services.leaderboard_service import sync_player_leaderboards
from app.services.monetization_service import advance_daily_quest
from fastapi import HTTPException

router = APIRouter(prefix="/economy", tags=["economy"])

PUBLIC_STATE_KEYS = (
    "profile",
    "currencies",
    "economy",
    "settings",
    "shop",
    "datacenter",
    "chip_designer",
    "chip_inventory",
    "laboratory",
    "market",
    "pvp",
    "clan",
    "pending_afk_report",
    "notifications",
)


@router.post("/bootstrap", response_model=ApiResponse[dict[str, Any]])
async def bootstrap_world_endpoint(
    body: EmptyPayloadRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Выполняет ленивый расчёт прошедшего времени по server_utc и возвращает полный срез мира для GameState."""

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            settle_due_lab_timers(state, now_utc)
            apply_lazy_idle_economy(state, now_utc, is_bootstrap=True)
            await sync_player_leaderboards(redis, state)
            snapshot = {k: state[k] for k in PUBLIC_STATE_KEYS if k in state}
            active_bid = await redis.get_active_player_battle_id(player_id)
            if active_bid:
                snapshot["pvp"] = {**snapshot["pvp"], "active_battle_id": active_bid}
            return snapshot

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/claim-idle", response_model=ApiResponse[dict[str, Any]])
async def claim_idle_income_endpoint(
    body: EmptyPayloadRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Ленивый сбор накопленного пассивного дохода (server_utc - last_claim_utc) * net_rate."""

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            settle_due_lab_timers(state, now_utc)
            delta_money = apply_lazy_idle_economy(state, now_utc, is_bootstrap=False)
            if delta_money > 0.0:
                advance_daily_quest(state, "q_collect_income", 1)
            return {
                "claimed_money": delta_money,
                "currencies": state["currencies"],
                "economy": state["economy"],
                "datacenter": state["datacenter"],
                "market": state["market"],
                "laboratory": state["laboratory"],
                "profile": state["profile"],
            }

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/claim-afk", response_model=ApiResponse[dict[str, Any]])
async def claim_afk_income_endpoint(
    body: ClaimAfkRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Зачисление оффлайн (AFK) прибыли с опцией удвоения x2 за Rewarded Ad."""

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            report = state.get("pending_afk_report") or {}
            base_net = float(report.get("net_earned", 0.0))
            if base_net <= 0.0:
                raise HTTPException(status_code=400, detail="NO_AFK_PENDING: Нет неполученной оффлайн-прибыли.")
            payout = base_net * (2.0 if body.payload.double_via_ad else 1.0)
            state["currencies"]["money"] = float(state["currencies"]["money"]) + payout
            state["profile"]["stats"]["total_money_earned"] = float(state["profile"]["stats"].get("total_money_earned", 0.0)) + payout
            state["pending_afk_report"] = {}
            if body.payload.double_via_ad:
                advance_daily_quest(state, "q_watch_ads", 1)
            return {
                "claimed_money": payout,
                "pending_afk_report": {},
                "currencies": state["currencies"],
                "profile": state["profile"],
                "shop": state["shop"],
            }

    return await execute_idempotent(redis, player_id, body.request_id, _run)
