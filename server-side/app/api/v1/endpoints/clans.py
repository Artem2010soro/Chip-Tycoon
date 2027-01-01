"""Роутер Кланов (до 20 чел.), Кланового ЦОД, долей дохода (<= 100%) и воркера сундуков Топ-3 (technical GDD 3.6)."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, Header, Request

from app.core.idempotency import execute_idempotent
from app.core.rate_limit import enforce_rate_limit
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.clan import (
    ClanMutationResponse,
    ClanStateDTO,
    CreateClanRequest,
    JoinClanRequest,
    MutateClanActionRequest,
    UpdateClanSharesRequest,
)
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.monetization import EmptyPayloadRequest
from app.services.clan_service import apply_clan_mutation, run_weekly_clan_war_settlement
from app.services.leaderboard_service import sync_player_leaderboards

router = APIRouter(prefix="/clans", tags=["clans"])


@router.get("", response_model=ApiResponse[ClanStateDTO])
async def get_clan_state_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[ClanStateDTO]:
    """Возвращает состояние Клана, пула Кланового ЦОД и таблицы еженедельной Клановой войны."""
    async with repo.lock_player_state(player_id) as state:
        dto = ClanStateDTO.model_validate(state["clan"])
    return ApiResponse.success(data=dto, request_id=x_request_id)


@router.post("/join", response_model=ApiResponse[ClanMutationResponse])
async def join_clan_endpoint(
    body: JoinClanRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[ClanMutationResponse]:
    async def _run() -> ClanMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            apply_clan_mutation(state, "join", body.payload.model_dump(), utc_now_ts())
            await sync_player_leaderboards(redis, state)
            return ClanMutationResponse(
                clan=ClanStateDTO.model_validate(state["clan"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                profile=state["profile"],
                economy=state["economy"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/create", response_model=ApiResponse[ClanMutationResponse])
async def create_clan_endpoint(
    body: CreateClanRequest,
    request: Request,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[ClanMutationResponse]:
    await enforce_rate_limit(request, redis, "clan_create", subject=player_id, limit=5, window_sec=60)

    async def _run() -> ClanMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            apply_clan_mutation(state, "create", body.payload.model_dump(), utc_now_ts())
            await sync_player_leaderboards(redis, state)
            return ClanMutationResponse(
                clan=ClanStateDTO.model_validate(state["clan"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                profile=state["profile"],
                economy=state["economy"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/shares", response_model=ApiResponse[ClanMutationResponse])
async def update_clan_shares_endpoint(
    body: UpdateClanSharesRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[ClanMutationResponse]:
    async def _run() -> ClanMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            apply_clan_mutation(state, "share", body.payload.model_dump(), utc_now_ts())
            return ClanMutationResponse(
                clan=ClanStateDTO.model_validate(state["clan"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                profile=state["profile"],
                economy=state["economy"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/mutate", response_model=ApiResponse[ClanMutationResponse])
async def mutate_clan_endpoint(
    body: MutateClanActionRequest,
    request: Request,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[ClanMutationResponse]:
    """Единая идемпотентная точка всех действий экрана Кланов (leave/join/create/share/toggle_role/toggle_mount/sync_pool/claim_chest)."""
    action = str(body.payload.get("action", ""))
    if action == "create":
        await enforce_rate_limit(request, redis, "clan_create", subject=player_id, limit=5, window_sec=60)

    async def _run() -> ClanMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            apply_clan_mutation(state, action, dict(body.payload), utc_now_ts())
            await sync_player_leaderboards(redis, state)
            return ClanMutationResponse(
                clan=ClanStateDTO.model_validate(state["clan"]),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                profile=state["profile"],
                economy=state["economy"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/weekly-war/settle", response_model=ApiResponse[dict[str, int]])
async def settle_weekly_clan_war_endpoint(
    body: EmptyPayloadRequest,
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, int]]:
    """Триггер еженедельного фонового воркера подведения итогов Клановой войны и выдачи сундуков Топ-3."""
    summary = await run_weekly_clan_war_settlement(repo, redis)
    return ApiResponse.success(data=summary, request_id=body.request_id)
