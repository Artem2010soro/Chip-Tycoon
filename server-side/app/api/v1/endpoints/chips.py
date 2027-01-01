"""Роутер Конструктора чипов и авторитарного Chip Validator Service (technical GDD 3.2)."""

from __future__ import annotations

from typing import Any
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.chip import (
    ChipBlueprintPayload,
    ChipItemDTO,
    ChipValidatedMetricsDTO,
    FabricateChipRequest,
    FabricateChipResponse,
    ValidateChipRequest,
)
from app.schemas.common import ApiResponse, CurrencyBalances
from app.services.chip_validator import evaluate_chip_blueprint, sign_validated_blueprint
from app.services.clan_service import sync_player_best_chip_to_clan
from app.services.datacenter_economy import recompute_full_simulation
from app.services.laboratory_service import extract_lab_bonuses, settle_due_lab_timers
from app.services.leaderboard_service import sync_player_leaderboards
from app.services.monetization_service import advance_daily_quest

router = APIRouter(prefix="/chips", tags=["chips"])


def _evaluate_for_state(bp: ChipBlueprintPayload, state: dict[str, Any]) -> tuple[ChipValidatedMetricsDTO, dict[str, Any]]:
    bonuses = extract_lab_bonuses(state["laboratory"])
    raw_cells = [c.model_dump() for c in bp.cells]
    res = evaluate_chip_blueprint(bp.chip_class, bp.grid_size, raw_cells, bonuses)
    dto = ChipValidatedMetricsDTO(
        compute_score=res["compute_score"],
        memory_bw_gbps=res["memory_bw_gbps"],
        power_watts=res["power_watts"],
        heat_output_watts=res["heat_output_watts"],
        tdp_limit_watts=res["tdp_limit_watts"],
        local_throttling_pct=res["local_throttling_pct"],
        adjacency_bonus_pct=max(-50.0, min(500.0, res["adjacency_bonus_pct"])),
        peak_cell_temp_c=res["peak_cell_temp_c"],
    )
    return dto, res


def _raw_chip_to_dto(raw: dict[str, Any]) -> ChipItemDTO:
    metrics = ChipValidatedMetricsDTO(
        compute_score=float(raw.get("compute_score", 0.0)),
        memory_bw_gbps=float(raw.get("memory_bw_gbps", 0.0)),
        power_watts=float(raw.get("power_watts", 10.0)),
        heat_output_watts=float(raw.get("heat_output_watts", 10.0)),
        tdp_limit_watts=max(1.0, float(raw.get("tdp_limit_watts", 95.0))),
        local_throttling_pct=float(raw.get("local_throttling_pct", 0.0)),
        adjacency_bonus_pct=float(raw.get("adjacency_bonus_pct", 0.0)),
        peak_cell_temp_c=max(20.0, float(raw.get("peak_cell_temp_c", 45.0))),
    )
    return ChipItemDTO(
        chip_id=str(raw["chip_id"]),
        signature=str(raw.get("signature", "sig_v1_seed")),
        chip_class=raw["chip_class"],
        model_name=str(raw["model_name"]),
        tech_node=str(raw.get("tech_node", "7NM")),
        grid_size=int(raw.get("grid_size", 4)),
        cells=raw.get("cells", []),
        metrics=metrics,
        compute_score=metrics.compute_score,
        memory_bw_gbps=metrics.memory_bw_gbps,
        power_watts=metrics.power_watts,
        heat_output_watts=metrics.heat_output_watts,
        tdp_limit_watts=metrics.tdp_limit_watts,
        local_throttling_pct=metrics.local_throttling_pct,
        created_utc=int(raw.get("created_utc", utc_now_ts())),
    )


@router.get("/inventory", response_model=ApiResponse[list[ChipItemDTO]])
async def list_chip_inventory_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[list[ChipItemDTO]]:
    """Возвращает подписанные валидированные чипы на складе игрока."""
    async with repo.lock_player_state(player_id) as state:
        items = [_raw_chip_to_dto(c) for c in state.get("chip_inventory", [])]
    return ApiResponse.success(data=items, request_id=x_request_id)


@router.post("/validate", response_model=ApiResponse[ChipValidatedMetricsDTO])
async def validate_chip_blueprint_endpoint(
    body: ValidateChipRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
) -> ApiResponse[ChipValidatedMetricsDTO]:
    """Пересчитывает чертёж чипа с учётом бонусов Лаборатории игрока (без списания средств)."""
    async with repo.lock_player_state(player_id) as state:
        metrics, _ = _evaluate_for_state(body.payload, state)
    return ApiResponse.success(data=metrics, request_id=body.request_id)


@router.post("/fabricate", response_model=ApiResponse[FabricateChipResponse])
async def fabricate_chip_endpoint(
    body: FabricateChipRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[FabricateChipResponse]:
    """Авторитарная валидация открытых технологий игрока, выпуск и подпись чипа (Chip Validator)."""

    async def _run() -> FabricateChipResponse:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            settle_due_lab_timers(state, now_utc)
            bp = body.payload.blueprint
            unlocked_cls = state["chip_designer"].get("unlocked_classes", ["CPU"])
            if bp.chip_class not in unlocked_cls:
                raise HTTPException(
                    status_code=400,
                    detail=f"CLASS_LOCKED: Сначала изучите архитектуру {bp.chip_class} в Лаборатории.",
                )
            max_grid = int(state["chip_designer"].get("max_unlocked_grid", 5))
            if bp.grid_size > max_grid:
                raise HTTPException(
                    status_code=400,
                    detail=f"GRID_LOCKED: Максимальный открытый размер подложки {max_grid}x{max_grid}.",
                )
            if not bp.cells:
                raise HTTPException(status_code=400, detail="EMPTY_BLUEPRINT: Разместите хотя бы один модуль на сетке.")

            metrics, raw_eval = _evaluate_for_state(bp, state)
            fab_cost = float(raw_eval["fabrication_cost"])
            cur = state["currencies"]
            if float(cur["money"]) < fab_cost:
                raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Недостаточно средств на выпуск чипа.")

            raw_cells = [c.model_dump() for c in bp.cells]
            sig = sign_validated_blueprint(bp.chip_class, bp.grid_size, raw_cells, now_utc)
            chip_id = f"chip_{bp.chip_class.lower()}_{body.request_id.hex[:8]}"
            clean_name = bp.model_name.strip()
            chip_record = {
                "chip_id": chip_id,
                "signature": sig,
                "chip_class": bp.chip_class,
                "model_name": clean_name,
                "tech_node": str(state["profile"].get("tech_node_label", "7NM")),
                "grid_size": bp.grid_size,
                "cells": raw_cells,
                "compute_score": metrics.compute_score,
                "memory_bw_gbps": metrics.memory_bw_gbps,
                "power_watts": metrics.power_watts,
                "heat_output_watts": metrics.heat_output_watts,
                "tdp_limit_watts": metrics.tdp_limit_watts,
                "local_throttling_pct": metrics.local_throttling_pct,
                "adjacency_bonus_pct": metrics.adjacency_bonus_pct,
                "peak_cell_temp_c": metrics.peak_cell_temp_c,
                "created_utc": now_utc,
                "location": body.payload.target,
                "blueprint_json": {"schema_version": 1, "cells": raw_cells, "thermal_map": raw_eval["thermal_map"]},
            }

            if body.payload.target == "market":
                free_mslot = next(
                    (s for s in state["market"].get("slots", []) if bool(s.get("unlocked")) and not str(s.get("chip_id") or "")),
                    None,
                )
                if free_mslot is None:
                    raise HTTPException(status_code=400, detail="NO_MARKET_SLOTS: Все торговые слоты Рынка заняты.")
                free_mslot.update({
                    "chip_id": chip_id,
                    "chip_class": bp.chip_class,
                    "model_name": clean_name,
                    "compute_score": metrics.compute_score,
                    "power_watts": metrics.power_watts,
                    "listed_at_utc": now_utc,
                })
            else:
                inv_entry = {k: v for k, v in chip_record.items() if k not in ("location", "blueprint_json")}
                state["chip_inventory"].append(inv_entry)

            cur["money"] = float(cur["money"]) - fab_cost
            state["_new_chips"].append(chip_record)
            state["_tx_logs"].append({
                "request_id": str(body.request_id),
                "action_kind": "fabricate_chip",
                "money_delta": -fab_cost,
                "meta": {"chip_id": chip_id, "chip_class": bp.chip_class},
            })

            state["chip_designer"]["draft_name"] = clean_name
            state["chip_designer"]["draft_cells"] = raw_cells
            state["chip_designer"]["selected_class"] = bp.chip_class
            state["profile"]["best_chip_score"] = max(float(state["profile"]["best_chip_score"]), metrics.compute_score)
            state["profile"]["stats"]["best_chip_score"] = state["profile"]["best_chip_score"]
            state["profile"]["stats"]["chips_released"] = int(state["profile"]["stats"]["chips_released"]) + 1
            if bool(state.get("clan", {}).get("in_clan", False)):
                sync_player_best_chip_to_clan(
                    state["clan"],
                    str(state["profile"]["nickname"]),
                    bp.chip_class,
                    clean_name,
                    metrics.compute_score,
                )
            advance_daily_quest(state, "q_release_chips", 1)
            recompute_full_simulation(state, now_utc)
            await sync_player_leaderboards(redis, state)

            dto_item = _raw_chip_to_dto(chip_record)
            return FabricateChipResponse(
                chip=dto_item,
                target=body.payload.target,
                fabrication_cost=fab_cost,
                currencies=CurrencyBalances.model_validate(cur),
                chip_inventory=state["chip_inventory"],
                chip_designer=state["chip_designer"],
                market=state["market"],
                profile=state["profile"],
                economy=state["economy"],
                clan=state["clan"],
                shop=state["shop"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
