from uuid import UUID

from fastapi import APIRouter, Header

from app.core.time_utils import utc_now_ts
from app.schemas.clan import (
    ClanMemberDTO,
    ClanMutationResponse,
    ClanPoolChipDTO,
    ClanRecommendationDTO,
    ClanStateDTO,
    ClanWarStandingDTO,
    CreateClanRequest,
    JoinClanRequest,
    UpdateClanSharesRequest,
)
from app.schemas.common import ApiResponse, CurrencyBalances

router = APIRouter(prefix="/clans", tags=["clans"])


def _build_stub_clan(in_clan: bool = True) -> ClanStateDTO:
    now = utc_now_ts()
    return ClanStateDTO(
        in_clan=in_clan,
        clan_id="clan_hesh" if in_clan else "",
        clan_tag="HESH" if in_clan else "",
        clan_name="RUSSIA" if in_clan else "",
        player_role="leader",
        war_rank=3,
        war_ends_at_utc=now + 3 * 86400,
        clan_dc_power=412000.0,
        clan_income_per_min=64000000.0,
        personal_weekly_pts=1240,
        min_weekly_pts_for_chest=1000,
        anti_abuse_chest_locked_this_week=False,
        members=[
            ClanMemberDTO(
                player_id="cxvErZf4qtQ33aAMbbjuVb6dcp8s",
                nickname="Asortini",
                role="leader",
                best_chip_class="CPU",
                best_chip_name="ATLAS-C4",
                best_chip_score=9580.0,
                weekly_contribution=1240,
                income_share_pct=35,
            )
        ],
        pool_chips=[
            ClanPoolChipDTO(
                owner_nickname="Asortini",
                chip_class="CPU",
                model_name="ATLAS-C4",
                compute_score=9580.0,
                mounted_in_clan_dc=True,
            )
        ],
        war_standings=[
            ClanWarStandingDTO(
                rank=3,
                clan_tag="HESH",
                clan_name="RUSSIA",
                war_score=412000.0,
                chest_tier="БРОНЗОВЫЙ СУНДУК ТОП-3",
                is_player_clan=True,
            )
        ],
        recommended=[
            ClanRecommendationDTO(
                clan_id="clan_nvda",
                clan_tag="NVDA",
                clan_name="APEX SILICON",
                members_count=18,
                min_chip_score=5000.0,
                clan_dc_power=684000.0,
                open_join=True,
            )
        ],
    )


@router.get("", response_model=ApiResponse[ClanStateDTO])
async def get_clan_state_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[ClanStateDTO]:
    """Стаб получения Кланового ЦОД, состава до 20 чел., долей дохода и статуса Клановой войны."""
    return ApiResponse.success(data=_build_stub_clan(True), request_id=x_request_id)


@router.post("/join", response_model=ApiResponse[ClanMutationResponse])
async def join_clan_stub(body: JoinClanRequest) -> ApiResponse[ClanMutationResponse]:
    """Стаб вступления в рекомендованный клан (с проверкой порога мощности чипов)."""
    resp = ClanMutationResponse(
        clan=_build_stub_clan(True),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/create", response_model=ApiResponse[ClanMutationResponse])
async def create_clan_stub(body: CreateClanRequest) -> ApiResponse[ClanMutationResponse]:
    """Стаб создания нового клана."""
    clan = _build_stub_clan(True)
    clan.clan_tag = body.payload.clan_tag.upper()
    clan.clan_name = body.payload.clan_name
    resp = ClanMutationResponse(
        clan=clan,
        currencies=CurrencyBalances(money=9160000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)


@router.post("/shares", response_model=ApiResponse[ClanMutationResponse])
async def update_clan_shares_stub(body: UpdateClanSharesRequest) -> ApiResponse[ClanMutationResponse]:
    """Стаб изменения процентного распределения дохода Кланового ЦОД (сумма <= 100%)."""
    resp = ClanMutationResponse(
        clan=_build_stub_clan(True),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=resp, request_id=body.request_id)
