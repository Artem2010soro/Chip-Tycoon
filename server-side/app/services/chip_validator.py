"""Авторитарный сервис валидации и пересчёта чертежей чипов (100% математический паритет с ChipCalculator + ThermalSolver)."""

from __future__ import annotations

import hashlib
import json
import math
from typing import Any

AMBIENT_TEMP_C: float = 34.0
EMPTY_CELL_COOLING_W: float = 1.2
CORE_HEATSINK_CONTACT_W: float = 3.0

MODULE_SPECS: dict[str, dict[str, float | str]] = {
    "core": {"label": "ЯДРО", "short": "COR", "compute": 1250.0, "mem": 0.0, "watts": 18.0, "heat": 19.0},
    "cache_l1": {"label": "КЭШ L1", "short": "L1", "compute": 320.0, "mem": 45.0, "watts": 5.5, "heat": 5.0},
    "cache_l2": {"label": "КЭШ L2", "short": "L2", "compute": 480.0, "mem": 85.0, "watts": 8.0, "heat": 7.5},
    "mem_ctrl": {"label": "ПАМЯТЬ", "short": "MC", "compute": 180.0, "mem": 160.0, "watts": 9.5, "heat": 8.5},
    "bus": {"label": "ШИНА", "short": "BUS", "compute": 90.0, "mem": 65.0, "watts": 3.0, "heat": 2.2},
    "heatsink": {"label": "ОТВОД", "short": "HS", "compute": 0.0, "mem": 0.0, "watts": 1.0, "heat": -11.5},
}

CLASS_MULTIPLIERS: dict[str, dict[str, float]] = {
    "CPU": {"compute": 1.00, "mem": 1.00, "watts": 1.00, "tdp_base": 95.0, "fab_cost": 120000000.0},
    "GPU": {"compute": 2.35, "mem": 2.10, "watts": 1.85, "tdp_base": 185.0, "fab_cost": 340000000.0},
    "TPU": {"compute": 4.80, "mem": 3.40, "watts": 2.60, "tdp_base": 275.0, "fab_cost": 880000000.0},
}

ORTHO_DIRS: tuple[tuple[int, int], ...] = ((1, 0), (-1, 0), (0, 1), (0, -1))
DIAG_DIRS: tuple[tuple[int, int], ...] = ((1, 1), (1, -1), (-1, 1), (-1, -1))


def round1(val: float) -> float:
    """Детерминированное округление до 0.1, идентичное floor(val * 10 + 0.5) / 10 в GDScript."""
    return math.floor(val * 10.0 + 0.5) / 10.0


def solve_thermal(
    grid_size: int,
    grid_map: dict[tuple[int, int], str],
    class_watts_mult: float,
    tdp_base_watts: float,
    undervolt_mult: float,
    package_tdp_mult: float,
) -> dict[str, Any]:
    """Расчёт тепловыделения, 2D-карты температур (°C) и локального троттлинга чипа."""
    total_cells = grid_size * grid_size
    empty_cells = max(0, total_cells - len(grid_map))
    raw_heat = 10.0

    for (cx, cy), mod in grid_map.items():
        raw_heat += float(MODULE_SPECS[mod]["heat"])
        if mod == "core":
            for dx, dy in ORTHO_DIRS:
                if grid_map.get((cx + dx, cy + dy)) == "heatsink":
                    raw_heat -= CORE_HEATSINK_CONTACT_W

    net_raw_heat = raw_heat - float(empty_cells) * EMPTY_CELL_COOLING_W
    heat_output_w = max(6.0, net_raw_heat * class_watts_mult * undervolt_mult)
    tdp_limit_w = (tdp_base_watts + float(grid_size - 4) * 35.0 * class_watts_mult) * package_tdp_mult

    throttle_pct = 0.0
    if heat_output_w > tdp_limit_w:
        throttle_pct = min(85.0, ((heat_output_w - tdp_limit_w) / max(1.0, heat_output_w)) * 100.0)

    sqrt_w = math.sqrt(class_watts_mult)
    thermal_map: dict[str, float] = {}
    peak_temp = 26.0

    for y in range(grid_size):
        for x in range(grid_size):
            cell_temp = AMBIENT_TEMP_C
            mod_here = grid_map.get((x, y))
            if mod_here is not None:
                cell_temp += float(MODULE_SPECS[mod_here]["heat"]) * 1.85 * sqrt_w * undervolt_mult
            else:
                cell_temp -= 1.5

            for dx, dy in ORTHO_DIRS:
                nmod = grid_map.get((x + dx, y + dy))
                if nmod is not None:
                    cell_temp += float(MODULE_SPECS[nmod]["heat"]) * 0.40 * sqrt_w * undervolt_mult

            for dx, dy in DIAG_DIRS:
                dmod = grid_map.get((x + dx, y + dy))
                if dmod is not None:
                    cell_temp += float(MODULE_SPECS[dmod]["heat"]) * 0.18 * sqrt_w * undervolt_mult

            clamped = round1(min(118.0, max(26.0, cell_temp)))
            thermal_map[f"{x}:{y}"] = clamped
            if clamped > peak_temp:
                peak_temp = clamped

    return {
        "heat_output_watts": round1(heat_output_w),
        "tdp_limit_watts": round1(tdp_limit_w),
        "local_throttling_pct": round1(throttle_pct),
        "peak_cell_temp_c": round1(peak_temp),
        "thermal_map": thermal_map,
    }


def evaluate_chip_blueprint(
    chip_class: str,
    grid_size: int,
    cells: list[dict[str, Any]],
    lab_bonuses: dict[str, int] | None = None,
) -> dict[str, Any]:
    """Полный авторитарный пересчёт чертежа чипа на сервере (нулевое доверие к цифрам клиента)."""
    bonuses = lab_bonuses or {}
    g_size = min(10, max(4, int(grid_size)))
    cls_key = chip_class if chip_class in CLASS_MULTIPLIERS else "CPU"
    cls_cfg = CLASS_MULTIPLIERS[cls_key]

    core_eff_mult = 1.0 + 0.05 * float(int(bonuses.get("core_eff_lvl", 0)))
    cache_syn_extra = 0.03 * float(int(bonuses.get("cache_syn_lvl", 0)))
    undervolt_mult = max(0.50, 1.0 - 0.02 * float(int(bonuses.get("undervolt_lvl", 0))))
    package_tdp_mult = 1.0 + 0.03 * float(int(bonuses.get("package_tdp_lvl", 0)))
    bus_bw_mult = 1.0 + 0.04 * float(int(bonuses.get("bus_bw_lvl", 0)))

    grid_map: dict[tuple[int, int], str] = {}
    for entry in cells:
        cx = int(entry.get("x", -1))
        cy = int(entry.get("y", -1))
        mod = str(entry.get("module", ""))
        if 0 <= cx < g_size and 0 <= cy < g_size and mod in MODULE_SPECS:
            grid_map[(cx, cy)] = mod

    has_bus_on_die = any(m == "bus" for m in grid_map.values())
    active_non_hs = sum(1 for m in grid_map.values() if m != "heatsink")

    base_compute_sum = 0.0
    adj_compute_sum = 0.0
    raw_mem = 40.0
    raw_watts = 12.0
    isolated_blocks = 0

    for y in range(g_size):
        for x in range(g_size):
            mod_opt = grid_map.get((x, y))
            if mod_opt is None:
                continue
            spec = MODULE_SPECS[mod_opt]

            base_c = float(spec["compute"]) * (core_eff_mult if mod_opt == "core" else 1.0)
            cell_c = base_c
            cell_m = float(spec["mem"]) * bus_bw_mult
            raw_watts += float(spec["watts"])
            base_compute_sum += base_c

            if mod_opt == "mem_ctrl":
                on_edge = x == 0 or y == 0 or x == g_size - 1 or y == g_size - 1
                cell_m *= 1.30 if on_edge else 0.85

            non_hs_neighbors = 0
            l1_contacts = 0
            l2_contacts = 0
            core_contacts = 0
            bus_contacts = 0

            for dx, dy in ORTHO_DIRS:
                nmod = grid_map.get((x + dx, y + dy))
                if nmod is None:
                    continue
                if nmod != "heatsink":
                    non_hs_neighbors += 1
                if nmod == "cache_l1":
                    l1_contacts += 1
                elif nmod == "cache_l2":
                    l2_contacts += 1
                elif nmod == "core":
                    core_contacts += 1
                elif nmod == "bus":
                    bus_contacts += 1

            if mod_opt == "core":
                l1_bonus = float(min(3, l1_contacts)) * (0.22 + cache_syn_extra)
                l2_bonus = float(min(3, l2_contacts)) * (0.14 + cache_syn_extra * 0.6666667)
                cluster_bonus = float(min(2, core_contacts)) * 0.05
                raw_watts += float(core_contacts) * 1.0
                cell_c *= 1.0 + l1_bonus + l2_bonus + cluster_bonus

            if bus_contacts > 0 and mod_opt != "heatsink":
                cell_c *= 1.0 + 0.08 * float(min(2, bus_contacts))
                cell_m += 20.0 * float(min(2, bus_contacts)) * bus_bw_mult

            if mod_opt != "heatsink" and active_non_hs > 1 and non_hs_neighbors == 0:
                cell_c *= 0.65
                cell_m *= 0.65
                isolated_blocks += 1

            adj_compute_sum += cell_c
            raw_mem += cell_m

    bus_factor = 0.88 if (active_non_hs >= 4 and not has_bus_on_die) else 1.0
    mult_c = cls_cfg["compute"]
    mult_m = cls_cfg["mem"]
    mult_w = cls_cfg["watts"]

    power_watts = round1(max(10.0, raw_watts * mult_w * undervolt_mult))
    thermal = solve_thermal(
        g_size,
        grid_map,
        mult_w,
        cls_cfg["tdp_base"],
        undervolt_mult,
        package_tdp_mult,
    )
    throttle_pct = float(thermal["local_throttling_pct"])
    pre_throttle_compute = adj_compute_sum * mult_c * bus_factor
    final_compute = round1(pre_throttle_compute * (1.0 - throttle_pct / 100.0))
    final_mem = round1(raw_mem * mult_m)

    adj_bonus_pct = 0.0
    if base_compute_sum > 0.0:
        adj_bonus_pct = round1(((adj_compute_sum * bus_factor - base_compute_sum) / base_compute_sum) * 100.0)

    fab_cost = cls_cfg["fab_cost"] + float(len(grid_map)) * 14000000.0

    return {
        "compute_score": final_compute,
        "memory_bw_gbps": final_mem,
        "power_watts": power_watts,
        "heat_output_watts": float(thermal["heat_output_watts"]),
        "tdp_limit_watts": float(thermal["tdp_limit_watts"]),
        "local_throttling_pct": throttle_pct,
        "adjacency_bonus_pct": adj_bonus_pct,
        "peak_cell_temp_c": float(thermal["peak_cell_temp_c"]),
        "isolated_blocks": isolated_blocks,
        "has_bus": has_bus_on_die,
        "fabrication_cost": fab_cost,
        "thermal_map": thermal["thermal_map"],
    }


def sign_validated_blueprint(chip_class: str, grid_size: int, cells: list[dict[str, Any]], server_utc: int) -> str:
    """Генерирует детерминированную подпись валидированного сервером кристалла."""
    canonical = json.dumps(
        {"c": chip_class, "g": grid_size, "cells": sorted(cells, key=lambda item: (item["y"], item["x"])), "ts": server_utc},
        separators=(",", ":"),
    )
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    return f"sig_v1_{digest[:16]}"
