"""Серверный симулятор тактических PvP-взломов ЦОД и пересчёта ELO (100% паритет с PvpCalculator)."""

from __future__ import annotations

import math
from typing import Any

ELO_K_FACTOR: float = 32.0

EXPLOIT_MODIFIERS: dict[str, dict[str, float | str]] = {
    "none": {"compute": 1.00, "network": 1.00, "defense": 1.00, "title": "БЕЗ СКРИПТА"},
    "exp_packet_flood": {"compute": 1.00, "network": 1.30, "defense": 0.85, "title": "PACKET FLOOD v3"},
    "exp_thermal_spike": {"compute": 1.30, "network": 0.85, "defense": 1.00, "title": "THERMAL SPIKE"},
    "exp_ice_shield": {"compute": 0.85, "network": 1.00, "defense": 1.30, "title": "CRYO FIREWALL"},
}


def round1(val: float) -> float:
    return math.floor(val * 10.0 + 0.5) / 10.0


def apply_exploit(vectors: dict[str, float], exploit_id: str) -> dict[str, float]:
    mod = EXPLOIT_MODIFIERS.get(exploit_id, EXPLOIT_MODIFIERS["none"])
    return {
        "compute": round1(float(vectors.get("compute", 1000.0)) * float(mod["compute"])),
        "network": round1(float(vectors.get("network", 1000.0)) * float(mod["network"])),
        "defense": round1(float(vectors.get("defense", 1000.0)) * float(mod["defense"])),
    }


def resolve_hack(
    attacker_vectors: dict[str, float],
    defender_vectors: dict[str, float],
    attacker_elo: int,
    defender_elo: int,
    exploit_id: str,
    base_reward_money: float,
    base_reward_tp: int,
) -> dict[str, Any]:
    """Валидация противостояния 3 векторов («камень-ножницы-бумага») и расчёт ELO (защитник теряет только ELO)."""
    atk = apply_exploit(attacker_vectors, exploit_id)
    def_c = max(1.0, float(defender_vectors.get("compute", 1000.0)))
    def_n = max(1.0, float(defender_vectors.get("network", 1000.0)))
    def_d = max(1.0, float(defender_vectors.get("defense", 1000.0)))

    r1 = atk["compute"] / def_d
    r2 = atk["network"] / def_c
    r3 = atk["defense"] / def_n

    wins = int(r1 >= 1.0) + int(r2 >= 1.0) + int(r3 >= 1.0)
    norm_sum = min(1.6, r1) + min(1.6, r2) + min(1.6, r3)
    breach_pct = min(99, max(12, int(math.floor((norm_sum / 4.8) * 100.0 + 0.5))))
    victory = (wins >= 2) or (wins == 1 and breach_pct >= 68)

    expected = 1.0 / (1.0 + math.pow(10.0, float(defender_elo - attacker_elo) / 400.0))
    actual = 1.0 if victory else 0.0
    raw_elo = int(math.floor(ELO_K_FACTOR * (actual - expected) + 0.5))
    elo_delta = max(6, raw_elo) if victory else min(-6, raw_elo)

    mod_cfg = EXPLOIT_MODIFIERS.get(exploit_id, EXPLOIT_MODIFIERS["none"])
    return {
        "victory": victory,
        "vectors_won": wins,
        "breach_score_pct": breach_pct,
        "elo_delta": elo_delta,
        "defender_elo_delta": -elo_delta,
        "money_delta": base_reward_money if victory else 0.0,
        "tech_points_delta": base_reward_tp if victory else 0,
        "exploit_used": str(mod_cfg["title"]),
        "modified_attacker": atk,
    }
