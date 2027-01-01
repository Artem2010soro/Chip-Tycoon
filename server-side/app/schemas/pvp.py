from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import BaseActionRequest, CurrencyBalances

RerollMode = Literal["money", "rewarded_ad"]


class CombatVectorsDTO(BaseModel):
    """Три тактических вектора боя («камень-ножницы-бумага»): Вычисления, Сеть, Защита/Охлаждение."""

    compute: float = Field(..., ge=0.0)
    network: float = Field(..., ge=0.0)
    defense: float = Field(..., ge=0.0)


class ExploitItemDTO(BaseModel):
    """Расходник-эксплойт, усиливающий один вектор боя за счёт штрафа к другому."""

    exploit_id: str
    title: str
    boost_label: str
    penalty_label: str
    stock: int = Field(default=1, ge=0)


class PvpTargetDTO(BaseModel):
    """Подобранный дата-центр противника из корзин матчмейкинга Redis."""

    target_id: str
    nickname: str
    clan_tag: str = ""
    hack_rating: int = Field(..., ge=0)
    estimated_dc_power: float = Field(..., ge=0.0)
    vectors: CombatVectorsDTO
    reward_money: float = Field(..., ge=0.0)
    reward_tech_points: int = Field(..., ge=0)
    reward_elo: int = Field(..., ge=1)


class PvpBattleReportDTO(BaseModel):
    """Итог проведения взлома или запись в журнале защит ЦОД."""

    battle_id: str
    opponent_name: str
    victory: bool
    breach_score_pct: int = Field(..., ge=0, le=100)
    vectors_won: int = Field(..., ge=0, le=3)
    exploit_used: str = ""
    money_delta: float = 0.0
    tech_points_delta: int = 0
    elo_delta: int = 0
    occurred_utc: int


class PvpStateDTO(BaseModel):
    """Полное состояние раздела PvP-взломов."""

    hack_rating: int = Field(..., ge=0)
    attack_power: float = Field(..., ge=0.0)
    attacker_vectors: CombatVectorsDTO
    reroll_cost_money: float = Field(default=50000000.0, ge=0.0)
    selected_exploit_id: str = "none"
    exploits: list[ExploitItemDTO] = Field(default_factory=list)
    targets: list[PvpTargetDTO] = Field(default_factory=list)
    last_battle: PvpBattleReportDTO | None = None
    defense_log: list[PvpBattleReportDTO] = Field(default_factory=list)


class RerollTargetsPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    mode: RerollMode = "money"


class RerollTargetsRequest(BaseActionRequest):
    """Идемпотентный запрос обновления списка целей (за Деньги или Rewarded Ad)."""

    payload: RerollTargetsPayload


class ExecuteHackPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    target_id: str = Field(..., min_length=2, max_length=64)
    exploit_id: str = Field(default="none", max_length=64)
    battle_id: str | None = Field(default=None, max_length=64)


class ExecuteHackRequest(BaseActionRequest):
    """Идемпотентный запрос проведения взлома выбранного ЦОД (сессия battle_id с TTL 15м в Redis)."""

    payload: ExecuteHackPayload


class BuyExploitPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    exploit_id: str = Field(..., min_length=2, max_length=64)


class BuyExploitRequest(BaseActionRequest):
    payload: BuyExploitPayload


class PvpMutationResponse(BaseModel):
    """Ответ проведения взлома или реролла целей."""

    pvp: PvpStateDTO
    currencies: CurrencyBalances
    clan: dict[str, object] | None = None
    profile: dict[str, object] | None = None
    shop: dict[str, object] | None = None
