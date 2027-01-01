"""Роутер Дата-центра / ЦОД: телеметрия стоек, баланс мощностей с КД по server_utc, апгрейды и монтаж чипов."""

from __future__ import annotations

from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.core.time_utils import utc_now_ts
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse, CurrencyBalances
from app.schemas.datacenter import (
    DatacenterMutationResponse,
    DatacenterStateDTO,
    MountChipRequest,
    UpdateAllocationRequest,
    UpgradeInfraRequest,
)
from app.services.datacenter_economy import (
    apply_dc_upgrade,
    build_datacenter_dto_dict,
    recompute_full_simulation,
)
from app.services.leaderboard_service import sync_player_leaderboards

router = APIRouter(prefix="/datacenter", tags=["datacenter"])


@router.get("", response_model=ApiResponse[DatacenterStateDTO])
async def get_datacenter_endpoint(
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    x_request_id: UUID | None = Header(default=None, alias="X-Request-ID"),
) -> ApiResponse[DatacenterStateDTO]:
    """Возвращает актуальную телеметрию стоек, PSU, охлаждения и баланса мощностей ЦОД."""
    async with repo.lock_player_state(player_id) as state:
        recompute_full_simulation(state, utc_now_ts())
        dto = DatacenterStateDTO.model_validate(build_datacenter_dto_dict(state))
    return ApiResponse.success(data=dto, request_id=x_request_id)


@router.post("/allocation", response_model=ApiResponse[DatacenterMutationResponse])
async def update_allocation_endpoint(
    body: UpdateAllocationRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[DatacenterMutationResponse]:
    """Смена распределения Фарм / Firewall / Атака с проверкой кулдауна по server_utc."""

    async def _run() -> DatacenterMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            dc = state["datacenter"]
            if now_utc < int(dc.get("allocation_cooldown_until_utc", 0)):
                raise HTTPException(status_code=400, detail="ALLOCATION_COOLDOWN: Смена режима ЦОД на перезарядке.")
            state["economy"]["allocation"] = body.payload.model_dump()
            dc["allocation_cooldown_until_utc"] = now_utc + 25
            recompute_full_simulation(state, now_utc)
            return DatacenterMutationResponse(
                datacenter=DatacenterStateDTO.model_validate(build_datacenter_dto_dict(state)),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                economy=state["economy"],
                profile=state["profile"],
                pvp=state["pvp"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/upgrade", response_model=ApiResponse[DatacenterMutationResponse])
async def upgrade_datacenter_infra_endpoint(
    body: UpgradeInfraRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[DatacenterMutationResponse]:
    """Атомарная покупка апгрейда стойки, подстанции PSU или чиллера охлаждения."""

    async def _run() -> DatacenterMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            now_utc = utc_now_ts()
            apply_dc_upgrade(state, body.payload.upgrade_id, now_utc)
            await sync_player_leaderboards(redis, state)
            return DatacenterMutationResponse(
                datacenter=DatacenterStateDTO.model_validate(build_datacenter_dto_dict(state)),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                economy=state["economy"],
                profile=state["profile"],
                pvp=state["pvp"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/mount", response_model=ApiResponse[DatacenterMutationResponse])
async def mount_chip_in_rack_endpoint(
    body: MountChipRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[DatacenterMutationResponse]:
    """Установка чипа со склада в свободный или указанный слот серверной стойки."""

    async def _run() -> DatacenterMutationResponse:
        async with repo.lock_player_state(player_id) as state:
            inv = state["chip_inventory"]
            chip_idx = next((i for i, c in enumerate(inv) if str(c.get("chip_id")) == body.payload.chip_id), -1)
            if chip_idx < 0:
                raise HTTPException(status_code=404, detail="CHIP_NOT_FOUND: Чип не найден на складе.")
            chip = inv[chip_idx]
            dc = state["datacenter"]
            mounted = False
            for rack in dc.get("racks", []):
                if not bool(rack.get("unlocked", False)):
                    continue
                if body.payload.rack_id and str(rack.get("rack_id")) != body.payload.rack_id:
                    continue
                for slot in rack.get("slots", []):
                    matches = (
                        (body.payload.slot_index < 0 and not str(slot.get("chip_id") or ""))
                        or int(slot.get("slot_index", -1)) == body.payload.slot_index
                    )
                    if bool(slot.get("unlocked", False)) and matches:
                        slot["chip_id"] = str(chip["chip_id"])
                        slot["chip_class"] = str(chip["chip_class"])
                        slot["model_name"] = str(chip["model_name"])
                        slot["compute_score"] = float(chip["compute_score"])
                        slot["power_watts"] = float(chip["power_watts"])
                        inv.pop(chip_idx)
                        mounted = True
                        break
                if mounted:
                    break
            if not mounted:
                raise HTTPException(status_code=400, detail="NO_FREE_RACK_SLOT: Нет свободного слота в стойках ЦОД.")

            recompute_full_simulation(state, utc_now_ts())
            await sync_player_leaderboards(redis, state)
            return DatacenterMutationResponse(
                datacenter=DatacenterStateDTO.model_validate(build_datacenter_dto_dict(state)),
                currencies=CurrencyBalances.model_validate(state["currencies"]),
                economy=state["economy"],
                chip_inventory=inv,
                profile=state["profile"],
                pvp=state["pvp"],
            )

    return await execute_idempotent(redis, player_id, body.request_id, _run)
