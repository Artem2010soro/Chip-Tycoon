from uuid import UUID

from fastapi import APIRouter, Header

from app.schemas.common import ApiResponse
from app.schemas.profile import (
    LeaderboardEntryDTO,
    LeaderboardResponseDTO,
    LeaderboardType,
)

router = APIRouter(prefix="/leaderboards", tags=["leaderboards"])

BOARD_METADATA: dict[LeaderboardType, tuple[str, bool, int, float]] = {
    "best_chip": ("МАКСИМАЛЬНАЯ МОЩНОСТЬ ЧИПА", False, 15790, 9580.0),
    "dc_power": ("ОБЩАЯ МОЩНОСТЬ ЦОД", False, 8420, 14200.0),
    "hack_rating": ("РЕЙТИНГ ВЗЛОМОВ ЦОД (ELO)", True, 1185, 1484.0),
    "clan_power": ("СИЛА ДАТА-ЦЕНТРА КЛАНА", False, 42, 412000.0),
}


@router.get("/{board_type}", response_model=ApiResponse[LeaderboardResponseDTO])
async def get_leaderboard_stub(
    board_type: LeaderboardType,
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[LeaderboardResponseDTO]:
    """Стаб получения одного из 4 мировых рейтингов (Redis Sorted Sets на Этапе 5)."""
    title, is_int, player_rank, player_score = BOARD_METADATA[board_type]
    top_entries = [
        LeaderboardEntryDTO(rank=1, display_name="SiliconGod", clan_tag="NVDA", score=945000.0),
        LeaderboardEntryDTO(rank=2, display_name="TensorLord", clan_tag="CORE", score=882000.0),
        LeaderboardEntryDTO(rank=3, display_name="CryoArchitect", clan_tag="ZERO", score=819000.0),
    ]
    player_name = "RUSSIA" if board_type == "clan_power" else "Asortini"
    payload = LeaderboardResponseDTO(
        board_type=board_type,
        title=title,
        is_integer_score=is_int,
        entries=top_entries,
        player_entry=LeaderboardEntryDTO(
            rank=player_rank,
            display_name=player_name,
            clan_tag="HESH",
            score=player_score,
            is_player=True,
        ),
    )
    return ApiResponse.success(data=payload, request_id=x_request_id)
