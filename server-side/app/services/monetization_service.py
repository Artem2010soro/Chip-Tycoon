"""Сервис монетизации, скинов, ежедневных заданий, верификации чеков IAP и S2S-рекламы (technical GDD 3.8)."""

from __future__ import annotations

import hashlib
import hmac
import math
from typing import Any

from fastapi import HTTPException

from app.core.config import settings

IAP_CATALOG_CRYSTALS: dict[str, int] = {
    "crystal_pack_starter": 200,
    "iap_crystals_200": 200,
    "iap_crystals_600": 600,
    "iap_crystals_1500": 1500,
}


def advance_daily_quest(state: dict[str, Any], quest_id: str, delta: int = 1) -> None:
    for q in state.get("shop", {}).get("daily_quests", []):
        if str(q.get("id")) == quest_id and not bool(q.get("claimed", False)):
            q["progress"] = min(int(q.get("target", 1)), int(q.get("progress", 0)) + delta)


def claim_community_bonus(state: dict[str, Any]) -> None:
    st = state["settings"]
    if bool(st.get("community_reward_claimed", False)):
        raise HTTPException(status_code=400, detail="ALREADY_CLAIMED: Бонус сообщества уже получен.")
    st["community_reward_claimed"] = True
    state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + 10


def purchase_offer_or_cosmetic(state: dict[str, Any], offer_id: str) -> None:
    shop = state["shop"]
    cur = state["currencies"]

    for offer in shop.get("offers", []):
        if str(offer.get("id")) != offer_id:
            continue
        cost = int(offer.get("cost_crystals", 0))
        if int(cur["crystals"]) < cost:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов.")
        cur["crystals"] = int(cur["crystals"]) - cost + int(offer.get("crystals_grant", 0))
        cur["money"] = float(cur["money"]) + float(offer.get("money_grant", 0.0))
        boost_add = int(offer.get("boost_sec_grant", 0))
        if boost_add > 0:
            state["economy"]["boost_multiplier"] = 2.0
            state["economy"]["boost_seconds_left"] = int(state["economy"].get("boost_seconds_left", 0)) + boost_add
            advance_daily_quest(state, "q_watch_ads", 1)
        return

    for skin in shop.get("cosmetics", []):
        if str(skin.get("id")) != offer_id:
            continue
        if bool(skin.get("owned", False)):
            raise HTTPException(status_code=400, detail="ALREADY_OWNED: Скин уже приобретён.")
        cost = int(skin.get("cost_crystals", 0))
        if int(cur["crystals"]) < cost:
            raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов.")
        cur["crystals"] = int(cur["crystals"]) - cost
        skin["owned"] = True
        if str(skin.get("slot", "chip")) == "chip":
            shop["equipped_chip_skin"] = offer_id
        else:
            shop["equipped_rack_skin"] = offer_id
        return

    raise HTTPException(status_code=404, detail="OFFER_NOT_FOUND: Товар не найден.")


def equip_owned_cosmetic(state: dict[str, Any], cosmetic_id: str) -> None:
    shop = state["shop"]
    for skin in shop.get("cosmetics", []):
        if str(skin.get("id")) == cosmetic_id and bool(skin.get("owned", False)):
            if str(skin.get("slot", "chip")) == "chip":
                shop["equipped_chip_skin"] = cosmetic_id
            else:
                shop["equipped_rack_skin"] = cosmetic_id
            return
    raise HTTPException(status_code=400, detail="COSMETIC_LOCKED: Скин не куплен.")


def claim_quest_reward(state: dict[str, Any], quest_id: str) -> None:
    for q in state["shop"].get("daily_quests", []):
        if str(q.get("id")) != quest_id:
            continue
        if bool(q.get("claimed", False)):
            raise HTTPException(status_code=400, detail="QUEST_ALREADY_CLAIMED: Награда уже получена.")
        if int(q.get("progress", 0)) < int(q.get("target", 1)):
            raise HTTPException(status_code=400, detail="QUEST_INCOMPLETE: Задание ещё не выполнено.")
        q["claimed"] = True
        state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + int(q.get("reward_crystals", 0))
        state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + int(q.get("reward_tech_points", 0))
        return
    raise HTTPException(status_code=404, detail="QUEST_NOT_FOUND: Задание не найдено.")


def grant_spontaneous_dc_bonus(state: dict[str, Any]) -> float:
    gross = max(15000000.0, float(state["economy"].get("gross_income_per_min", 50000000.0)))
    grant = float(math.floor(gross * 3.0 + 0.5))
    state["currencies"]["money"] = float(state["currencies"]["money"]) + grant
    state["profile"]["stats"]["total_money_earned"] = float(state["profile"]["stats"].get("total_money_earned", 0.0)) + grant
    advance_daily_quest(state, "q_watch_ads", 1)
    return grant


def sign_s2s_ad_callback(player_id: str, placement: str, transaction_id: str, reward_crystals: int) -> str:
    """Формирует эталонную HMAC-SHA256 подпись S2S-коллбэка рекламной сети."""
    canonical = f"{player_id}:{placement}:{transaction_id}:{reward_crystals}".encode("utf-8")
    return hmac.new(settings.s2s_ad_webhook_secret.encode("utf-8"), canonical, hashlib.sha256).hexdigest()


def verify_and_grant_s2s_ad_reward(
    state: dict[str, Any],
    placement: str,
    transaction_id: str,
    reward_crystals: int,
    signature: str,
) -> int:
    """Проверяет S2S HMAC-подпись рекламной сети и защиту от повторного начисления transaction_id."""
    pid = str(state["profile"]["player_id"])
    expected = sign_s2s_ad_callback(pid, placement, transaction_id, reward_crystals)
    if not hmac.compare_digest(expected, signature.strip()):
        raise HTTPException(status_code=403, detail="INVALID_S2S_SIGNATURE: Подпись рекламной сети не прошла проверку.")

    consumed: list[str] = state["shop"].setdefault("_consumed_ad_tx", [])
    if transaction_id in consumed:
        raise HTTPException(status_code=409, detail="DUPLICATE_AD_TX: Рекламная транзакция уже зачислена.")
    consumed.append(transaction_id)
    grant = min(100, max(1, reward_crystals))
    state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + grant
    advance_daily_quest(state, "q_watch_ads", 1)
    return grant


def verify_and_grant_store_iap(
    state: dict[str, Any],
    store: str,
    product_id: str,
    purchase_token: str,
    receipt_signature: str,
) -> int:
    """Проверяет подпись чека Google Play Billing / App Store и начисляет Кристаллы без повторов."""
    crystals = IAP_CATALOG_CRYSTALS.get(product_id)
    if crystals is None:
        raise HTTPException(status_code=404, detail="UNKNOWN_IAP_PRODUCT: Неизвестный SKU пакета кристаллов.")
    expected = hmac.new(
        settings.s2s_ad_webhook_secret.encode("utf-8"),
        f"{store}:{product_id}:{purchase_token}".encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()
    if not hmac.compare_digest(expected, receipt_signature.strip()):
        raise HTTPException(status_code=403, detail="INVALID_RECEIPT_SIGNATURE: Чек магазина не прошёл верификацию.")

    consumed: list[str] = state["shop"].setdefault("_consumed_iap_tokens", [])
    if purchase_token in consumed:
        raise HTTPException(status_code=409, detail="RECEIPT_ALREADY_CONSUMED: Чек уже был активирован.")
    consumed.append(purchase_token)
    state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + crystals
    return crystals
