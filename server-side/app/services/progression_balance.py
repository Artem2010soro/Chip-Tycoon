"""Аналитика и верификация кривой прогрессии CPU -> GPU -> TPU (100% паритет с ProgressionBalanceCalc)."""

from __future__ import annotations

from typing import Any

from app.services.chip_validator import evaluate_chip_blueprint, round1

FARM_DOLLARS_PER_POWER_MIN: float = 4900.0
MARKET_DOLLARS_PER_SCORE_MIN: float = 2650.0


def resolve_tech_node_label(max_unlocked_grid: int, unlocked_classes: list[str]) -> str:
    """Определяет литографический техпроцесс 14NM -> 7NM -> 5NM -> 3NM -> 2NM."""
    g = min(10, max(4, int(max_unlocked_grid)))
    has_tpu = "TPU" in unlocked_classes
    if g >= 7 and has_tpu:
        return "2NM"
    if g >= 7:
        return "3NM"
    if g == 6:
        return "5NM"
    if g == 5:
        return "7NM"
    return "14NM"


def estimate_chip_payback_minutes(
    fabrication_cost: float,
    compute_score: float,
    target: str = "datacenter",
    farm_pct: int = 65,
    trend_bonus_pct: int = 0,
) -> float:
    """Оценивает время окупаемости выпуска кристалла (в минутах) для ЦОД или Рынка."""
    safe_cost = max(0.0, float(fabrication_cost))
    safe_score = max(1.0, float(compute_score))
    if target == "market":
        trend_mult = 1.0 + max(0.0, float(trend_bonus_pct)) / 100.0
        gross_per_min = safe_score * MARKET_DOLLARS_PER_SCORE_MIN * trend_mult
    else:
        eff_farm = float(min(100, max(15, int(farm_pct)))) / 100.0
        gross_per_min = safe_score * eff_farm * FARM_DOLLARS_PER_POWER_MIN
    return round1(safe_cost / max(1.0, gross_per_min))


def sum_infinite_levels(laboratory: dict[str, Any]) -> int:
    """Считает суммарный уровень бесконечных процентных технологий Лаборатории."""
    total = 0
    for tech in laboratory.get("technologies", []):
        if isinstance(tech, dict) and int(tech.get("max_level", 0)) == 0:
            total += max(0, int(tech.get("level", 0)))
    return total


def evaluate_progression_stage(
    unlocked_classes: list[str],
    max_unlocked_grid: int,
    dc_power: float,
    cpu_bottleneck_pct: float,
    system_throttling_pct: float,
    infinite_levels_sum: int,
) -> dict[str, str]:
    """Классифицирует текущую фазу прогрессии и формирует инженерную подсказку по узкому месту."""
    has_gpu = "GPU" in unlocked_classes
    has_tpu = "TPU" in unlocked_classes
    node_lbl = resolve_tech_node_label(max_unlocked_grid, unlocked_classes)

    phase_id = "early_cpu"
    phase_label = "ФАЗА I · КРЕМНИЙ CPU"
    if has_tpu:
        phase_id = "endgame_tpu"
        phase_label = f"ФАЗА III · ЭНДГЕЙМ TPU ({node_lbl})"
    elif has_gpu and float(dc_power) >= 8000.0:
        phase_id = "mid_gpu"
        phase_label = f"ФАЗА II · ГИБРИД GPU ({node_lbl})"

    clamped_g = min(7, max(4, int(max_unlocked_grid)))
    advisor_code = "BALANCED_GROWTH"
    advisor_hint = f"Баланс в норме · Проектируйте чипы {clamped_g}×{clamped_g} и расширяйте стойки ЦОД"

    if float(cpu_bottleneck_pct) >= 5.0:
        bn = int(round(float(cpu_bottleneck_pct)))
        advisor_code = "CPU_BOTTLENECK"
        advisor_hint = f"Боттлнек CPU (-{bn}%): смонтируйте управляющий CPU или качайте Шину GHz"
    elif float(system_throttling_pct) >= 5.0:
        th = int(round(float(system_throttling_pct)))
        advisor_code = "INFRA_THROTTLE"
        advisor_hint = f"Системный троттлинг (-{th}%): усильте PSU (кВт) или Крио-чиллер зала"
    elif not has_tpu:
        advisor_code = "RESEARCH_TPU"
        advisor_hint = "Цель мидгейма: изучите Архитектуру TPU и Подложку 6×6..7×7 в Лаборатории"
    else:
        inf_lvl = max(0, int(infinite_levels_sum))
        advisor_code = "ENDGAME_INFINITE"
        advisor_hint = f"Эндгейм {node_lbl}: бесконечные техн. Σ{inf_lvl} ур. · усиливайте пул Кланового ЦОД"

    return {
        "phase_id": phase_id,
        "phase_label": phase_label,
        "tech_node_label": node_lbl,
        "advisor_code": advisor_code,
        "advisor_hint": advisor_hint,
    }


def simulate_reference_progression_tiers() -> list[dict[str, Any]]:
    """Эталонная проверка 3 фаз прогрессии (Early CPU 4x4 -> Mid GPU 5x5 -> Endgame TPU 7x7)."""
    early_cells = [
        {"x": 0, "y": 0, "module": "mem_ctrl"},
        {"x": 1, "y": 0, "module": "bus"},
        {"x": 2, "y": 0, "module": "bus"},
        {"x": 1, "y": 1, "module": "core"},
        {"x": 2, "y": 1, "module": "cache_l1"},
        {"x": 1, "y": 2, "module": "cache_l1"},
        {"x": 2, "y": 2, "module": "core"},
        {"x": 0, "y": 2, "module": "heatsink"},
    ]
    mid_cells = early_cells + [
        {"x": 3, "y": 1, "module": "core"},
        {"x": 3, "y": 2, "module": "cache_l2"},
        {"x": 3, "y": 3, "module": "heatsink"},
        {"x": 4, "y": 0, "module": "mem_ctrl"},
    ]
    end_cells = mid_cells + [
        {"x": 4, "y": 2, "module": "core"},
        {"x": 4, "y": 3, "module": "cache_l1"},
        {"x": 5, "y": 2, "module": "core"},
        {"x": 5, "y": 3, "module": "heatsink"},
        {"x": 6, "y": 0, "module": "mem_ctrl"},
        {"x": 2, "y": 4, "module": "bus"},
        {"x": 3, "y": 4, "module": "core"},
        {"x": 4, "y": 4, "module": "heatsink"},
    ]

    t1 = evaluate_chip_blueprint("CPU", 4, early_cells, {"core_eff_lvl": 0})
    t2 = evaluate_chip_blueprint("GPU", 5, mid_cells, {"core_eff_lvl": 10, "undervolt_lvl": 8, "package_tdp_lvl": 10})
    t3 = evaluate_chip_blueprint("TPU", 7, end_cells, {"core_eff_lvl": 25, "cache_syn_lvl": 5, "undervolt_lvl": 18, "package_tdp_lvl": 22})

    return [
        {"tier": "early_cpu", "eval": t1, "roi_min": estimate_chip_payback_minutes(t1["fabrication_cost"], t1["compute_score"])},
        {"tier": "mid_gpu", "eval": t2, "roi_min": estimate_chip_payback_minutes(t2["fabrication_cost"], t2["compute_score"])},
        {"tier": "endgame_tpu", "eval": t3, "roi_min": estimate_chip_payback_minutes(t3["fabrication_cost"], t3["compute_score"])},
    ]
