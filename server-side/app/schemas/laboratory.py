from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import BaseActionRequest, CurrencyBalances

LabCategory = Literal["chips_modules", "grid_slots", "dc_infra", "infinite"]
LabSpeedupMode = Literal["crystals", "rewarded_ad"]


class ResearchSlotDTO(BaseModel):
    """Поток изучения в Лаборатории (пустой, активный с UTC-таймером или заблокированный)."""

    slot_index: int = Field(..., ge=1, le=6)
    unlocked: bool = True
    unlock_cost_crystals: int = Field(default=0, ge=0)
    active_tech_id: str = ""
    active_title: str = ""
    started_utc: int = 0
    ends_utc: int = 0
    instant_finish_crystals: int = Field(default=0, ge=0)


class ResearchNodeDTO(BaseModel):
    """Карточка конечного или бесконечного исследования в Лаборатории."""

    tech_id: str
    category: LabCategory
    title: str
    level: int = Field(..., ge=0)
    max_level: int = Field(..., ge=0, description="0 для бесконечных процентных технологий.")
    current_effect: str
    next_effect: str
    description: str
    duration_sec: int = Field(..., ge=5)
    cost_money: float = Field(default=0.0, ge=0.0)
    cost_tech_points: int = Field(default=0, ge=0)
    in_progress: bool = False


class LaboratoryStateDTO(BaseModel):
    """Полное состояние Лаборатории игрока."""

    slots: list[ResearchSlotDTO] = Field(default_factory=list)
    technologies: list[ResearchNodeDTO] = Field(default_factory=list)


class StartResearchPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    tech_id: str = Field(..., min_length=2, max_length=64)


class StartResearchRequest(BaseActionRequest):
    """Идемпотентный запрос запуска исследования в свободный слот по server_utc."""

    payload: StartResearchPayload


class SpeedupResearchPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    slot_index: int = Field(..., ge=1, le=6)
    mode: LabSpeedupMode = "crystals"


class SpeedupResearchRequest(BaseActionRequest):
    """Идемпотентный запрос мгновенного завершения за Кристаллы либо скипа части таймера за рекламу."""

    payload: SpeedupResearchPayload


class UnlockLabSlotPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    slot_index: int = Field(..., ge=2, le=6)


class UnlockLabSlotRequest(BaseActionRequest):
    """Идемпотентный запрос открытия дополнительного слота исследований за Кристаллы."""

    payload: UnlockLabSlotPayload


class LaboratoryMutationResponse(BaseModel):
    """Ответ изменения очереди исследований или разблокировки слота."""

    laboratory: LaboratoryStateDTO
    currencies: CurrencyBalances
    chip_designer: dict[str, object] | None = None
    datacenter: dict[str, object] | None = None
    economy: dict[str, object] | None = None
    market: dict[str, object] | None = None
    profile: dict[str, object] | None = None
    shop: dict[str, object] | None = None
