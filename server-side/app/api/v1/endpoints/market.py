"""Роутер открытого Рынка чипов: 14-дневный глобальный тренд и 24-часовая кривая устаревания."""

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
from app.schemas.market import (
    ListChipOnMarketRequest,
    MarketMutationResponse,
    MarketStateDTO,
    UnlistMarketSlotRequest,
)
from app.services.datacenter_economy import recompute_full_simulation

router = APIRouter(prefix="/market", tags=["market"])


@router.get("", response_model=ApiResponse[MarketStateDTO])
async def get_market_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[MarketStateDTO]:
    """Возвращает активный 2-недельный тренд и торговые слоты Рынка по server_utc."""
    async with repo.lock_player_state(player_id) as state:
        recompute_full_simulation(state, utc_now_ts())
        dto = MarketStateDTO.model_validate(state["market"])
    return ApiResponse.success(data=dto, request_id=x_request_id)


@router.post("/list", response_model=ApiResponse[MarketMutationResponse])
async def list_chip_on_market_endpoint(
    body: ListChipOnMarketRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[MarketMutationResponse]:
    """Выставляет валидированный чип со склада в свободный торговый слот Рынка."""

    async def _run() -> MarketMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            inv = state["chip_inventory"]
            c_idx = next((i for i, c in enumerate(inv) if str(c.get("chip_id")) == body.payload.chip_id), -1)
            if c_idx < 0:
                raise HTTPException(status_code=404, detail="CHIP_NOT_FOUND: Выберите чип со склада.")
            now_utc = utc_now_ts()
            for mslot in state["market"].get("slots", []):
                if int(mslot.get("slot_index", 0)) == body.payload.slot_index and bool(mslot.get("unlocked", False)):
                    if str(mslot.get("chip_id") or ""):
                        raise HTTPException(status_code=400, detail="SLOT_BUSY: Сначала снимите текущий чип с продажи.")
                    chip = inv.pop(c_idx)
                    mslot.update({
                        "chip_id": str(chip["chip_id"]),
                        "chip_class": str(chip["chip_class"]),
                        "model_name": str(chip["model_name"]),
                        "compute_score": float(chip["compute_score"]),
                        "power_watts": float(chip["power_watts"]),
                        "listed_at_utc": now_utc,
                    })
                    recompute_full_simulation(state, now_utc)
                    return MarketMutationResponse(
                        market=MarketStateDTO.model_validate(state["market"]),
                        currencies=CurrencyBalances.model_validate(state["currencies"]),
                        chip_inventory=inv,
                        economy=state["economy"],
                    )
            raise HTTPException(status_code=400, detail="SLOT_LOCKED: Торговый слот закрыт.")

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/unlist", response_model=ApiResponse[MarketMutationResponse])
async def unlist_market_slot_endpoint(
    body: UnlistMarketSlotRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[MarketMutationResponse]:
    """Снимает устаревший чип с продажи и пересчитывает поток дохода."""

    async def _run() -> MarketMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            for mslot in state["market"].get("slots", []):
                if int(mslot.get("slot_index", 0)) == body.payload.slot_index and str(mslot.get("chip_id") or ""):
                    mslot.update({
                        "chip_id": "",
                        "chip_class": "",
                        "model_name": "",
                        "compute_score": 0.0,
                        "income_per_min": 0.0,
                    })
                    recompute_full_simulation(state, now_utc)
                    return MarketMutationResponse(
                        market=MarketStateDTO.model_validate(state["market"]),
                        currencies=CurrencyBalances.model_validate(state["currencies"]),
                        economy=state["economy"],
                    )
            raise HTTPException(status_code=400, detail="SLOT_EMPTY: Торговый слот уже пуст.")

    return await execute_idempotent(redis, player_id, body.request_id, _run)
