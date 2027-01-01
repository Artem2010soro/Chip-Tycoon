from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.datacenter import (
    DatacenterMutationResponse,
    DatacenterStateDTO,
    InfraUpgradeItemDTO,
    MountChipRequest,
    PowerAllocationDTO,
    RackSlotDTO,
    ServerRackDTO,
    UpdateAllocationRequest,
    UpgradeInfraRequest,
)

router = APIRouter(prefix="/datacenter", tags=["datacenter"])


def _build_stub_datacenter(allocation: PowerAllocationDTO | None = None) -> DatacenterStateDTO:
    alloc = allocation or PowerAllocationDTO(farm_pct=65, firewall_pct=20, attack_pct=15)
    return DatacenterStateDTO(
        gross_income_per_min=91500000.0,
        electricity_cost_per_min=8500000.0,
        net_income_per_min=83000000.0,
        power_saving_active=False,
        cpu_control_Ghz=3.07,
        memory_bw_gbps=325.0,
        cpu_bottleneck_pct=0.0,
        system_throttling_pct=0.0,
        power_used_kw=4.7,
        power_limit_kw=6.7,
        cooling_used_kw=4.3,
        cooling_limit_kw=6.2,
        hall_temp_c=77.0,
        throttle_temp_c=83.0,
        allocation=alloc,
        allocation_cooldown_until_utc=0,
        racks=[
            ServerRackDTO(
                rack_id="rack_1",
                label="C1",
                unlocked=True,
                load_pct=88,
                slots=[
                    RackSlotDTO(
                        slot_index=0,
                        unlocked=True,
                        chip_id="chip_c1",
                        chip_class="CPU",
                        model_name="ATLAS-C4",
                        compute_score=3850.0,
                        power_watts=95.0,
                    )
                ],
            )
        ],
        upgrades=[
            InfraUpgradeItemDTO(
                upgrade_id="upg_psu_grid",
                category="psu",
                title="ПОДСТАНЦИЯ PSU",
                level=4,
                max_level=20,
                current_label="6.7 kW",
                next_label="8.5 kW",
                description="Расширение лимита питания серверного зала",
                cost_money=240000000.0,
            )
        ],
    )


@router.get("", response_model=ApiResponse[DatacenterStateDTO])
async def get_datacenter_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[DatacenterStateDTO]:
    """Стаб получения телеметрии стоек, PSU, охлаждения и баланса мощностей ЦОД."""
    return ApiResponse.success(data=_build_stub_datacenter(), request_id=x_request_id)


@router.post("/allocation", response_model=ApiResponse[DatacenterMutationResponse])
async def update_allocation_stub(
    body: UpdateAllocationRequest,
) -> ApiResponse[DatacenterMutationResponse]:
    """Стаб смены пропорций Фарм / Firewall / Атака с установкой КД по server_utc."""
    dc = _build_stub_datacenter(allocation=body.payload)
    dc.allocation_cooldown_until_utc = utc_now_ts() + 45
    resp = DatacenterMutationResponse(
        datacenter=dc,
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/upgrade", response_model=ApiResponse[DatacenterMutationResponse])
async def upgrade_datacenter_infra_stub(
    body: UpgradeInfraRequest,
) -> ApiResponse[DatacenterMutationResponse]:
    """Стаб покупки апгрейда стойки, подстанции PSU или чиллера охлаждения."""
    resp = DatacenterMutationResponse(
        datacenter=_build_stub_datacenter(),
        currencies=CurrencyBalances(money=9420000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/mount", response_model=ApiResponse[DatacenterMutationResponse])
async def mount_chip_in_rack_stub(
    body: MountChipRequest,
) -> ApiResponse[DatacenterMutationResponse]:
    """Стаб монтажа созданного чипа со склада в слот серверной стойки."""
    resp = DatacenterMutationResponse(
        datacenter=_build_stub_datacenter(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
