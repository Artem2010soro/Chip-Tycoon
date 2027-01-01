from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.chip import (
    ChipBlueprintPayload,
    ChipCellDTO,
    ChipItemDTO,
    ChipValidatedMetricsDTO,
    FabricateChipRequest,
    FabricateChipResponse,
    ValidateChipRequest,
)
from app.schemas.common import ApiResponse, CurrencyBalances
from app.services.chip_validator import evaluate_chip_blueprint, sign_validated_blueprint

router = APIRouter(prefix="/chips", tags=["chips"])


def _evaluate_to_dto(bp: ChipBlueprintPayload) -> tuple[ChipValidatedMetricsDTO, float]:
    raw_cells = [c.model_dump() for c in bp.cells]
    res = evaluate_chip_blueprint(bp.chip_class, bp.grid_size, raw_cells)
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
    return dto, float(res["fabrication_cost"])


@router.get("/inventory", response_model=ApiResponse[list[ChipItemDTO]])
async def list_chip_inventory_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[list[ChipItemDTO]]:
    """Получение списка валидированных чипов на складе игрока."""
    sample_cells = [
        ChipCellDTO(x=0, y=0, module="mem_ctrl"),
        ChipCellDTO(x=1, y=0, module="bus"),
        ChipCellDTO(x=1, y=1, module="core"),
        ChipCellDTO(x=2, y=1, module="cache_l1"),
    ]
    sample_bp = ChipBlueprintPayload(chip_class="CPU", model_name="ATLAS-C4", grid_size=4, cells=sample_cells)
    metrics, _ = _evaluate_to_dto(sample_bp)
    now = utc_now_ts()
    item = ChipItemDTO(
        chip_id="chip_atlas_c4",
        signature=sign_validated_blueprint("CPU", 4, [c.model_dump() for c in sample_cells], now),
        chip_class="CPU",
        model_name="ATLAS-C4",
        tech_node="7NM",
        grid_size=4,
        cells=sample_cells,
        metrics=metrics,
        created_utc=now,
    )
    return ApiResponse.success(data=[item], request_id=x_request_id)


@router.post("/validate", response_model=ApiResponse[ChipValidatedMetricsDTO])
async def validate_chip_blueprint_endpoint(
    body: ValidateChipRequest,
) -> ApiResponse[ChipValidatedMetricsDTO]:
    """Авторитарный пересчёт характеристик, тепловой карты и локального троттлинга (Chip Validator)."""
    metrics, _ = _evaluate_to_dto(body.payload)
    return ApiResponse.success(data=metrics, request_id=body.request_id)


@router.post("/fabricate", response_model=ApiResponse[FabricateChipResponse])
async def fabricate_chip_endpoint(body: FabricateChipRequest) -> ApiResponse[FabricateChipResponse]:
    """Выпуск спроектированного чипа с серверным пересчётом и криптографической подписью."""
    bp = body.payload.blueprint
    metrics, fab_cost = _evaluate_to_dto(bp)
    now = utc_now_ts()
    sig = sign_validated_blueprint(bp.chip_class, bp.grid_size, [c.model_dump() for c in bp.cells], now)
    item = ChipItemDTO(
        chip_id=f"chip_{bp.chip_class.lower()}_{now}",
        signature=sig,
        chip_class=bp.chip_class,
        model_name=bp.model_name,
        tech_node="7NM",
        grid_size=bp.grid_size,
        cells=bp.cells,
        metrics=metrics,
        created_utc=now,
    )
    resp = FabricateChipResponse(
        chip=item,
        target=body.payload.target,
        fabrication_cost=fab_cost,
        currencies=CurrencyBalances(money=max(0.0, 9660000000.0 - fab_cost), crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
