from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.schemas.chip import ChipClass
from app.schemas.common import BaseActionRequest, CurrencyBalances

InfraCategory = Literal["rack", "psu", "cooling"]


class PowerAllocationDTO(BaseModel):
    """Процентное распределение эффективной мощности ЦОД (сумма строго 100%)."""

    model_config = ConfigDict(extra="forbid")

    farm_pct: int = Field(..., ge=0, le=100)
    firewall_pct: int = Field(..., ge=0, le=100)
    attack_pct: int = Field(..., ge=0, le=100)

    @model_validator(mode="after")
    def validate_hundred_pct(self) -> "PowerAllocationDTO":
        if self.farm_pct + self.firewall_pct + self.attack_pct != 100:
            raise ValueError("Сумма farm_pct + firewall_pct + attack_pct должна равняться 100%.")
        return self


class RackSlotDTO(BaseModel):
    """Отдельный слот внутри серверной стойки машинного зала."""

    slot_index: int = Field(..., ge=0, le=15)
    unlocked: bool = True
    chip_id: str = ""
    chip_class: ChipClass | Literal[""] = ""
    model_name: str = ""
    compute_score: float = Field(default=0.0, ge=0.0)
    power_watts: float = Field(default=0.0, ge=0.0)


class ServerRackDTO(BaseModel):
    """Вертикальная серверная стойка с набором слотов и телеметрией шины."""

    rack_id: str
    label: str
    unlocked: bool = True
    load_pct: int = Field(default=0, ge=0, le=100)
    slots: list[RackSlotDTO] = Field(default_factory=list)


class InfraUpgradeItemDTO(BaseModel):
    """Карточка апгрейда инфраструктуры зала (Стойки / PSU / Охлаждение)."""

    upgrade_id: str
    category: InfraCategory
    title: str
    level: int = Field(..., ge=0)
    max_level: int = Field(..., ge=1)
    current_label: str
    next_label: str
    description: str
    cost_money: float = Field(..., ge=0.0)


class DatacenterStateDTO(BaseModel):
    """Полный срез состояния Дата-центра, энергосети PSU, охлаждения и баланса мощностей."""

    gross_income_per_min: float = Field(..., ge=0.0)
    electricity_cost_per_min: float = Field(..., ge=0.0)
    net_income_per_min: float = Field(..., ge=0.0)
    power_saving_active: bool = False
    cpu_control_ghz: float = Field(default=3.07, ge=0.0)
    cpu_control_Ghz: float = Field(default=3.07, ge=0.0)
    memory_bw_gbps: float = Field(default=325.0, ge=0.0)
    cpu_bottleneck_pct: float = Field(default=0.0, ge=0.0, le=95.0)
    system_throttling_pct: float = Field(default=0.0, ge=0.0, le=95.0)
    power_used_kw: float = Field(..., ge=0.0)
    power_limit_kw: float = Field(..., gt=0.0)
    cooling_used_kw: float = Field(..., ge=0.0)
    cooling_limit_kw: float = Field(..., gt=0.0)
    hall_temp_c: float = Field(..., ge=15.0)
    throttle_temp_c: float = Field(default=83.0, gt=30.0)
    allocation: PowerAllocationDTO
    allocation_cooldown_until_utc: int = 0
    racks: list[ServerRackDTO] = Field(default_factory=list)
    upgrades: list[InfraUpgradeItemDTO] = Field(default_factory=list)


class UpdateAllocationRequest(BaseActionRequest):
    """Идемпотентный запрос смены распределения мощностей ЦОД (с проверкой КД по server_utc)."""

    payload: PowerAllocationDTO


class UpgradeInfraPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    upgrade_id: str = Field(..., min_length=2, max_length=64)


class UpgradeInfraRequest(BaseActionRequest):
    """Идемпотентный запрос покупки апгрейда стойки, PSU или чиллера за Деньги."""

    payload: UpgradeInfraPayload


class MountChipPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    rack_id: str = Field(default="", max_length=32)
    slot_index: int = Field(default=-1, ge=-1, le=15)
    chip_id: str = Field(..., min_length=2, max_length=64)


class MountChipRequest(BaseActionRequest):
    """Идемпотентный запрос установки чипа со склада в слот стойки ЦОД."""

    payload: MountChipPayload


class DatacenterMutationResponse(BaseModel):
    """Ответ мутации инфраструктуры/стоек ЦОД."""

    datacenter: DatacenterStateDTO
    currencies: CurrencyBalances
    economy: dict[str, object] | None = None
    chip_inventory: list[dict[str, object]] | None = None
    profile: dict[str, object] | None = None
    pvp: dict[str, object] | None = None
