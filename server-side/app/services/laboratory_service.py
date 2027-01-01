"""Сервис Лаборатории и UTC-исследований (technical GDD 3.3, 100% паритет с LabProgressionCalc)."""

from __future__ import annotations

import math
from typing import Any

from fastapi import HTTPException

from app.services.chip_validator import round1
from app.services.datacenter_economy import recompute_full_simulation
from app.services.progression_balance import resolve_tech_node_label


def extract_lab_bonuses(laboratory: dict[str, Any]) -> dict[str, Any]:
    """Извлекает бонусы изученных уровней Лаборатории для Chip Validator."""
    bonuses: dict[str, Any] = {
        "core_eff_lvl": 0,
        "cache_syn_lvl": 0,
        "undervolt_lvl": 0,
        "package_tdp_lvl": 0,
        "bus_bw_lvl": 0,
        "cooling_bonus_kw": 0.0,
        "psu_bonus_kw": 0.0,
    }
    for tech in laboratory.get("technologies", []):
        tid = str(tech.get("tech_id", ""))
        lvl = int(tech.get("level", 0))
        if tid == "tech_inf_cores":
            bonuses["core_eff_lvl"] = lvl
        elif tid == "tech_cache_l3":
            bonuses["cache_syn_lvl"] = lvl
        elif tid == "tech_inf_undervolt":
            bonuses["undervolt_lvl"] = lvl
        elif tid == "tech_inf_tdp":
            bonuses["package_tdp_lvl"] = lvl
        elif tid == "tech_immersion_cool":
            bonuses["cooling_bonus_kw"] = float(lvl) * 1.2
        elif tid == "tech_hv_substation":
            bonuses["psu_bonus_kw"] = float(lvl) * 1.4
    return bonuses


def settle_due_lab_timers(state: dict[str, Any], now_utc: int) -> None:
    """Автоматически завершает исследования, у которых ends_utc <= server_utc."""
    for slot in state.get("laboratory", {}).get("slots", []):
        active_id = str(slot.get("active_tech_id") or "")
        ends_utc = int(slot.get("ends_utc", 0))
        if active_id and ends_utc > 0 and now_utc >= ends_utc:
            complete_lab_slot(state, slot, now_utc)


def complete_lab_slot(state: dict[str, Any], slot: dict[str, Any], now_utc: int) -> None:
    tid = str(slot.get("active_tech_id") or "")
    for tech in state["laboratory"].get("technologies", []):
        if str(tech.get("tech_id")) == tid:
            _apply_completed_tech(state, tech)
            break
    slot["active_tech_id"] = ""
    slot["active_title"] = ""
    slot["started_utc"] = 0
    slot["ends_utc"] = 0
    slot["instant_finish_crystals"] = 0
    state["profile"]["stats"]["researches_completed"] = int(state["profile"]["stats"].get("researches_completed", 0)) + 1
    recompute_full_simulation(state, now_utc)


def _apply_completed_tech(state: dict[str, Any], tech: dict[str, Any]) -> None:
    tid = str(tech.get("tech_id", ""))
    new_lvl = int(tech.get("level", 0)) + 1
    max_l = int(tech.get("max_level", 0))
    tech["level"] = new_lvl
    tech["in_progress"] = False

    if max_l == 0 or new_lvl < max_l:
        tech["cost_money"] = float(math.floor(float(tech.get("cost_money", 100000000.0)) * 1.26 + 0.5))
        tech["duration_sec"] = int(math.floor(float(tech.get("duration_sec", 600)) * 1.12 + 0.5))

    if tid == "tech_tpu_arch":
        unlocked = state["chip_designer"].setdefault("unlocked_classes", ["CPU", "GPU"])
        if "TPU" not in unlocked:
            unlocked.append("TPU")
        tech["current_effect"] = "TPU ОТКРЫТ"
        tech["next_effect"] = ""
        _sync_profile_tech_node(state)
    elif tid == "tech_cache_l3":
        tech["current_effect"] = f"+{12 + new_lvl * 6}% СОСЕДСТВО"
        tech["next_effect"] = f"+{12 + (new_lvl + 1) * 6}% СОСЕДСТВО"
    elif tid == "tech_die_6x6":
        next_g = min(7, max(4, 4 + new_lvl))
        state["chip_designer"]["max_unlocked_grid"] = max(int(state["chip_designer"].get("max_unlocked_grid", 5)), next_g)
        tech["current_effect"] = f"СЕТКА {next_g}×{next_g}"
        tech["next_effect"] = f"СЕТКА {next_g + 1}×{next_g + 1}" if next_g < 7 else "МАКС 7×7"
        _sync_profile_tech_node(state)
    elif tid == "tech_market_slot":
        _unlock_or_add_market_slot(state["market"])
        open_cnt = sum(1 for s in state["market"].get("slots", []) if bool(s.get("unlocked", False)))
        tech["current_effect"] = f"{open_cnt} СЛОТА РЫНКА"
        tech["next_effect"] = f"{open_cnt + 1} СЛОТА РЫНКА"
    elif tid == "tech_immersion_cool":
        state["datacenter"]["cooling_limit_kw"] = round1(float(state["datacenter"].get("cooling_limit_kw", 6.4)) + 1.4)
        tech["current_effect"] = f"+{new_lvl * 15 + 10}% ОТВОД"
        tech["next_effect"] = f"+{(new_lvl + 1) * 15 + 10}% ОТВОД"
    elif tid == "tech_hv_substation":
        state["economy"]["power_limit_kw"] = round1(float(state["economy"].get("power_limit_kw", 6.7)) + 1.6)
        tech["current_effect"] = f"+{new_lvl * 15}% ЛИМИТ PSU"
        tech["next_effect"] = f"+{(new_lvl + 1) * 15}% ЛИМИТ PSU"
    elif tid == "tech_inf_cores":
        tech["current_effect"] = f"+{new_lvl * 5}%"
        tech["next_effect"] = f"+{(new_lvl + 1) * 5}%"
    elif tid == "tech_inf_undervolt":
        tech["current_effect"] = f"-{min(50, new_lvl * 2)}% Вт"
        tech["next_effect"] = f"-{min(50, (new_lvl + 1) * 2)}% Вт"
    elif tid == "tech_inf_tdp":
        tech["current_effect"] = f"+{new_lvl * 3}% TDP"
        tech["next_effect"] = f"+{(new_lvl + 1) * 3}% TDP"


def _sync_profile_tech_node(state: dict[str, Any]) -> None:
    cd = state.get("chip_designer", {})
    node_lbl = resolve_tech_node_label(
        int(cd.get("max_unlocked_grid", 5)),
        list(cd.get("unlocked_classes", ["CPU", "GPU"])),
    )
    if "profile" in state:
        state["profile"]["tech_node_label"] = node_lbl
        if isinstance(state["profile"].get("stats"), dict):
            state["profile"]["stats"]["max_tech_node"] = node_lbl


def _unlock_or_add_market_slot(market: dict[str, Any]) -> None:
    slots = market.setdefault("slots", [])
    for mslot in slots:
        if not bool(mslot.get("unlocked", False)):
            mslot["unlocked"] = True
            mslot["required_tech_label"] = ""
            return
    slots.append({
        "slot_index": len(slots) + 1,
        "unlocked": True,
        "required_tech_label": "",
        "chip_id": "",
        "chip_class": "",
        "model_name": "",
        "compute_score": 0.0,
        "power_watts": 0.0,
        "listed_at_utc": 0,
        "age_hours": 0.0,
        "retention_pct": 100,
        "trend_matched": False,
        "income_per_min": 0.0,
    })


def start_research(state: dict[str, Any], tech_id: str, now_utc: int) -> None:
    settle_due_lab_timers(state, now_utc)
    lab = state["laboratory"]
    cur = state["currencies"]
    free_slot = next(
        (s for s in lab.get("slots", []) if bool(s.get("unlocked", False)) and not str(s.get("active_tech_id") or "")),
        None,
    )
    if free_slot is None:
        raise HTTPException(status_code=400, detail="NO_FREE_LAB_SLOT: Все открытые слоты исследований заняты.")

    for tech in lab.get("technologies", []):
        if str(tech.get("tech_id")) != tech_id:
            continue
        if bool(tech.get("in_progress", False)):
            raise HTTPException(status_code=400, detail="ALREADY_RUNNING: Исследование уже изучается.")
        max_l = int(tech.get("max_level", 0))
        if max_l > 0 and int(tech.get("level", 0)) >= max_l:
            raise HTTPException(status_code=400, detail="TECH_MAXED: Технология полностью изучена.")
        c_money = float(tech.get("cost_money", 0.0))
        c_tp = int(tech.get("cost_tech_points", 0))
        if float(cur["money"]) < c_money or int(cur["tech_points"]) < c_tp:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_RESOURCES: Недостаточно денег или очков технологий.")

        cur["money"] = float(cur["money"]) - c_money
        cur["tech_points"] = int(cur["tech_points"]) - c_tp
        dur = int(tech.get("duration_sec", 600))
        tech["in_progress"] = True
        free_slot["active_tech_id"] = tech_id
        free_slot["active_title"] = str(tech.get("title", ""))
        free_slot["started_utc"] = now_utc
        free_slot["ends_utc"] = now_utc + dur
        free_slot["instant_finish_crystals"] = max(5, int(math.ceil(float(dur) / 90.0)))
        return
    raise HTTPException(status_code=404, detail="TECH_NOT_FOUND: Исследование не найдено.")


def speedup_research(state: dict[str, Any], slot_index: int, mode: str, now_utc: int) -> None:
    settle_due_lab_timers(state, now_utc)
    lab = state["laboratory"]
    cur = state["currencies"]
    for slot in lab.get("slots", []):
        if int(slot.get("slot_index", 0)) != slot_index or not str(slot.get("active_tech_id") or ""):
            continue
        if mode == "rewarded_ad":
            slot["ends_utc"] = int(slot.get("ends_utc", now_utc)) - 900
            if int(slot["ends_utc"]) <= now_utc:
                complete_lab_slot(state, slot, now_utc)
            return
        gem_cost = int(slot.get("instant_finish_crystals", 10))
        if int(cur["crystals"]) < gem_cost:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов.")
        cur["crystals"] = int(cur["crystals"]) - gem_cost
        complete_lab_slot(state, slot, now_utc)
        return
    raise HTTPException(status_code=400, detail="SLOT_IDLE: Слот исследования пуст.")


def unlock_lab_slot(state: dict[str, Any], slot_index: int) -> None:
    cur = state["currencies"]
    for slot in state["laboratory"].get("slots", []):
        if int(slot.get("slot_index", 0)) == slot_index and not bool(slot.get("unlocked", False)):
            cost = int(slot.get("unlock_cost_crystals", 120))
            if int(cur["crystals"]) < cost:
                raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов.")
            cur["crystals"] = int(cur["crystals"]) - cost
            slot["unlocked"] = True
            return
    raise HTTPException(status_code=400, detail="SLOT_ALREADY_OPEN: Слот уже открыт.")
