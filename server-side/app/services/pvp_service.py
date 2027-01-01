"""Сервис PvP-взломов ЦОД: корзины матчмейкинга Redis, сессии battle_id с TTL 15 мин и ELO (technical GDD 3.5)."""

from __future__ import annotations

import hashlib
import math
from typing import Any
from uuid import UUID

from fastapi import HTTPException

from app.db.redis_client import RedisGateway
from app.services.pvp_simulator import EXPLOIT_MODIFIERS, resolve_hack

EXPLOIT_UNIT_COST_MONEY = 140000000.0

BOT_CALLSIGNS: tuple[tuple[str, str], ...] = (
    ("VoltMaster", "GRID"),
    ("Node2nm", "ASML"),
    ("RackCommander", "APEX"),
    ("CipheredBus", "ZERO"),
    ("PacketStorm", "NVDA"),
    ("KernelPanic", "VOID"),
    ("CryoArchitect", "CORE"),
    ("WaferKing", "TSMC"),
)


def generate_target_pool(player_rating: int, player_dc_power: float, seed_text: str) -> list[dict[str, Any]]:
    """Генерирует 4 сбалансированные цели взлома в корзине рейтинга игрока."""
    digest = hashlib.sha256(seed_text.encode("utf-8")).digest()
    base_pwr = max(2500.0, player_dc_power)
    scales = (0.86, 0.96, 1.06, 1.16)
    targets: list[dict[str, Any]] = []

    for i, sc in enumerate(scales):
        b0 = digest[i * 4]
        b1 = digest[i * 4 + 1]
        b2 = digest[i * 4 + 2]
        nick, tag = BOT_CALLSIGNS[(b0 + i) % len(BOT_CALLSIGNS)]
        jitter = 0.95 + (float(b1) / 255.0) * 0.10
        est_pwr = float(math.floor(base_pwr * sc * jitter + 0.5))
        rating_off = int((sc - 1.0) * 240.0) + (int(b2) % 33 - 16)
        t_rating = max(850, player_rating + rating_off)

        archetype = (b1 + i) % 3
        c_mul = 0.48 if archetype == 0 else (0.35 if archetype == 1 else 0.36)
        n_mul = 0.30 if archetype == 0 else (0.46 if archetype == 1 else 0.31)
        d_mul = 0.32 if archetype == 0 else (0.30 if archetype == 1 else 0.47)

        vec_c = float(math.floor(max(750.0, est_pwr * c_mul) + 0.5))
        vec_n = float(math.floor(max(700.0, est_pwr * n_mul) + 0.5))
        vec_d = float(math.floor(max(720.0, est_pwr * d_mul) + 0.5))

        rew_money = float(math.floor((140000000.0 + est_pwr * 19500.0) * sc + 0.5))
        rew_tp = max(4, int(math.floor(4.0 + sc * 5.0 + float(t_rating - 1000) / 350.0 + 0.5)))
        expected = 1.0 / (1.0 + math.pow(10.0, float(t_rating - player_rating) / 400.0))
        rew_elo = max(6, int(math.floor(32.0 * (1.0 - expected) + 0.5)))

        targets.append({
            "target_id": f"tgt_{i}_{b0:02x}{b1:02x}",
            "nickname": nick,
            "clan_tag": tag,
            "hack_rating": t_rating,
            "estimated_dc_power": est_pwr,
            "vectors": {"compute": vec_c, "network": vec_n, "defense": vec_d},
            "reward_money": rew_money,
            "reward_tech_points": rew_tp,
            "reward_elo": rew_elo,
        })
    return targets


async def start_or_recover_pvp_session(
    redis: RedisGateway,
    state: dict[str, Any],
    target_id: str,
    exploit_id: str,
    request_id: UUID,
    now_utc: int,
) -> dict[str, Any]:
    """Создаёт или восстанавливает активную сессию боя pvp:battle:{battle_id} с TTL 15 минут в Redis."""
    player_id = str(state["profile"]["player_id"])
    existing_bid = await redis.get_active_player_battle_id(player_id)
    if existing_bid:
        saved, ttl = await redis.get_pvp_battle(existing_bid)
        if saved and str(saved.get("target_id")) == target_id:
            saved["ttl_seconds_left"] = ttl
            saved["recovered"] = True
            return saved

    pvp = state["pvp"]
    target = next((t for t in pvp.get("targets", []) if str(t.get("target_id")) == target_id), None)
    if target is None:
        raise HTTPException(status_code=404, detail="TARGET_NOT_FOUND: Цель взлома не найдена.")

    battle_id = f"btl_{request_id.hex[:12]}"
    session_payload = {
        "battle_id": battle_id,
        "player_id": player_id,
        "target_id": target_id,
        "exploit_id": exploit_id if exploit_id in EXPLOIT_MODIFIERS else "none",
        "seed": int(request_id.int % 1000000),
        "attacker_vectors": dict(pvp.get("attacker_vectors", {})),
        "attacker_rating": int(pvp.get("hack_rating", 1484)),
        "target_snapshot": dict(target),
        "created_utc": now_utc,
        "recovered": False,
        "ttl_seconds_left": 900,
    }
    await redis.save_pvp_battle(battle_id, player_id, session_payload)
    return session_payload


async def execute_authoritative_hack(
    redis: RedisGateway,
    state: dict[str, Any],
    target_id: str,
    exploit_id: str,
    request_id: UUID,
    now_utc: int,
    battle_id: str | None = None,
) -> None:
    """Валидирует взлом ЦОД (с поддержкой восстановления по battle_id из Redis TTL 15м) и начисляет награды."""
    player_id = str(state["profile"]["player_id"])
    pvp = state["pvp"]

    session_data: dict[str, Any] | None = None
    if battle_id:
        session_data, _ = await redis.get_pvp_battle(battle_id)
    else:
        active_bid = await redis.get_active_player_battle_id(player_id)
        if active_bid:
            cand, _ = await redis.get_pvp_battle(active_bid)
            if cand and str(cand.get("target_id")) == target_id:
                session_data = cand
                battle_id = active_bid

    if session_data is None:
        session_data = await start_or_recover_pvp_session(redis, state, target_id, exploit_id, request_id, now_utc)
        battle_id = str(session_data["battle_id"])

    tgt = session_data["target_snapshot"]
    active_exp = "none"
    for ex in pvp.get("exploits", []):
        if str(ex.get("exploit_id")) == exploit_id:
            if exploit_id == "none":
                active_exp = "none"
            elif int(ex.get("stock", 0)) > 0:
                ex["stock"] = int(ex["stock"]) - 1
                active_exp = exploit_id

    outcome = resolve_hack(
        session_data["attacker_vectors"],
        tgt["vectors"],
        int(session_data["attacker_rating"]),
        int(tgt["hack_rating"]),
        active_exp,
        float(tgt["reward_money"]),
        int(tgt["reward_tech_points"]),
    )

    m_gain = float(outcome["money_delta"])
    tp_gain = int(outcome["tech_points_delta"])
    elo_delta = int(outcome["elo_delta"])

    state["currencies"]["money"] = float(state["currencies"]["money"]) + m_gain
    state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + tp_gain
    pvp["hack_rating"] = max(800, int(pvp.get("hack_rating", 1484)) + elo_delta)
    pvp["selected_exploit_id"] = active_exp
    state["profile"]["hack_rating"] = pvp["hack_rating"]

    if bool(outcome["victory"]) and bool(state["clan"].get("in_clan", False)):
        state["clan"]["personal_weekly_pts"] = int(state["clan"].get("personal_weekly_pts", 0)) + 150
        if int(state["clan"]["personal_weekly_pts"]) >= int(state["clan"].get("min_weekly_pts_for_chest", 1000)):
            state["clan"]["qualified_chest_despite_kick"] = True
            state["clan"]["qualified_war_rank"] = int(state["clan"].get("war_rank", 3))

    pvp["last_battle"] = {
        "battle_id": battle_id,
        "opponent_name": f"{tgt['nickname']} [{tgt['clan_tag']}]",
        "victory": bool(outcome["victory"]),
        "breach_score_pct": int(outcome["breach_score_pct"]),
        "vectors_won": int(outcome["vectors_won"]),
        "exploit_used": str(outcome["exploit_used"]),
        "money_delta": m_gain,
        "tech_points_delta": tp_gain,
        "elo_delta": elo_delta,
        "occurred_utc": now_utc,
    }
    dc_pwr = float(state["profile"].get("datacenter_power", 14200.0))
    pvp["targets"] = generate_target_pool(int(pvp["hack_rating"]), dc_pwr, f"{request_id.hex}:post")
    await redis.clear_pvp_battle(str(battle_id), player_id)
    await redis.upsert_pvp_bucket(
        int(pvp["hack_rating"]),
        player_id,
        {
            "nickname": state["profile"]["nickname"],
            "clan_tag": state["profile"]["clan_tag"],
            "hack_rating": pvp["hack_rating"],
            "dc_power": dc_pwr,
            "vectors": pvp["attacker_vectors"],
        },
    )


def buy_exploit_pack(state: dict[str, Any], exploit_id: str) -> None:
    if exploit_id == "none":
        raise HTTPException(status_code=400, detail="INVALID_EXPLOIT: Базовый режим не требует покупки.")
    cur = state["currencies"]
    if float(cur["money"]) < EXPLOIT_UNIT_COST_MONEY:
        raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Недостаточно средств на эксплойт.")
    for ex in state["pvp"].get("exploits", []):
        if str(ex.get("exploit_id")) == exploit_id:
            cur["money"] = float(cur["money"]) - EXPLOIT_UNIT_COST_MONEY
            ex["stock"] = int(ex.get("stock", 0)) + 2
            state["pvp"]["selected_exploit_id"] = exploit_id
            return
    raise HTTPException(status_code=404, detail="EXPLOIT_NOT_FOUND: Эксплойт не найден.")
