from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.chip import (
    ChipBlueprintPayload,
    ChipItemDTO,
    ChipValidatedMetricsDTO,
    FabricateChipRequest,
    FabricateChipResponse,
    ValidateChipRequest,
)
from app.schemas.common import ApiResponse, CurrencyBalances

router = APIRouter(prefix="/chips", tags=["chips"])


def _compute_stub_metrics(bp: ChipBlueprintPayload) -> ChipValidatedMetricsDTO:
    cell_count = max(1, len(bp.cells))
    mult = {"CPU": 1.0, "GPU": 2.4, "TPU": 5.2}[bp.chip_class]
    power_w = round(18.0 + cell_count * 9.5 * mult, 1)
    tdp_w = round(65.0 + bp.grid_size * 18.0 * mult, 1)
    throttle = round(max(0.0, (power_w - tdp_w) / max(1.0, power_w) * 100.0), 1)
    return ChipValidatedMetricsDTO(
        compute_score=round(cell_count * 620.0 * mult * (1.0 - throttle / 100.0), 1),
        memory_bw_gbps=round(120.0 + cell_count * 24.0 * mult, 1),
        power_watts=power_w,
        heat_output_watts=round(power_w * 0.92, 1),
        tdp_limit_watts=tdp_w,
        local_throttling_pct=throttle,
        adjacency_bonus_pct=18.0,
        peak_cell_temp_c=round(56.0 + cell_count * 2.1, 1),
    )


@router.get("/inventory", response_model=ApiResponse[list[ChipItemDTO]])
async def list_chip_inventory_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[list[ChipItemDTO]]:
    """Стаб получения списка валидированных чипов на складе игрока."""
    sample_bp = ChipBlueprintPayload(chip_class="CPU", model_name="ATLAS-C4", grid_size=4, cells=[])
    item = ChipItemDTO(
        chip_id="chip_atlas_c4",
        signature="sig_stub_7nm_001",
        chip_class="CPU",
        model_name="ATLAS-C4",
        tech_node="7NM",
        grid_size=4,
        cells=[],
        metrics=_compute_stub_metrics(sample_bp),
        created_utc=utc_now_ts(),
    )
    return ApiResponse.success(data=[item], request_id=x_request_id)


@router.post("/validate", response_model=ApiResponse[ChipValidatedMetricsDTO])
async def validate_chip_blueprint_stub(
    body: ValidateChipRequest,
) -> ApiResponse[ChipValidatedMetricsDTO]:
    """Стаб серверного Chip Validator (пересчёт характеристик, тепла и локального троттлинга)."""
    metrics = _compute_stub_metrics(body.payload)
    return ApiResponse.success(data=metrics, request_id=body.request_id)


@router.post("/fabricate", response_model=ApiResponse[FabricateChipResponse])
async def fabricate_chip_stub(body: FabricateChipRequest) -> ApiResponse[FabricateChipResponse]:
    """Стаб выпуска спроектированного чипа на Рынок или на склад Дата-центра."""
    bp = body.payload.blueprint
    metrics = _compute_stub_metrics(bp)
    item = ChipItemDTO(
        chip_id=f"chip_{bp.chip_class.lower()}_{utc_now_ts()}",
        signature=f"sig_{body.request_id.hex[:12]}",
        chip_class=bp.chip_class,
        model_name=bp.model_name,
        tech_node="7NM",
        grid_size=bp.grid_size,
        cells=bp.cells,
        metrics=metrics,
        created_utc=utc_now_ts(),
    )
    resp = FabricateChipResponse(
        chip=item,
        target=body.payload.target,
        fabrication_cost=125000000.0,
        currencies=CurrencyBalances(money=9535000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
