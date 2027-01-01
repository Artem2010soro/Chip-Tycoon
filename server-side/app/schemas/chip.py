from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import BaseActionRequest, CurrencyBalances

ChipClass = Literal["CPU", "GPU", "TPU"]
ModuleKind = Literal["core", "cache_l1", "cache_l2", "mem_ctrl", "bus", "heatsink"]
ChipReleaseTarget = Literal["market", "datacenter"]


class ChipCellDTO(BaseModel):
    """Модуль, размещённый в конкретной ячейке сетки кристалла (x, y)."""

    model_config = ConfigDict(extra="forbid")

    x: int = Field(..., ge=0, le=11)
    y: int = Field(..., ge=0, le=11)
    module: ModuleKind
    tier: int = Field(default=1, ge=1, le=20)


class ChipBlueprintPayload(BaseModel):
    """Клиентский чертёж чипа (без расчётных характеристик — сервер пересчитывает сам!)."""

    model_config = ConfigDict(extra="forbid")

    chip_class: ChipClass = "CPU"
    model_name: str = Field(..., min_length=2, max_length=20)
    grid_size: int = Field(default=4, ge=4, le=10)
    cells: list[ChipCellDTO] = Field(default_factory=list, max_length=100)


class ChipValidatedMetricsDTO(BaseModel):
    """Пересчитанные сервером (Chip Validator) инженерные показатели кристалла."""

    compute_score: float = Field(..., ge=0.0)
    memory_bw_gbps: float = Field(..., ge=0.0)
    power_watts: float = Field(..., ge=0.0)
    heat_output_watts: float = Field(..., ge=0.0)
    tdp_limit_watts: float = Field(..., gt=0.0)
    local_throttling_pct: float = Field(..., ge=0.0, le=95.0)
    adjacency_bonus_pct: float = Field(..., ge=-50.0, le=500.0)
    peak_cell_temp_c: float = Field(..., ge=20.0)


class ChipItemDTO(BaseModel):
    """Подписанный валидный экземпляр чипа на складе, в стойке ЦОД или на Рынке."""

    chip_id: str
    signature: str
    chip_class: ChipClass
    model_name: str
    tech_node: str = "7NM"
    grid_size: int = Field(..., ge=4, le=10)
    cells: list[ChipCellDTO] = Field(default_factory=list)
    metrics: ChipValidatedMetricsDTO
    compute_score: float = Field(default=0.0, ge=0.0)
    memory_bw_gbps: float = Field(default=0.0, ge=0.0)
    power_watts: float = Field(default=0.0, ge=0.0)
    heat_output_watts: float = Field(default=0.0, ge=0.0)
    tdp_limit_watts: float = Field(default=95.0, gt=0.0)
    local_throttling_pct: float = Field(default=0.0, ge=0.0, le=95.0)
    created_utc: int


class ValidateChipRequest(BaseActionRequest):
    """Запрос предпросмотра/валидации чертежа чипа на сервере."""

    payload: ChipBlueprintPayload


class FabricateChipPayload(BaseModel):
    """Параметры финальной сборки и выпуска спроектированного чипа."""

    model_config = ConfigDict(extra="forbid")

    blueprint: ChipBlueprintPayload
    target: ChipReleaseTarget = "datacenter"


class FabricateChipRequest(BaseActionRequest):
    """Идемпотентный запрос выпуска чипа на Рынок либо сборки для склада ЦОД."""

    payload: FabricateChipPayload


class FabricateChipResponse(BaseModel):
    """Результат выпуска чипа с обновлённым балансом и целевым списком."""

    chip: ChipItemDTO
    target: ChipReleaseTarget
    fabrication_cost: float = Field(..., ge=0.0)
    currencies: CurrencyBalances
    chip_inventory: list[dict[str, object]] | None = None
    chip_designer: dict[str, object] | None = None
    market: dict[str, object] | None = None
    profile: dict[str, object] | None = None
    economy: dict[str, object] | None = None
    clan: dict[str, object] | None = None
    shop: dict[str, object] | None = None
