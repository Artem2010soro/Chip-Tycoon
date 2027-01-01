"""Роутер Лаборатории и UTC-исследований (technical GDD 3.3)."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, Header

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.laboratory import (
    LaboratoryMutationResponse,
    LaboratoryStateDTO,
    SpeedupResearchRequest,
    StartResearchRequest,
    UnlockLabSlotRequest,
)
from app.services.laboratory_service import (
    settle_due_lab_timers,
    speedup_research,
    start_research,
    unlock_lab_slot,
)
from app.services.monetization_service import advance_daily_quest

router = APIRouter(prefix="/laboratory", tags=["laboratory"])


@router.get("", response_model=ApiResponse[LaboratoryStateDTO])
async def get_laboratory_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[LaboratoryStateDTO]:
    """Проверяет завершение UTC-таймеров и возвращает состояние Лаборатории."""
    async with repo.lock_player_state(player_id) as state:
        settle_due_lab_timers(state, utc_now_ts())
        dto = LaboratoryStateDTO.model_validate(state["laboratory"])
    return ApiResponse.success(data=dto, request_id=x_request_id)


@router.post("/start", response_model=ApiResponse[LaboratoryMutationResponse])
async def start_research_endpoint(
    body: StartResearchRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[LaboratoryMutationResponse]:
    """Запускает исследование в свободный слот строго по серверным часам server_utc."""

    async def _run() -> LaboratoryMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            start_research(state, body.payload.tech_id, utc_now_ts())
            return LaboratoryMutationResponse(
                laboratory=LaboratoryStateDTO.model_validate(state["laboratory"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/speedup", response_model=ApiResponse[LaboratoryMutationResponse])
async def speedup_research_endpoint(
    body: SpeedupResearchRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[LaboratoryMutationResponse]:
    """Мгновенное завершение за Кристаллы либо сокращение таймера на 15 мин за Rewarded Ad."""

    async def _run() -> LaboratoryMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            speedup_research(state, body.payload.slot_index, body.payload.mode, utc_now_ts())
            if body.payload.mode == "rewarded_ad":
                advance_daily_quest(state, "q_watch_ads", 1)
            return LaboratoryMutationResponse(
                laboratory=LaboratoryStateDTO.model_validate(state["laboratory"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                chip_designer=state["chip_designer"],
                datacenter=state["datacenter"],
                economy=state["economy"],
                market=state["market"],
                profile=state["profile"],
                shop=state["shop"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/unlock-slot", response_model=ApiResponse[LaboratoryMutationResponse])
async def unlock_lab_slot_endpoint(
    body: UnlockLabSlotRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[LaboratoryMutationResponse]:
    """Открытие дополнительного слота исследований за Кристаллы."""

    async def _run() -> LaboratoryMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            unlock_lab_slot(state, body.payload.slot_index)
            return LaboratoryMutationResponse(
                laboratory=LaboratoryStateDTO.model_validate(state["laboratory"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
