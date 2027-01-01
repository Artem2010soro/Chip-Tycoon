"""Сервис Дата-центра, ленивой экономики (0 тиков в фоне) и 24ч кривой Рынка (100% паритет с GDScript)."""

from __future__ import annotations

import math
from typing import Any

from fastapi import HTTPException

from app.services.chip_validator import round1

PEAK_DURATION_HOURS = 24.0
BASELINE_RETENTION = 0.30
DECAY_TAU_HOURS = 28.0
TREND_PERIOD_SEC = 14 * 86400
AFK_MODAL_THRESHOLD_SEC = 120

BASE_HALL_OVERHEAD_KW = 0.85
ELECTRICITY_RATE_PER_KW_MIN = 1750000.0
FARM_DOLLARS_PER_POWER_MIN = 4900.0
CPU_ACCEL_DRIVE_RATIO = 2.4

TREND_CYCLE: tuple[dict[str, Any], ...] = (
    {
        "trend_id": "trend_ai_efficiency",
        "title": "СПРОС НА ЭНЕРГОЭФФЕКТИВНОСТЬ ИИ",
        "focus_label": "БОНУС +35% ДЛЯ GPU ИЛИ ЭНЕРГОЭФФЕКТИВНЫХ ЧИПОВ (>=48 МОЩЬ/ВТ)",
        "bonus_pct": 35,
        "target_class": "GPU",
    },
    {
        "trend_id": "trend_server_cpu",
        "title": "ДЕФИЦИТ СЕРВЕРНЫХ CPU ДЛЯ VPS",
        "focus_label": "БОНУС +30% НА ВСЕ ПРОЦЕССОРЫ КЛАССА CPU",
        "bonus_pct": 30,
        "target_class": "CPU",
    },
    {
        "trend_id": "trend_tensor_boom",
        "title": "БУМ ОБУЧЕНИЯ БОЛЬШИХ МОДЕЛЕЙ (TPU)",
        "focus_label": "БОНУС +45% ДЛЯ ТЕНЗОРНЫХ УСКОРИТЕЛЕЙ TPU И ЧИПОВ >12K МОЩИ",
        "bonus_pct": 45,
        "target_class": "TPU",
    },
)


def retention_ratio(age_hours: float) -> float:
    h = max(0.0, age_hours)
    if h <= PEAK_DURATION_HOURS:
        return 1.0
    over = h - PEAK_DURATION_HOURS
    val = BASELINE_RETENTION + (1.0 - BASELINE_RETENTION) * math.exp(-over / DECAY_TAU_HOURS)
    return min(1.0, max(BASELINE_RETENTION, val))


def current_trend_for_utc(now_utc: int) -> dict[str, Any]:
    ts = max(1, now_utc)
    bucket = ts // TREND_PERIOD_SEC
    cfg = dict(TREND_CYCLE[bucket % len(TREND_CYCLE)])
    cfg["rotates_at_utc"] = (bucket + 1) * TREND_PERIOD_SEC
    return cfg


def evaluate_market_slot(slot: dict[str, Any], trend: dict[str, Any], now_utc: int) -> None:
    cid = str(slot.get("chip_id") or "")
    if not cid or not bool(slot.get("unlocked", False)):
        slot["income_per_min"] = 0.0
        slot["age_hours"] = 0.0
        slot["retention_pct"] = 100
        slot["trend_matched"] = False
        return

    listed_ts = int(slot.get("listed_at_utc", now_utc))
    age_h = max(0.0, float(now_utc - listed_ts) / 3600.0)
    ret = retention_ratio(age_h)
    cls = str(slot.get("chip_class") or "CPU")
    score = float(slot.get("compute_score", 0.0))
    watts = max(10.0, float(slot.get("power_watts", 90.0)))

    t_cls = str(trend.get("target_class") or "")
    tid = str(trend.get("trend_id") or "")
    matched = (
        (bool(t_cls) and cls == t_cls)
        or (tid == "trend_ai_efficiency" and (score / max(1.0, watts)) >= 48.0)
        or (tid == "trend_tensor_boom" and score >= 12000.0)
    )
    trend_mult = 1.0 + (float(trend.get("bonus_pct", 0)) / 100.0 if matched else 0.0)
    slot["age_hours"] = round1(age_h)
    slot["retention_pct"] = int(math.floor(ret * 100.0 + 0.5))
    slot["trend_matched"] = matched
    slot["income_per_min"] = float(math.floor(score * 2650.0 * ret * trend_mult + 0.5))


def player_clan_share_per_min(clan: dict[str, Any], player_id: str) -> float:
    if not bool(clan.get("in_clan", False)):
        return 0.0
    total_pct = 0
    my_pct = 0
    for m in clan.get("members", []):
        pct = min(100, max(0, int(m.get("income_share_pct", 0))))
        total_pct += pct
        if str(m.get("player_id", "")) == player_id:
            my_pct = pct
    if total_pct > 100 or my_pct <= 0:
        return 0.0
    return float(math.floor(float(clan.get("clan_income_per_min", 0.0)) * (float(my_pct) / 100.0) + 0.5))


def recompute_full_simulation(state: dict[str, Any], now_utc: int) -> None:
    """Авторитарный пересчёт Рынка, боттлнека CPU->GPU/TPU, троттлинга ЦОД и защиты от банкротства."""
    market = state["market"]
    trend = market.get("trend") or {}
    if not trend or now_utc >= int(trend.get("rotates_at_utc", 0)):
        trend = current_trend_for_utc(now_utc)
        market["trend"] = trend

    market_sum = 0.0
    for mslot in market.get("slots", []):
        evaluate_market_slot(mslot, trend, now_utc)
        market_sum += float(mslot.get("income_per_min", 0.0))
    market_sum += player_clan_share_per_min(state.get("clan", {}), str(state["profile"]["player_id"]))

    dc = state["datacenter"]
    eco = state["economy"]
    tariff_lvl = next(
        (int(u.get("level", 0)) for u in dc.get("upgrades", []) if u.get("upgrade_id") == "upg_psu_tariff"),
        0,
    )
    tariff_mult = max(0.45, 1.0 - float(tariff_lvl) * 0.025)

    cpu_compute = 0.0
    accel_compute = 0.0
    chips_watts = 0.0
    cpu_count = 0
    for rack in dc.get("racks", []):
        if not bool(rack.get("unlocked", False)):
            rack["load_pct"] = 0
            continue
        used = 0
        opened = 0
        for slot in rack.get("slots", []):
            if not bool(slot.get("unlocked", False)):
                continue
            opened += 1
            if not str(slot.get("chip_id") or ""):
                continue
            used += 1
            chips_watts += float(slot.get("power_watts", 85.0))
            sc = float(slot.get("compute_score", 0.0))
            if str(slot.get("chip_class") or "CPU") == "CPU":
                cpu_compute += sc
                cpu_count += 1
            else:
                accel_compute += sc
        rack["load_pct"] = int(math.floor(float(used) * 100.0 / float(max(1, opened)) + 0.5))

    bus_ghz = max(2.0, float(dc.get("cpu_control_ghz", 3.07)))
    mem_bw = float(math.floor(140.0 + float(cpu_count) * 95.0 * (bus_ghz / 3.0) + 0.5))
    max_accel = cpu_compute * CPU_ACCEL_DRIVE_RATIO * (bus_ghz / 3.0)
    accel_eff = 1.0
    if accel_compute > 0.0:
        if cpu_compute <= 0.0:
            accel_eff = 0.15
        elif accel_compute > max_accel:
            accel_eff = min(1.0, max(0.15, max_accel / accel_compute))

    cpu_bottleneck_pct = round1((1.0 - accel_eff) * 100.0)
    post_bn_power = cpu_compute + accel_compute * accel_eff

    power_used_kw = round1(BASE_HALL_OVERHEAD_KW + chips_watts / 1000.0)
    cooling_used_kw = round1(power_used_kw * 0.93)
    p_lim = max(0.5, float(eco.get("power_limit_kw", 6.7)))
    c_lim = max(0.5, float(dc.get("cooling_limit_kw", 6.4)))
    infra_eff = min(1.0, max(0.15, min(p_lim / max(0.1, power_used_kw), c_lim / max(0.1, cooling_used_kw))))
    sys_throttle_pct = round1((1.0 - infra_eff) * 100.0)

    throttle_temp = float(eco.get("throttle_temp_c", 83.0))
    hall_temp_c = min(108.0, max(36.0, 44.0 + (cooling_used_kw / c_lim) * (throttle_temp - 44.0)))
    eff_dc_power = float(math.floor(post_bn_power * infra_eff + 0.5))

    alloc = eco.get("allocation") or {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15}
    farm_pct = min(100, max(0, int(alloc.get("farm_pct", 65))))
    fw_pct = min(100 - farm_pct, max(0, int(alloc.get("firewall_pct", 20))))
    atk_pct = 100 - farm_pct - fw_pct

    dc_farm = eff_dc_power * (float(farm_pct) / 100.0) * FARM_DOLLARS_PER_POWER_MIN
    total_gross = float(math.floor(dc_farm + market_sum + 0.5))
    elec_bill = float(math.floor(power_used_kw * ELECTRICITY_RATE_PER_KW_MIN * tariff_mult + 0.5))

    power_saving = False
    net_income = total_gross - elec_bill
    cur_money = float(state["currencies"].get("money", 0.0))
    if net_income < 0.0 and cur_money < abs(net_income):
        power_saving = True
        power_used_kw = round1(power_used_kw * 0.25)
        cooling_used_kw = round1(cooling_used_kw * 0.25)
        hall_temp_c = max(38.0, hall_temp_c - 18.0)
        elec_bill = float(math.floor(elec_bill * 0.25 + 0.5))
        total_gross = float(math.floor(dc_farm * 0.25 + market_sum + 0.5))
        net_income = max(0.0, total_gross - elec_bill)

    atk_scale = 0.35 + 0.65 * (float(atk_pct) / 100.0)
    fw_scale = 0.35 + 0.65 * (float(fw_pct) / 100.0)
    vec_c = float(math.floor(max(800.0, eff_dc_power * 0.42 * atk_scale) + 0.5))
    vec_n = float(math.floor(max(700.0, (eff_dc_power * 0.28 + mem_bw * 4.5) * atk_scale) + 0.5))
    vec_d = float(math.floor(max(750.0, (eff_dc_power * 0.36 + c_lim * 260.0) * fw_scale) + 0.5))

    dc["memory_bw_gbps"] = mem_bw
    dc["cpu_bottleneck_pct"] = cpu_bottleneck_pct
    dc["system_throttling_pct"] = sys_throttle_pct
    dc["cooling_used_kw"] = cooling_used_kw
    eco["power_used_kw"] = power_used_kw
    eco["hall_temp_c"] = round1(hall_temp_c)
    eco["gross_income_per_min"] = total_gross
    eco["electricity_cost_per_min"] = elec_bill
    eco["net_income_per_min"] = net_income
    eco["power_saving_active"] = power_saving

    state["profile"]["datacenter_power"] = eff_dc_power
    state["profile"]["stats"]["datacenter_power"] = eff_dc_power
    state["pvp"]["attack_power"] = vec_c + vec_n
    state["pvp"]["attacker_vectors"] = {"compute": vec_c, "network": vec_n, "defense": vec_d}


def apply_lazy_idle_economy(state: dict[str, Any], now_utc: int, is_bootstrap: bool) -> float:
    """Ленивый расчёт дохода (server_now - last_claim_utc) * net_rate без фоновых тиков сервера."""
    recompute_full_simulation(state, now_utc)
    eco = state["economy"]
    last_claim = int(eco.get("last_claim_utc", now_utc))
    elapsed = min(86400, max(0, now_utc - last_claim))
    eco["last_claim_utc"] = now_utc
    if elapsed <= 0:
        return 0.0

    boost_left = max(0, int(eco.get("boost_seconds_left", 0)) - elapsed)
    eco["boost_seconds_left"] = boost_left
    if boost_left == 0:
        eco["boost_multiplier"] = 1.0

    mult = float(eco.get("boost_multiplier", 1.0))
    minutes = float(elapsed) / 60.0
    gross_total = float(eco.get("gross_income_per_min", 0.0)) * mult * minutes
    elec_total = float(eco.get("electricity_cost_per_min", 0.0)) * minutes
    net_delta = gross_total - elec_total

    if is_bootstrap and elapsed >= AFK_MODAL_THRESHOLD_SEC and net_delta > 0.0:
        state["pending_afk_report"] = {
            "elapsed_sec": elapsed,
            "gross_earned": float(math.floor(gross_total + 0.5)),
            "electricity_paid": float(math.floor(elec_total + 0.5)),
            "net_earned": float(math.floor(net_delta + 0.5)),
            "power_saving_triggered": bool(eco.get("power_saving_active", False)),
        }
        return 0.0

    new_money = float(state["currencies"].get("money", 0.0)) + net_delta
    if new_money < 0.0:
        new_money = 0.0
        eco["power_saving_active"] = True
    state["currencies"]["money"] = new_money
    if net_delta > 0.0:
        state["profile"]["stats"]["total_money_earned"] = float(state["profile"]["stats"].get("total_money_earned", 0.0)) + net_delta
    state["profile"]["stats"]["playtime_seconds"] = int(state["profile"]["stats"].get("playtime_seconds", 0)) + min(elapsed, 60)
    recompute_full_simulation(state, now_utc)
    return max(0.0, net_delta)


def build_datacenter_dto_dict(state: dict[str, Any]) -> dict[str, Any]:
    """Собирает плоский DatacenterStateDTO из срезов datacenter + economy."""
    dc = state["datacenter"]
    eco = state["economy"]
    return {
        "gross_income_per_min": float(eco.get("gross_income_per_min", 0.0)),
        "electricity_cost_per_min": float(eco.get("electricity_cost_per_min", 0.0)),
        "net_income_per_min": max(0.0, float(eco.get("net_income_per_min", 0.0))),
        "power_saving_active": bool(eco.get("power_saving_active", False)),
        "cpu_control_ghz": float(dc.get("cpu_control_ghz", 3.07)),
        "cpu_control_Ghz": float(dc.get("cpu_control_ghz", 3.07)),
        "memory_bw_gbps": float(dc.get("memory_bw_gbps", 325.0)),
        "cpu_bottleneck_pct": float(dc.get("cpu_bottleneck_pct", 0.0)),
        "system_throttling_pct": float(dc.get("system_throttling_pct", 0.0)),
        "power_used_kw": float(eco.get("power_used_kw", 4.7)),
        "power_limit_kw": float(eco.get("power_limit_kw", 6.7)),
        "cooling_used_kw": float(dc.get("cooling_used_kw", 4.3)),
        "cooling_limit_kw": float(dc.get("cooling_limit_kw", 6.4)),
        "hall_temp_c": float(eco.get("hall_temp_c", 77.0)),
        "throttle_temp_c": float(eco.get("throttle_temp_c", 83.0)),
        "allocation": eco.get("allocation") or {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15},
        "allocation_cooldown_until_utc": int(dc.get("allocation_cooldown_until_utc", 0)),
        "racks": [
            {
                **r,
                "slots": [
                    {
                        **s,
                        "chip_id": str(s.get("chip_id") or ""),
                        "chip_class": str(s.get("chip_class") or ""),
                    }
                    for s in r.get("slots", [])
                ],
            }
            for r in dc.get("racks", [])
        ],
        "upgrades": dc.get("upgrades", []),
    }


def apply_dc_upgrade(state: dict[str, Any], upgrade_id: str, now_utc: int) -> None:
    dc = state["datacenter"]
    cur = state["currencies"]
    for upg in dc.get("upgrades", []):
        if str(upg.get("upgrade_id")) != upgrade_id:
            continue
        lvl = int(upg.get("level", 0))
        if lvl >= int(upg.get("max_level", 1)):
            raise HTTPException(status_code=400, detail="MAX_LEVEL: Достигнут максимальный уровень улучшения.")
        cost = float(upg.get("cost_money", 0.0))
        if float(cur["money"]) < cost:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Недостаточно денег для улучшения ЦОД.")

        cur["money"] = float(cur["money"]) - cost
        upg["level"] = lvl + 1
        upg["cost_money"] = float(math.floor(cost * 1.32 + 0.5))
        if upgrade_id == "upg_psu_grid":
            state["economy"]["power_limit_kw"] = round1(float(state["economy"]["power_limit_kw"]) + 1.5)
            upg["current_label"] = f"{state['economy']['power_limit_kw']:.1f} kW"
            upg["next_label"] = f"{state['economy']['power_limit_kw'] + 1.5:.1f} kW"
        elif upgrade_id == "upg_psu_tariff":
            disc = min(55, (lvl + 1) * 3)
            upg["current_label"] = f"-{disc}% СВЕТ"
            upg["next_label"] = f"-{min(55, (lvl + 2) * 3)}% СВЕТ"
        elif upgrade_id == "upg_cool_chiller":
            dc["cooling_limit_kw"] = round1(float(dc["cooling_limit_kw"]) + 1.5)
            upg["current_label"] = f"{dc['cooling_limit_kw']:.1f} kW"
            upg["next_label"] = f"{dc['cooling_limit_kw'] + 1.5:.1f} kW"
        elif upgrade_id == "upg_cool_airflow":
            state["economy"]["throttle_temp_c"] = float(state["economy"]["throttle_temp_c"]) + 2.0
            t_cur = int(state["economy"]["throttle_temp_c"])
            upg["current_label"] = f"ПОРОГ {t_cur}°C"
            upg["next_label"] = f"ПОРОГ {t_cur + 2}°C"
        elif upgrade_id == "upg_rack_expand":
            _unlock_next_rack_slot(dc)
        elif upgrade_id == "upg_bus_clock":
            dc["cpu_control_ghz"] = round(float(dc.get("cpu_control_ghz", 3.07)) + 0.15, 2)
            upg["current_label"] = f"{dc['cpu_control_ghz']:.2f} GHz"
            upg["next_label"] = f"{dc['cpu_control_ghz'] + 0.15:.2f} GHz"
        recompute_full_simulation(state, now_utc)
        return
    raise HTTPException(status_code=404, detail="UPGRADE_NOT_FOUND: Улучшение не найдено.")


def _unlock_next_rack_slot(dc: dict[str, Any]) -> None:
    for rack in dc.get("racks", []):
        if not bool(rack.get("unlocked", False)):
            rack["unlocked"] = True
            for slot in rack.get("slots", []):
                if int(slot.get("slot_index", 0)) <= 1:
                    slot["unlocked"] = True
            return
        for slot in rack.get("slots", []):
            if not bool(slot.get("unlocked", False)):
                slot["unlocked"] = True
                return
