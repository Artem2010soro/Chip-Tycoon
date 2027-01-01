"""Сервис 4 глобальных таблиц лидеров на базе Redis Sorted Sets (technical GDD 3.7)."""

from __future__ import annotations

from typing import Any

from app.db.redis_client import RedisGateway
from app.schemas.profile import LeaderboardEntryDTO, LeaderboardResponseDTO, LeaderboardType

BOARD_TITLES: dict[LeaderboardType, tuple[str, bool]] = {
    "best_chip": ("МАКСИМАЛЬНАЯ МОЩНОСТЬ ЧИПА", False),
    "dc_power": ("ОБЩАЯ МОЩНОСТЬ ЦОД", False),
    "hack_rating": ("РЕЙТИНГ ВЗЛОМОВ ЦОД (ELO)", True),
    "clan_power": ("СИЛА ДАТА-ЦЕНТРА КЛАНА", False),
}


async def sync_player_leaderboards(redis: RedisGateway, state: dict[str, Any]) -> None:
    """Обновляет позиции игрока и его клана во всех 4 Redis Sorted Sets (lb:*)."""
    prof = state["profile"]
    pid = str(prof["player_id"])
    nick = str(prof["nickname"])
    tag = str(prof.get("clan_tag", ""))

    await redis.update_leaderboard_entry("best_chip", pid, float(prof.get("best_chip_score", 0.0)), nick, tag)
    await redis.update_leaderboard_entry("dc_power", pid, float(prof.get("datacenter_power", 0.0)), nick, tag)
    await redis.update_leaderboard_entry("hack_rating", pid, float(prof.get("hack_rating", 1000)), nick, tag)

    clan = state.get("clan", {})
    if bool(clan.get("in_clan", False)) and clan.get("clan_id"):
        await redis.update_leaderboard_entry(
            "clan_power",
            str(clan["clan_id"]),
            float(clan.get("clan_dc_power", 0.0)),
            str(clan.get("clan_name", "RUSSIA")),
            str(clan.get("clan_tag", tag)),
        )

    for b_key, rank_field, pct_field in (
        ("best_chip", "best_chip_rank", "best_chip_top_pct"),
        ("dc_power", "dc_power_rank", "dc_power_top_pct"),
        ("hack_rating", "hack_rank", "hack_top_pct"),
    ):
        _, rnk, _, total = await redis.fetch_leaderboard_slice(b_key, pid, top_n=1)
        prof["world_ranks"][rank_field] = rnk
        prof["world_ranks"][pct_field] = max(1, min(100, int(round(rnk * 100.0 / max(1, total)))))


async def build_leaderboard_response(
    redis: RedisGateway,
    state: dict[str, Any],
    board_type: LeaderboardType,
) -> LeaderboardResponseDTO:
    """Формирует срез Топ-8 и закреплённую позицию игрока из Redis Sorted Sets."""
    await sync_player_leaderboards(redis, state)
    prof = state["profile"]
    clan = state.get("clan", {})

    if board_type == "clan_power":
        member_key = str(clan.get("clan_id") or "clan_hesh")
        p_display = str(clan.get("clan_name") or prof.get("clan_name") or "БЕЗ КЛАНА")
        p_tag = str(clan.get("clan_tag") or prof.get("clan_tag") or "")
        fallback_score = float(clan.get("clan_dc_power", 0.0))
    else:
        member_key = str(prof["player_id"])
        p_display = str(prof["nickname"])
        p_tag = str(prof.get("clan_tag", ""))
        fallback_score = float(
            prof.get("hack_rating", 1000)
            if board_type == "hack_rating"
            else prof.get("datacenter_power" if board_type == "dc_power" else "best_chip_score", 0.0)
        )

    top_rows, p_rank, z_score, _ = await redis.fetch_leaderboard_slice(board_type, member_key, top_n=8)
    title, is_int = BOARD_TITLES[board_type]
    entries = [
        LeaderboardEntryDTO(
            rank=idx + 1,
            display_name=meta.get("display_name", m_id),
            clan_tag=meta.get("clan_tag", ""),
            score=sc,
            is_player=(m_id == member_key),
        )
        for idx, (m_id, sc, meta) in enumerate(top_rows)
    ]
    player_entry = LeaderboardEntryDTO(
        rank=p_rank,
        display_name=p_display,
        clan_tag=p_tag,
        score=z_score if z_score > 0.0 else fallback_score,
        is_player=True,
    )
    return LeaderboardResponseDTO(
        board_type=board_type,
        title=title,
        is_integer_score=is_int,
        entries=entries,
        player_entry=player_entry,
    )
