"""Сервис Кланов, пула Кланового ЦОД, долей дохода (<= 100%) и воркер еженедельной Клановой войны (technical GDD 3.6)."""

from __future__ import annotations

import math
from typing import Any

from fastapi import HTTPException

from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.services.datacenter_economy import recompute_full_simulation

MAX_CLAN_MEMBERS = 20
MAX_CLAN_MOUNTED_CHIPS = 6
CLAN_DOLLARS_PER_POWER_MIN = 1550.0
CLAN_CREATE_COST_MONEY = 500000000.0

CHEST_REWARDS: dict[int, dict[str, Any]] = {
    1: {"title": "ЗОЛОТОЙ СУНДУК #1", "money": 2500000000.0, "crystals": 500, "tech_points": 80},
    2: {"title": "СЕРЕБРЯНЫЙ СУНДУК #2", "money": 1400000000.0, "crystals": 300, "tech_points": 50},
    3: {"title": "БРОНЗОВЫЙ СУНДУК #3", "money": 800000000.0, "crystals": 180, "tech_points": 30},
}


def can_manage_clan(role: str) -> bool:
    return role in ("leader", "coleader")


def sync_player_best_chip_to_clan(
    clan: dict[str, Any],
    player_nick: str,
    best_class: str,
    best_name: str,
    best_score: float,
) -> None:
    """Бесплатно дублирует лучший валидированный чип участника в пул Кланового ЦОД."""
    pool = clan.setdefault("pool_chips", [])
    found = False
    for item in pool:
        if str(item.get("owner_nickname")) == player_nick:
            item["chip_class"] = best_class
            item["model_name"] = best_name
            item["compute_score"] = max(float(item.get("compute_score", 0.0)), best_score)
            found = True
            break
    if not found:
        pool.append({
            "owner_nickname": player_nick,
            "chip_class": best_class,
            "model_name": best_name,
            "compute_score": best_score,
            "mounted_in_clan_dc": len(pool) < MAX_CLAN_MOUNTED_CHIPS,
        })

    for member in clan.get("members", []):
        if str(member.get("nickname")) == player_nick:
            member["best_chip_class"] = best_class
            member["best_chip_name"] = best_name
            member["best_chip_score"] = max(float(member.get("best_chip_score", 0.0)), best_score)
    recalculate_clan_dc(clan)


def recalculate_clan_dc(clan: dict[str, Any]) -> None:
    mounted_sum = 0.0
    mounted_count = 0
    for chip in clan.get("pool_chips", []):
        if bool(chip.get("mounted_in_clan_dc", False)) and mounted_count < MAX_CLAN_MOUNTED_CHIPS:
            mounted_sum += float(chip.get("compute_score", 0.0))
            mounted_count += 1

    total_power = float(math.floor(max(38000.0, mounted_sum * 10.7) + 0.5))
    clan["clan_dc_power"] = total_power
    clan["clan_income_per_min"] = float(math.floor(total_power * CLAN_DOLLARS_PER_POWER_MIN + 0.5))

    standings = clan.get("war_standings", [])
    for row in standings:
        if bool(row.get("is_player_clan", False)):
            row["clan_tag"] = str(clan.get("clan_tag") or row.get("clan_tag") or "")
            row["clan_name"] = str(clan.get("clan_name") or row.get("clan_name") or "")
            row["war_score"] = total_power
    standings.sort(key=lambda r: float(r.get("war_score", 0.0)), reverse=True)
    for idx, row in enumerate(standings):
        rnk = idx + 1
        row["rank"] = rnk
        if bool(row.get("is_player_clan", False)):
            clan["war_rank"] = rnk


def apply_clan_mutation(state: dict[str, Any], action: str, payload: dict[str, Any], now_utc: int) -> None:
    clan = state["clan"]
    cur = state["currencies"]
    prof = state["profile"]

    if action == "leave":
        if int(clan.get("personal_weekly_pts", 0)) >= int(clan.get("min_weekly_pts_for_chest", 1000)):
            clan["qualified_chest_despite_kick"] = True
            clan["qualified_war_rank"] = int(clan.get("war_rank", 3))
        clan["in_clan"] = False
        prof["clan_tag"] = ""
        prof["clan_name"] = ""
    elif action == "join":
        cid = str(payload.get("clan_id", ""))
        rec = next((r for r in clan.get("recommended", []) if str(r.get("clan_id")) == cid), None)
        if rec is None:
            raise HTTPException(status_code=404, detail="CLAN_NOT_FOUND: Клан не найден.")
        if int(rec.get("members_count", 1)) >= MAX_CLAN_MEMBERS:
            raise HTTPException(status_code=400, detail="CLAN_FULL: Достигнут лимит 20 участников в клане.")
        if float(prof.get("best_chip_score", 0.0)) < float(rec.get("min_chip_score", 0.0)):
            raise HTTPException(status_code=400, detail="LOW_CHIP_SCORE: Мощность лучшего чипа ниже порога входа.")
        clan["in_clan"] = True
        clan["clan_id"] = cid
        clan["clan_tag"] = str(rec["clan_tag"])
        clan["clan_name"] = str(rec["clan_name"])
        prof["clan_tag"] = clan["clan_tag"]
        prof["clan_name"] = clan["clan_name"]
        sync_player_best_chip_to_clan(clan, str(prof["nickname"]), "GPU", "NOVA-G1", float(prof["best_chip_score"]))
    elif action == "create":
        tag = str(payload.get("clan_tag", "")).strip().upper()
        cname = str(payload.get("clan_name", "")).strip()
        if len(tag) < 2 or len(tag) > 5 or len(cname) < 3:
            raise HTTPException(status_code=400, detail="INVALID_CLAN_NAME: Тег 2–5 символов, имя от 3 символов.")
        if float(cur["money"]) < CLAN_CREATE_COST_MONEY:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Создание клана стоит $500M.")
        cur["money"] = float(cur["money"]) - CLAN_CREATE_COST_MONEY
        clan["in_clan"] = True
        clan["clan_id"] = f"clan_{tag.lower()}"
        clan["clan_tag"] = tag
        clan["clan_name"] = cname
        clan["player_role"] = "leader"
        prof["clan_tag"] = tag
        prof["clan_name"] = cname
        recalculate_clan_dc(clan)
    elif action == "share":
        if not can_manage_clan(str(clan.get("player_role", "member"))):
            raise HTTPException(status_code=403, detail="ROLE_FORBIDDEN: Доли дохода меняют только Глава и Зам.")
        pid = str(payload.get("member_player_id", ""))
        members = clan.get("members", [])
        target_m = next((m for m in members if str(m.get("player_id")) == pid), None)
        if target_m is None:
            raise HTTPException(status_code=404, detail="MEMBER_NOT_FOUND: Участник не найден.")
        other_sum = sum(int(m.get("income_share_pct", 0)) for m in members if str(m.get("player_id")) != pid)
        if "income_share_pct" in payload and "delta_pct" not in payload:
            requested = int(payload["income_share_pct"])
            if requested < 0 or other_sum + requested > 100:
                raise HTTPException(status_code=400, detail="SHARES_EXCEED_100: Сумма долей клана не может превышать 100%.")
            target_m["income_share_pct"] = requested
        else:
            delta = int(payload.get("delta_pct", 0))
            target_m["income_share_pct"] = min(100 - other_sum, max(0, int(target_m.get("income_share_pct", 0)) + delta))
    elif action == "toggle_role":
        if str(clan.get("player_role")) != "leader":
            raise HTTPException(status_code=403, detail="LEADER_ONLY: Назначать Заместителей может только Глава.")
        pid = str(payload.get("member_player_id", ""))
        for m in clan.get("members", []):
            if str(m.get("player_id")) == pid and str(m.get("role")) != "leader":
                m["role"] = "member" if str(m.get("role")) == "coleader" else "coleader"
    elif action == "toggle_mount":
        if not can_manage_clan(str(clan.get("player_role", "member"))):
            raise HTTPException(status_code=403, detail="ROLE_FORBIDDEN: Сборку Кланового ЦОД меняет Глава или Зам.")
        owner = str(payload.get("owner_nickname", ""))
        for pchip in clan.get("pool_chips", []):
            if str(pchip.get("owner_nickname")) == owner:
                pchip["mounted_in_clan_dc"] = not bool(pchip.get("mounted_in_clan_dc", True))
        recalculate_clan_dc(clan)
    elif action == "sync_pool":
        sync_player_best_chip_to_clan(clan, str(prof["nickname"]), "GPU", "NOVA-G1", float(prof["best_chip_score"]))
        clan["personal_weekly_pts"] = int(clan.get("personal_weekly_pts", 1000)) + 140
        if int(clan["personal_weekly_pts"]) >= int(clan.get("min_weekly_pts_for_chest", 1000)):
            clan["qualified_chest_despite_kick"] = True
            clan["qualified_war_rank"] = int(clan.get("war_rank", 3))
    elif action == "claim_chest":
        _claim_weekly_chest(clan, cur)
    else:
        raise HTTPException(status_code=400, detail=f"UNKNOWN_CLAN_ACTION: Неизвестное действие '{action}'.")

    recompute_full_simulation(state, now_utc)


def _claim_weekly_chest(clan: dict[str, Any], currencies: dict[str, Any]) -> dict[str, Any]:
    if bool(clan.get("anti_abuse_chest_locked_this_week", False)):
        raise HTTPException(
            status_code=400,
            detail="CHEST_WEEKLY_LIMIT: Анти-абьюз — клановый сундук уже получен на этой неделе (лимит 1/нед.).",
        )
    pts = int(clan.get("personal_weekly_pts", 0))
    min_pts = max(1, int(clan.get("min_weekly_pts_for_chest", 1000)))
    qualified = bool(clan.get("qualified_chest_despite_kick", False)) or (pts >= min_pts)
    if not qualified:
        raise HTTPException(
            status_code=400,
            detail=f"LOW_WEEKLY_CONTRIBUTION: Наберите минимальный вклад ({pts}/{min_pts}) для сундука Топ-3.",
        )
    rank = int(clan.get("war_rank", 4)) if bool(clan.get("in_clan", False)) else int(clan.get("qualified_war_rank", 4))
    reward = CHEST_REWARDS.get(rank)
    if reward is None:
        raise HTTPException(status_code=400, detail="NOT_IN_TOP3: Клан должен занять Топ-3 в еженедельной войне.")

    currencies["money"] = float(currencies["money"]) + float(reward["money"])
    currencies["crystals"] = int(currencies["crystals"]) + int(reward["crystals"])
    currencies["tech_points"] = int(currencies["tech_points"]) + int(reward["tech_points"])
    clan["anti_abuse_chest_locked_this_week"] = True
    return reward


async def run_weekly_clan_war_settlement(repo: StateRepository, redis: RedisGateway) -> dict[str, int]:
    """Фоновый планировщик (Cron-воркер technical GDD 3.6): подводит итоги недели и начисляет сундуки Топ-3."""
    awarded = 0
    checked = 0
    now_utc = utc_now_ts()
    for pid in await repo.list_all_player_ids():
        checked += 1
        async with repo.lock_player_state(pid) as state:
            clan = state["clan"]
            if bool(clan.get("anti_abuse_chest_locked_this_week", False)):
                continue
            pts = int(clan.get("personal_weekly_pts", 0))
            min_pts = max(1, int(clan.get("min_weekly_pts_for_chest", 1000)))
            if not (bool(clan.get("qualified_chest_despite_kick", False)) or pts >= min_pts):
                continue
            rank = int(clan.get("war_rank", 4)) if bool(clan.get("in_clan", False)) else int(clan.get("qualified_war_rank", 4))
            reward = CHEST_REWARDS.get(rank)
            if reward is None:
                continue
            state["currencies"]["money"] = float(state["currencies"]["money"]) + float(reward["money"])
            state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + int(reward["crystals"])
            state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + int(reward["tech_points"])
            clan["anti_abuse_chest_locked_this_week"] = True
            recompute_full_simulation(state, now_utc)
            await redis.update_leaderboard_entry(
                "clan_power",
                str(clan.get("clan_id") or "clan_hesh"),
                float(clan.get("clan_dc_power", 0.0)),
                str(clan.get("clan_name") or "RUSSIA"),
                str(clan.get("clan_tag") or "HESH"),
            )
            awarded += 1
    return {"players_checked": checked, "chests_awarded": awarded}
