from uuid import UUID

from fastapi import APIRouter, Header

from app.api.v1.endpoints.auth import build_stub_profile
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.profile import (
    ClientSettingsDTO,
    ProfileOverviewResponse,
    RenamePlayerRequest,
    RenamePlayerResponse,
    UpdateSettingsRequest,
)

router = APIRouter(prefix="/profile", tags=["profile"])


@router.get("", response_model=ApiResponse[ProfileOverviewResponse])
async def get_profile_stub(
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[ProfileOverviewResponse]:
    """Стаб получения профиля игрока, балансов валют и клиентских настроек."""
    payload = ProfileOverviewResponse(
        profile=build_stub_profile(),
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
        settings=ClientSettingsDTO(),
    )
    return ApiResponse.success(data=payload, request_id=x_request_id)


@router.patch("/settings", response_model=ApiResponse[dict[str, ClientSettingsDTO]])
async def update_settings_stub(
    body: UpdateSettingsRequest,
) -> ApiResponse[dict[str, ClientSettingsDTO]]:
    """Стаб идемпотентного обновления настроек звука, вибрации и экономии заряда."""
    merged = ClientSettingsDTO().model_dump()
    patch_data = body.payload.model_dump(exclude_none=True)
    merged.update(patch_data)
    return ApiResponse.success(
        data={"settings": ClientSettingsDTO(**merged)},
        request_id=body.request_id,
    )


@router.post("/rename", response_model=ApiResponse[RenamePlayerResponse])
async def rename_player_stub(body: RenamePlayerRequest) -> ApiResponse[RenamePlayerResponse]:
    """Стаб смены никнейма игрока (на Этапе 5 выполняется под SELECT ... FOR UPDATE)."""
    clean_name = body.payload.new_nickname.strip()
    updated_profile = build_stub_profile(nickname=clean_name, free_rename=False)
    payload = RenamePlayerResponse(
        profile=updated_profile,
        currencies=CurrencyBalances(money=9660000000.0, crystals=251, tech_points=35),
    )
    return ApiResponse.success(data=payload, request_id=body.request_id)
