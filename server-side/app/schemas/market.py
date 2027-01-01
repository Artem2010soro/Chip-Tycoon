from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.chip import ChipClass
from app.schemas.common import BaseActionRequest, CurrencyBalances


class GlobalMarketTrendDTO(BaseModel):
    """Двухнедельный глобальный рыночный тренд, единый для всех игроков."""

    trend_id: str
    title: str
    focus_label: str
    bonus_pct: int = Field(..., ge=0, le=200)
    target_class: ChipClass | Literal[""] = ""
    rotates_at_utc: int


class MarketSlotDTO(BaseModel):
    """Торговый слот открытого Рынка с параметрами 24-часовой кривой устаревания."""

    slot_index: int = Field(..., ge=1, le=10)
    unlocked: bool = True
    required_tech_label: str = ""
    chip_id: str = ""
    chip_class: ChipClass | Literal[""] = ""
    model_name: str = ""
    compute_score: float = Field(default=0.0, ge=0.0)
    power_watts: float = Field(default=0.0, ge=0.0)
    listed_at_utc: int = 0
    age_hours: float = Field(default=0.0, ge=0.0)
    retention_pct: int = Field(default=100, ge=20, le=100)
    trend_matched: bool = False
    income_per_min: float = Field(default=0.0, ge=0.0)


class MarketStateDTO(BaseModel):
    """Срез экрана Рынка: активный 14-дневный тренд и торговые слоты игрока."""

    trend: GlobalMarketTrendDTO
    slots: list[MarketSlotDTO] = Field(default_factory=list)


class ListChipOnMarketPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    slot_index: int = Field(..., ge=1, le=10)
    chip_id: str = Field(..., min_length=2, max_length=64)


class ListChipOnMarketRequest(BaseActionRequest):
    """Идемпотентный запрос выставления валидированного чипа со склада в торговый слот."""

    payload: ListChipOnMarketPayload


class UnlistMarketSlotPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    slot_index: int = Field(..., ge=1, le=10)


class UnlistMarketSlotRequest(BaseActionRequest):
    """Идемпотентный запрос снятия устаревшей модели чипа с продажи."""

    payload: UnlistMarketSlotPayload


class MarketMutationResponse(BaseModel):
    """Ответ обновления торговых слотов Рынка."""

    market: MarketStateDTO
    currencies: CurrencyBalances
    chip_inventory: list[dict[str, object]] | None = None
    economy: dict[str, object] | None = None
