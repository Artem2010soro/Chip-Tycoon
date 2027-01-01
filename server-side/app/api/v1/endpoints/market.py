from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.market import (
    GlobalMarketTrendDTO,
    ListChipOnMarketRequest,
    MarketMutationResponse,
    MarketSlotDTO,
    MarketStateDTO,
    UnlistMarketSlotRequest,
)

router = APIRouter(prefix="/market", tags=["market"])


def _build_stub_market() -> MarketStateDTO:
    now = utc_now_ts()
    return MarketStateDTO(
        trend=GlobalMarketTrendDTO(
            trend_id="trend_green_ai",
            title="СПРОС НА ЭНЕРГОЭФФЕКТИВНОСТЬ",
            focus_label="НИЗКИЙ TDP · ИИ-ИНФЕРЕНС",
            bonus_pct=35,
            target_class="CPU",
            rotates_at_utc=now + 11 * 86400,
        ),
        slots=[
            MarketSlotDTO(
                slot_index=1,
                unlocked=True,
                chip_id="chip_m1",
                chip_class="CPU",
                model_name="VEGA-4X",
                compute_score=4620.0,
                power_watts=78.0,
                listed_at_utc=now - 6 * 3600,
                age_hours=6.0,
                retention_pct=100,
                trend_matched=True,
                income_per_min=24500000.0,
            ),
            MarketSlotDTO(slot_index=2, unlocked=True),
            MarketSlotDTO(
                slot_index=3,
                unlocked=False,
                required_tech_label="ЛАБОРАТОРИЯ: ТОРГОВЫЙ ШЛЮЗ II",
            ),
        ],
    )


@router.get("", response_model=ApiResponse[MarketStateDTO])
async def get_market_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[MarketStateDTO]:
    """Стаб получения 2-недельного глобального тренда и торговых слотов Рынка."""
    return ApiResponse.success(data=_build_stub_market(), request_id=x_request_id)


@router.post("/list", response_model=ApiResponse[MarketMutationResponse])
async def list_chip_on_market_stub(
    body: ListChipOnMarketRequest,
) -> ApiResponse[MarketMutationResponse]:
    """Стаб выставления чипа в торговый слот Рынка."""
    resp = MarketMutationResponse(
        market=_build_stub_market(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/unlist", response_model=ApiResponse[MarketMutationResponse])
async def unlist_market_slot_stub(
    body: UnlistMarketSlotRequest,
) -> ApiResponse[MarketMutationResponse]:
    """Стаб снятия устаревшего чипа с продажи для освобождения слота."""
    resp = MarketMutationResponse(
        market=_build_stub_market(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
