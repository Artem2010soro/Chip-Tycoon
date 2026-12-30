from fastapi import APIRouter

from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.profile import (
    ClientSettingsDTO,
    GuestAuthRequest,
    GuestAuthResponse,
    PlayerProfileDTO,
    PlayerStatsDTO,
    WorldRanksDTO,
)

router = APIRouter(prefix="/auth", tags=["auth"])


def build_stub_profile(nickname: str = "Asortini", free_rename: bool = True) -> PlayerProfileDTO:
    """Формирует эталонный мок-профиль игрока для контрактных стабов Этапа 1."""
    return PlayerProfileDTO(
        player_id="cxvErZf4qtQ33aAMbbjuVb6dcp8s",
        nickname=nickname,
        free_rename_available=free_rename,
        rename_cost_crystals=50,
        country_code="RU",
        country_name="РОССИЯ",
        clan_tag="HESH",
        clan_name="RUSSIA",
        tech_node_label="7NM",
        chip_slot_summary="ЧИП 3 ИЗ 4",
        datacenter_power=14200.0,
        best_chip_score=9580.0,
        hack_rating=1484,
        created_at_label="дек. 2026 г.",
        stats=PlayerStatsDTO(
            best_chip_score=9580.0,
            datacenter_power=14200.0,
            total_money_earned=890000000.0,
            chips_released=64,
            max_tech_node="7NM",
            playtime_seconds=19740,
            researches_completed=111,
            started_at_label="дек. 2026",
        ),
        world_ranks=WorldRanksDTO(
            hack_rank=1185,
            hack_top_pct=2,
            best_chip_rank=15790,
            best_chip_top_pct=5,
        ),
    )


@router.post("/guest", response_model=ApiResponse[GuestAuthResponse])
async def auth_guest_stub(body: GuestAuthRequest) -> ApiResponse[GuestAuthResponse]:
    """Стаб гостевой авторизации устройства (БД и JWT подключаются на Этапе 5)."""
    payload = GuestAuthResponse(
        access_token="stub-jwt-stage1-guest-token",
        is_new_account=False,
        profile=build_stub_profile(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
        settings=ClientSettingsDTO(language=body.locale),
    )
    return ApiResponse.success(data=payload, request_id=body.request_id)
