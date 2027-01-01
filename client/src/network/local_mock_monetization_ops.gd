class_name LocalMockMonetizationOps
extends RefCounted
## Обработчики Магазина, скинов, ежедневных заданий и верификации чеков IAP для LocalMockGateway (US-602, <= 400 строк).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const SANDBOX_WEBHOOK_SECRET := "chip-tycoon-dev-s2s-ad-secret"

const IAP_CATALOG_CRYSTALS := {
	"crystal_pack_starter": 200,
	"iap_crystals_200": 200,
	"iap_crystals_600": 600,
	"iap_crystals_1500": 1500,
}


static func advance_quest(state: Dictionary, quest_id: String, delta: int) -> void:
	for q in state.get("shop", {}).get("daily_quests", []):
		if str(q.get("id", "")) == quest_id and not bool(q.get("claimed", false)):
			q["progress"] = mini(int(q.get("target", 1)), int(q.get("progress", 0)) + delta)


static func claim_community_reward(req_id: String, state: Dictionary) -> Dictionary:
	var settings: Dictionary = state["settings"]
	if bool(settings.get("community_reward_claimed", false)):
		return ApiEnvelopeScript.make_error(req_id, "ALREADY_CLAIMED", "Бонус сообщества уже получен.")
	settings["community_reward_claimed"] = true
	state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + 10
	return ApiEnvelopeScript.make_success(
		req_id,
		{"settings": settings.duplicate(true), "currencies": state["currencies"].duplicate(true)}
	)


static func purchase_shop_offer(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var offer_id := str(payload.get("offer_id", ""))
	var shop: Dictionary = state["shop"]
	var currencies: Dictionary = state["currencies"]

	for offer in shop.get("offers", []):
		if str(offer.get("id", "")) == offer_id:
			var cost := int(offer.get("cost_crystals", 0))
			if int(currencies["crystals"]) < cost:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов.")
			currencies["crystals"] = int(currencies["crystals"]) - cost + int(offer.get("crystals_grant", 0))
			currencies["money"] = float(currencies["money"]) + float(offer.get("money_grant", 0.0))
			var boost_add := int(offer.get("boost_sec_grant", 0))
			if boost_add > 0:
				state["economy"]["boost_multiplier"] = 2.0
				state["economy"]["boost_seconds_left"] = int(state["economy"].get("boost_seconds_left", 0)) + boost_add
				advance_quest(state, "q_watch_ads", 1)
			return ApiEnvelopeScript.make_success(
				req_id,
				{
					"currencies": currencies.duplicate(true),
					"economy": state["economy"].duplicate(true),
					"shop": shop.duplicate(true),
				}
			)

	for skin in shop.get("cosmetics", []):
		if str(skin.get("id", "")) == offer_id:
			if bool(skin.get("owned", false)):
				return ApiEnvelopeScript.make_error(req_id, "ALREADY_OWNED", "Скин уже приобретён.")
			var skin_cost := int(skin.get("cost_crystals", 0))
			if int(currencies["crystals"]) < skin_cost:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов.")
			currencies["crystals"] = int(currencies["crystals"]) - skin_cost
			skin["owned"] = true
			if str(skin.get("slot", "chip")) == "chip":
				shop["equipped_chip_skin"] = offer_id
			else:
				shop["equipped_rack_skin"] = offer_id
			return ApiEnvelopeScript.make_success(
				req_id,
				{"currencies": currencies.duplicate(true), "shop": shop.duplicate(true)}
			)

	return ApiEnvelopeScript.make_error(req_id, "OFFER_NOT_FOUND", "Товар не найден.")


static func equip_cosmetic(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var cosmetic_id := str(payload.get("cosmetic_id", ""))
	var shop: Dictionary = state["shop"]
	for skin in shop.get("cosmetics", []):
		if str(skin.get("id", "")) == cosmetic_id and bool(skin.get("owned", false)):
			if str(skin.get("slot", "chip")) == "chip":
				shop["equipped_chip_skin"] = cosmetic_id
			else:
				shop["equipped_rack_skin"] = cosmetic_id
			return ApiEnvelopeScript.make_success(req_id, {"shop": shop.duplicate(true)})
	return ApiEnvelopeScript.make_error(req_id, "COSMETIC_LOCKED", "Скин не куплен.")


static func claim_daily_quest(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var quest_id := str(payload.get("quest_id", ""))
	var shop: Dictionary = state["shop"]
	for q in shop.get("daily_quests", []):
		if str(q.get("id", "")) == quest_id:
			if bool(q.get("claimed", false)):
				return ApiEnvelopeScript.make_error(req_id, "QUEST_ALREADY_CLAIMED", "Награда уже забрана.")
			if int(q.get("progress", 0)) < int(q.get("target", 1)):
				return ApiEnvelopeScript.make_error(req_id, "QUEST_INCOMPLETE", "Задание ещё не выполнено.")
			q["claimed"] = true
			state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + int(q.get("reward_crystals", 0))
			state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + int(q.get("reward_tech_points", 0))
			return ApiEnvelopeScript.make_success(
				req_id,
				{"currencies": state["currencies"].duplicate(true), "shop": shop.duplicate(true)}
			)
	return ApiEnvelopeScript.make_error(req_id, "QUEST_NOT_FOUND", "Задание не найдено.")


## Проверяет HMAC-SHA256 подпись чека IAP и защиту от повторного начисления purchase_token (100% паритет с monetization_service.py).
static func verify_iap_receipt(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var store := str(payload.get("store", "google_play"))
	var product_id := str(payload.get("product_id", ""))
	var purchase_token := str(payload.get("purchase_token", "")).strip_edges()
	var receipt_sig := str(payload.get("receipt_signature", "")).strip_edges()

	if not IAP_CATALOG_CRYSTALS.has(product_id):
		return ApiEnvelopeScript.make_error(req_id, "UNKNOWN_IAP_PRODUCT", "Неизвестный SKU пакета кристаллов.")
	if purchase_token.length() < 6:
		return ApiEnvelopeScript.make_error(req_id, "INVALID_PURCHASE_TOKEN", "Некорректный токен покупки.")

	var ctx := HMACContext.new()
	ctx.start(HashingContext.HASH_SHA256, SANDBOX_WEBHOOK_SECRET.to_utf8_buffer())
	ctx.update(("%s:%s:%s" % [store, product_id, purchase_token]).to_utf8_buffer())
	var expected_sig := ctx.finish().hex_encode()
	if receipt_sig != expected_sig:
		return ApiEnvelopeScript.make_error(req_id, "INVALID_RECEIPT_SIGNATURE", "Чек магазина не прошёл верификацию.")

	var shop: Dictionary = state["shop"]
	var consumed: Array = shop.get("_consumed_iap_tokens", [])
	if consumed.has(purchase_token):
		return ApiEnvelopeScript.make_error(req_id, "RECEIPT_ALREADY_CONSUMED", "Чек уже был активирован.")
	consumed.append(purchase_token)
	shop["_consumed_iap_tokens"] = consumed

	var granted := int(IAP_CATALOG_CRYSTALS[product_id])
	state["currencies"]["crystals"] = int(state["currencies"]["crystals"]) + granted
	return ApiEnvelopeScript.make_success(
		req_id,
		{
			"granted_crystals": granted,
			"currencies": state["currencies"].duplicate(true),
		}
	)
