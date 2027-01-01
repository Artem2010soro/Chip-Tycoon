"""Pydantic v2 схемы ленивой экономики, бутстрапа клиента, Магазина, заданий, IAP и S2S-рекламы."""

from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import BaseActionRequest


class EmptyPayloadRequest(BaseActionRequest):
    """Идемпотентный запрос с опциональным пустым payload (совместим с ApiEnvelope.make_request)."""

    payload: dict[str, Any] = Field(default_factory=dict)


class ClaimAfkPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    double_via_ad: bool = False


class ClaimAfkRequest(BaseActionRequest):
    payload: ClaimAfkPayload = Field(default_factory=ClaimAfkPayload)


class ShopOfferPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    offer_id: str = Field(..., min_length=2, max_length=64)


class ShopOfferRequest(BaseActionRequest):
    payload: ShopOfferPayload


class EquipCosmeticPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    cosmetic_id: str = Field(..., min_length=2, max_length=64)


class EquipCosmeticRequest(BaseActionRequest):
    payload: EquipCosmeticPayload


class ClaimQuestPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    quest_id: str = Field(..., min_length=2, max_length=64)


class ClaimQuestRequest(BaseActionRequest):
    payload: ClaimQuestPayload


class VerifyIapPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    store: Literal["google_play", "app_store"]
    product_id: str = Field(..., min_length=3, max_length=64)
    purchase_token: str = Field(..., min_length=6, max_length=256)
    receipt_signature: str = Field(..., min_length=16, max_length=256)


class VerifyIapRequest(BaseActionRequest):
    payload: VerifyIapPayload


class S2sAdCallbackPayload(BaseModel):
    model_config = ConfigDict(extra="forbid")

    player_id: str = Field(..., min_length=3, max_length=64)
    placement: str = Field(..., min_length=2, max_length=48)
    transaction_id: str = Field(..., min_length=4, max_length=128)
    reward_crystals: int = Field(default=15, ge=1, le=100)
    signature: str = Field(..., min_length=16, max_length=256)


class S2sAdCallbackRequest(BaseActionRequest):
    payload: S2sAdCallbackPayload
