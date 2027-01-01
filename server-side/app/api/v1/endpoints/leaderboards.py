"""Роутер 4 мировых таблиц лидеров из Redis Sorted Sets (lb:best_chip, lb:dc_power, lb:hack_rating, lb:clan_power)."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, Header

from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse
from app.schemas.profile import LeaderboardResponseDTO, LeaderboardType
from app.services.leaderboard_service import build_leaderboard_response
from app.services.monetization_service import advance_daily_quest

router = APIRouter(prefix="/leaderboards", tags=["leaderboards"])


@router.get("/{board_type}", response_model=ApiResponse[LeaderboardResponseDTO])
async def get_leaderboard_endpoint(
    board_type: LeaderboardType,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[LeaderboardResponseDTO]:
    """Возвращает Топ-8 и позицию игрока из Redis Sorted Sets, засчитывая ежедневный квест обзора рынка."""
    async with repo.lock_player_state(player_id) as state:
        advance_daily_quest(state, "q_check_leaderboards", 1)
        board = await build_leaderboard_response(redis, state, board_type)
        board.shop = dict(state["shop"])
    return ApiResponse.success(data=board, request_id=x_request_id)
