"""Роутер Магазина, скинов, заданий, верификации чеков IAP и S2S-коллбэков рекламных сетей."""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends

from app.core.idempotency import execute_idempotent
from app.core.runtime import get_redis, get_repo
from app.core.security import get_current_player_id
from app.db.redis_client import RedisGateway
from app.db.repositories import StateRepository
from app.schemas.common import ApiResponse
from app.schemas.monetization import (
    ClaimQuestRequest,
    EmptyPayloadRequest,
    EquipCosmeticRequest,
    S2sAdCallbackRequest,
    ShopOfferRequest,
    VerifyIapRequest,
)
from app.services.monetization_service import (
    claim_community_bonus,
    claim_quest_reward,
    equip_owned_cosmetic,
    grant_spontaneous_dc_bonus,
    purchase_offer_or_cosmetic,
    verify_and_grant_s2s_ad_reward,
    verify_and_grant_store_iap,
)

router = APIRouter(prefix="/monetization", tags=["monetization"])


@router.post("/community-reward", response_model=ApiResponse[dict[str, Any]])
async def claim_community_reward_endpoint(
    body: EmptyPayloadRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            claim_community_bonus(state)
            return {"settings": state["settings"], "currencies": state["currencies"]}

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/purchase", response_model=ApiResponse[dict[str, Any]])
async def purchase_shop_offer_endpoint(
    body: ShopOfferRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            purchase_offer_or_cosmetic(state, body.payload.offer_id)
            state["_tx_logs"].append({
                "request_id": str(body.request_id),
                "action_kind": "shop_purchase",
                "meta": {"offer_id": body.payload.offer_id},
            })
            return {
                "currencies": state["currencies"],
                "economy": state["economy"],
                "shop": state["shop"],
            }

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/equip-cosmetic", response_model=ApiResponse[dict[str, Any]])
async def equip_cosmetic_endpoint(
    body: EquipCosmeticRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            equip_owned_cosmetic(state, body.payload.cosmetic_id)
            return {"shop": state["shop"]}

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/claim-quest", response_model=ApiResponse[dict[str, Any]])
async def claim_daily_quest_endpoint(
    body: ClaimQuestRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            claim_quest_reward(state, body.payload.quest_id)
            return {"currencies": state["currencies"], "shop": state["shop"]}

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/spontaneous-bonus", response_model=ApiResponse[dict[str, Any]])
async def claim_spontaneous_bonus_endpoint(
    body: EmptyPayloadRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            grant = grant_spontaneous_dc_bonus(state)
            return {
                "granted_money": grant,
                "currencies": state["currencies"],
                "profile": state["profile"],
                "shop": state["shop"],
            }

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/verify-iap", response_model=ApiResponse[dict[str, Any]])
async def verify_iap_receipt_endpoint(
    body: VerifyIapRequest,
    player_id: str = Depends(get_current_player_id),
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Серверная проверка чека Google Play Billing / App Store Server API."""

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(player_id) as state:
            granted = verify_and_grant_store_iap(
                state,
                body.payload.store,
                body.payload.product_id,
                body.payload.purchase_token,
                body.payload.receipt_signature,
            )
            state["_tx_logs"].append({
                "request_id": str(body.request_id),
                "action_kind": "iap_verified",
                "crystals_delta": granted,
                "meta": {"store": body.payload.store, "product_id": body.payload.product_id},
            })
            return {"granted_crystals": granted, "currencies": state["currencies"]}

    return await execute_idempotent(redis, player_id, body.request_id, _run)


@router.post("/s2s-ad-callback", response_model=ApiResponse[dict[str, Any]])
async def s2s_ad_callback_endpoint(
    body: S2sAdCallbackRequest,
    repo: StateRepository = Depends(get_repo),
    redis: RedisGateway = Depends(get_redis),
) -> ApiResponse[dict[str, Any]]:
    """Защищённый Server-to-Server (S2S) коллбэк от рекламной сети с HMAC-подписью."""
    target_pid = body.payload.player_id

    async def _run() -> dict[str, Any]:
        async with repo.lock_player_state(target_pid) as state:
            granted = verify_and_grant_s2s_ad_reward(
                state,
                body.payload.placement,
                body.payload.transaction_id,
                body.payload.reward_crystals,
                body.payload.signature,
            )
            return {
                "granted_crystals": granted,
                "currencies": state["currencies"],
                "shop": state["shop"],
            }

    return await execute_idempotent(redis, target_pid, body.request_id, _run)
