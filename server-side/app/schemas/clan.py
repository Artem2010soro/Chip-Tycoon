from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.chip import ChipClass
from app.schemas.common import BaseActionRequest, CurrencyBalances

ClanRole = Literal["leader", "coleader", "member"]


class ClanMemberDTO(BaseModel):
    """Участник клана (лимит 20 чел.) с ролью, лучшим чипом и долей кланового дохода."""

    player_id: str
    nickname: str
    role: ClanRole = "member"
    best_chip_class: ChipClass = "CPU"
    best_chip_name: str
    best_chip_score: float = Field(..., ge=0.0)
    weekly_contribution: int = Field(default=0, ge=0)
    income_share_pct: int = Field(default=5, ge=0, le=100)


class ClanPoolChipDTO(BaseModel):
    """Автоматически дублированный лучший чип участника в пуле Кланового ЦОД."""

    owner_nickname: str
    chip_class: ChipClass
    model_name: str
    compute_score: float = Field(..., ge=0.0)
    mounted_in_clan_dc: bool = True


class ClanWarStandingDTO(BaseModel):
    """Строка еженедельного рейтинга Клановой войны (борьба за сундуки Топ-3)."""

    rank: int = Field(..., ge=1)
    clan_tag: str
    clan_name: str
    war_score: float = Field(..., ge=0.0)
    chest_tier: str = ""
    is_player_clan: bool = False


class ClanRecommendationDTO(BaseModel):
    """Карточка рекомендованного клана для состояния «Без клана»."""

    clan_id: str
    clan_tag: str
    clan_name: str
    members_count: int = Field(..., ge=1, le=20)
    min_chip_score: float = Field(default=0.0, ge=0.0)
    clan_dc_power: float = Field(..., ge=0.0)
    open_join: bool = True


class ClanStateDTO(BaseModel):
    """Срез экрана Кланов (поддерживает состояния «В клане» и «Без клана» + анти-абьюз флаги)."""

    in_clan: bool = True
    clan_id: str = ""
    clan_tag: str = ""
    clan_name: str = ""
    player_role: ClanRole = "member"
    war_rank: int = 0
    war_ends_at_utc: int = 0
    clan_dc_power: float = 0.0
    clan_income_per_min: float = 0.0
    personal_weekly_pts: int = 0
    min_weekly_pts_for_chest: int = 1000
    anti_abuse_chest_locked_this_week: bool = False
    members: list[ClanMemberDTO] = Field(default_factory=list)
    pool_chips: list[ClanPoolChipDTO] = Field(default_factory=list)
    war_standings: list[ClanWarStandingDTO] = Field(default_factory=list)
    recommended: list[ClanRecommendationDTO] = Field(default_factory=list)


class JoinClanPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    clan_id: str = Field(..., min_length=2, max_length=64)


class JoinClanRequest(BaseActionRequest):
    payload: JoinClanPayload


class CreateClanPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    clan_tag: str = Field(..., min_length=2, max_length=5)
    clan_name: str = Field(..., min_length=3, max_length=20)
    min_chip_score: float = Field(default=0.0, ge=0.0)


class CreateClanRequest(BaseActionRequest):
    payload: CreateClanPayload


class UpdateClanSharesPayload(BaseModel):
    """Обновление доли дохода участника (сервер проверяет сумму долей <= 100%)."""

    model_config = ConfigDict(extra="forbid")

    member_player_id: str
    income_share_pct: int = Field(..., ge=0, le=100)


class UpdateClanSharesRequest(BaseActionRequest):
    payload: UpdateClanSharesPayload


class MutateClanActionRequest(BaseActionRequest):
    """Универсальный идемпотентный запрос мутации клана из клиентского BackendGateway."""

    payload: dict[str, object] = Field(default_factory=dict)


class ClanMutationResponse(BaseModel):
    clan: ClanStateDTO
    currencies: CurrencyBalances
    profile: dict[str, object] | None = None
    economy: dict[str, object] | None = None
