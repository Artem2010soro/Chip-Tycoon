from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.laboratory import (
    LaboratoryMutationResponse,
    LaboratoryStateDTO,
    ResearchNodeDTO,
    ResearchSlotDTO,
    SpeedupResearchRequest,
    StartResearchRequest,
    UnlockLabSlotRequest,
)

router = APIRouter(prefix="/laboratory", tags=["laboratory"])


def _build_stub_lab() -> LaboratoryStateDTO:
    now = utc_now_ts()
    return LaboratoryStateDTO(
        slots=[
            ResearchSlotDTO(
                slot_index=1,
                unlocked=True,
                active_tech_id="tech_core_eff",
                active_title="ЭФФЕКТИВНОСТЬ ЯДЕР",
                started_utc=now - 300,
                ends_utc=now + 980,
                instant_finish_crystals=18,
            ),
            ResearchSlotDTO(slot_index=2, unlocked=True),
            ResearchSlotDTO(slot_index=3, unlocked=False, unlock_cost_crystals=400),
        ],
        technologies=[
            ResearchNodeDTO(
                tech_id="tech_unlock_gpu",
                category="chips_modules",
                title="АРХИТЕКТУРА GPU",
                level=0,
                max_level=1,
                current_effect="ЗАКРЫТО",
                next_effect="ОТКРЫВАЕТ GPU",
                description="Тензорно-шейдерные блоки для ИИ-хостинга в ЦОД",
                duration_sec=1800,
                cost_money=450000000.0,
                cost_tech_points=10,
            )
        ],
    )


@router.get("", response_model=ApiResponse[LaboratoryStateDTO])
async def get_laboratory_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[LaboratoryStateDTO]:
    """Стаб получения активных UTC-слотов и дерева технологий Лаборатории."""
    return ApiResponse.success(data=_build_stub_lab(), request_id=x_request_id)


@router.post("/start", response_model=ApiResponse[LaboratoryMutationResponse])
async def start_research_stub(
    body: StartResearchRequest,
) -> ApiResponse[LaboratoryMutationResponse]:
    """Стаб старта исследования по серверному времени server_utc."""
    resp = LaboratoryMutationResponse(
        laboratory=_build_stub_lab(),
        currencies=CurrencyBalances(money=9210000000.0, crystals=251, tech_points=25),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/speedup", response_model=ApiResponse[LaboratoryMutationResponse])
async def speedup_research_stub(
    body: SpeedupResearchRequest,
) -> ApiResponse[LaboratoryMutationResponse]:
    """Стаб мгновенного завершения исследования за Кристаллы либо скипа за Rewarded Ad."""
    resp = LaboratoryMutationResponse(
        laboratory=_build_stub_lab(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=233, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/unlock-slot", response_model=ApiResponse[LaboratoryMutationResponse])
async def unlock_lab_slot_stub(
    body: UnlockLabSlotRequest,
) -> ApiResponse[LaboratoryMutationResponse]:
    """Стаб открытия дополнительного потока исследований за Кристаллы."""
    resp = LaboratoryMutationResponse(
        laboratory=_build_stub_lab(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=151, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
