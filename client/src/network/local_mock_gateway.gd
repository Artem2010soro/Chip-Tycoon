class_name LocalMockGateway
extends "res://src/network/api_interface.gd"
## Оффлайн-реализация серверного API для UI-First разработки клиента (Этапы 0–4).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const MockSeedDataScript = preload("res://src/network/mock_seed_data.gd")
const Stage2OpsScript = preload("res://src/network/local_mock_stage2_ops.gd")
const MetaOpsScript = preload("res://src/network/local_mock_meta_ops.gd")
const SAVE_PATH := "user://local_mock_state_v1.json"

var _processed_requests: Dictionary = {}
var _state: Dictionary = {}


func _init() -> void:
	_load_or_seed_state()


func check_health() -> Dictionary:
	return ApiEnvelopeScript.make_success(
		ApiEnvelopeScript.generate_request_id(),
		{"status": "healthy", "mode": "local_mock", "api_version": "v1"}
	)


func fetch_bootstrap_state(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	_apply_lazy_income()
	var resp := ApiEnvelopeScript.make_success(req_id, _state.duplicate(true))
	_remember_request(req_id, resp)
	return resp


func claim_idle_income(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	var delta_money := _apply_lazy_income()
	_save_state()
	var resp := ApiEnvelopeScript.make_success(
		req_id,
		{
			"claimed_money": delta_money,
			"currencies": _state["currencies"].duplicate(true),
			"economy": _state["economy"].duplicate(true),
			"laboratory": _state.get("laboratory", {}).duplicate(true),
		}
	)
	_remember_request(req_id, resp)
	return resp


func update_client_settings(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	var payload: Dictionary = request.get("payload", {})
	var settings: Dictionary = _state.get("settings", {})
	for key in payload.keys():
		if settings.has(key):
			settings[key] = payload[key]
	_state["settings"] = settings
	_save_state()
	var resp := ApiEnvelopeScript.make_success(req_id, {"settings": settings.duplicate(true)})
	_remember_request(req_id, resp)
	return resp


func rename_player(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]

	var payload: Dictionary = request.get("payload", {})
	var clean_name := str(payload.get("new_nickname", "")).strip_edges()
	if clean_name.length() < 3 or clean_name.length() > 16:
		return ApiEnvelopeScript.make_error(req_id, "INVALID_NICKNAME", "Имя должно содержать от 3 до 16 символов.")

	var profile: Dictionary = _state["profile"]
	var currencies: Dictionary = _state["currencies"]
	var is_free := bool(profile.get("free_rename_available", false))
	var cost := 0 if is_free else int(profile.get("rename_cost_crystals", 50))
	if int(currencies.get("crystals", 0)) < cost:
		return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов для смены имени.")

	currencies["crystals"] = int(currencies["crystals"]) - cost
	profile["nickname"] = clean_name
	profile["free_rename_available"] = false
	_save_state()

	var resp := ApiEnvelopeScript.make_success(
		req_id,
		{"profile": profile.duplicate(true), "currencies": currencies.duplicate(true)}
	)
	_remember_request(req_id, resp)
	return resp


func fetch_leaderboard(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	var payload: Dictionary = request.get("payload", {})
	var board_type := str(payload.get("board_type", "best_chip"))
	_advance_quest("q_check_leaderboards", 1)
	_save_state()
	var board := MockSeedDataScript.build_leaderboard(board_type, _state["profile"])
	board["shop"] = _state["shop"].duplicate(true)
	return ApiEnvelopeScript.make_success(req_id, board)


func claim_community_reward(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	var settings: Dictionary = _state["settings"]
	if bool(settings.get("community_reward_claimed", false)):
		return ApiEnvelopeScript.make_error(req_id, "ALREADY_CLAIMED", "Бонус сообщества уже получен.")

	settings["community_reward_claimed"] = true
	_state["currencies"]["crystals"] = int(_state["currencies"]["crystals"]) + 10
	_save_state()
	var resp := ApiEnvelopeScript.make_success(
		req_id,
		{"settings": settings.duplicate(true), "currencies": _state["currencies"].duplicate(true)}
	)
	_remember_request(req_id, resp)
	return resp


func purchase_shop_offer(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]

	var offer_id := str(request.get("payload", {}).get("offer_id", ""))
	var shop: Dictionary = _state["shop"]
	var currencies: Dictionary = _state["currencies"]

	for offer in shop.get("offers", []):
		if str(offer.get("id", "")) == offer_id:
			var cost := int(offer.get("cost_crystals", 0))
			if int(currencies["crystals"]) < cost:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов.")
			currencies["crystals"] = int(currencies["crystals"]) - cost + int(offer.get("crystals_grant", 0))
			currencies["money"] = float(currencies["money"]) + float(offer.get("money_grant", 0.0))
			var boost_add := int(offer.get("boost_sec_grant", 0))
			if boost_add > 0:
				_state["economy"]["boost_multiplier"] = 2.0
				_state["economy"]["boost_seconds_left"] = int(_state["economy"].get("boost_seconds_left", 0)) + boost_add
			_save_state()
			var resp := ApiEnvelopeScript.make_success(
				req_id,
				{
					"currencies": currencies.duplicate(true),
					"economy": _state["economy"].duplicate(true),
					"shop": shop.duplicate(true),
				}
			)
			_remember_request(req_id, resp)
			return resp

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
			_save_state()
			var skin_resp := ApiEnvelopeScript.make_success(
				req_id,
				{"currencies": currencies.duplicate(true), "shop": shop.duplicate(true)}
			)
			_remember_request(req_id, skin_resp)
			return skin_resp

	return ApiEnvelopeScript.make_error(req_id, "OFFER_NOT_FOUND", "Товар не найден.")


func equip_cosmetic(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	var cosmetic_id := str(request.get("payload", {}).get("cosmetic_id", ""))
	var shop: Dictionary = _state["shop"]
	for skin in shop.get("cosmetics", []):
		if str(skin.get("id", "")) == cosmetic_id and bool(skin.get("owned", false)):
			if str(skin.get("slot", "chip")) == "chip":
				shop["equipped_chip_skin"] = cosmetic_id
			else:
				shop["equipped_rack_skin"] = cosmetic_id
			_save_state()
			return ApiEnvelopeScript.make_success(req_id, {"shop": shop.duplicate(true)})
	return ApiEnvelopeScript.make_error(req_id, "COSMETIC_LOCKED", "Скин не куплен.")


func claim_daily_quest(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	var quest_id := str(request.get("payload", {}).get("quest_id", ""))
	var shop: Dictionary = _state["shop"]
	for q in shop.get("daily_quests", []):
		if str(q.get("id", "")) == quest_id:
			if bool(q.get("claimed", false)):
				return ApiEnvelopeScript.make_error(req_id, "QUEST_ALREADY_CLAIMED", "Награда уже забрана.")
			if int(q.get("progress", 0)) < int(q.get("target", 1)):
				return ApiEnvelopeScript.make_error(req_id, "QUEST_INCOMPLETE", "Задание ещё не выполнено.")
			q["claimed"] = true
			_state["currencies"]["crystals"] = int(_state["currencies"]["crystals"]) + int(q.get("reward_crystals", 0))
			_state["currencies"]["tech_points"] = int(_state["currencies"]["tech_points"]) + int(q.get("reward_tech_points", 0))
			_save_state()
			var resp := ApiEnvelopeScript.make_success(
				req_id,
				{"currencies": _state["currencies"].duplicate(true), "shop": shop.duplicate(true)}
			)
			_remember_request(req_id, resp)
			return resp
	return ApiEnvelopeScript.make_error(req_id, "QUEST_NOT_FOUND", "Задание не найдено.")


func update_dc_allocation(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return Stage2OpsScript.update_dc_allocation(id, _state, p))


func upgrade_dc_infra(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return Stage2OpsScript.upgrade_dc_infra(id, _state, p))


func mount_dc_chip(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return Stage2OpsScript.mount_dc_chip(id, _state, p))


func fabricate_chip(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary):
		var r := Stage2OpsScript.fabricate_chip(id, _state, p)
		if r.get("ok", false):
			_advance_quest("q_release_chips", 1)
			r["data"]["shop"] = _state["shop"].duplicate(true)
		return r
	)


func start_lab_research(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return MetaOpsScript.start_lab_research(id, _state, p))


func speedup_lab_research(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return MetaOpsScript.speedup_lab_research(id, _state, p))


func unlock_lab_slot(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return MetaOpsScript.unlock_lab_slot(id, _state, p))


func list_market_chip(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return Stage2OpsScript.list_market_chip(id, _state, p))


func unlist_market_slot(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return Stage2OpsScript.unlist_market_slot(id, _state, p))


func reroll_pvp_targets(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return MetaOpsScript.reroll_pvp_targets(id, _state, p))


func execute_pvp_hack(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary): return MetaOpsScript.execute_pvp_hack(id, _state, p))


func mutate_clan(request: Dictionary) -> Dictionary:
	return _exec_stage2(request, func(id: String, p: Dictionary):
		return MetaOpsScript.mutate_clan(id, _state, str(p.get("action", "")), p)
	)


func _exec_stage2(request: Dictionary, handler: Callable) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	if _processed_requests.has(req_id):
		return _processed_requests[req_id]
	var resp: Dictionary = handler.call(req_id, request.get("payload", {}))
	if resp.get("ok", false):
		_save_state()
		_remember_request(req_id, resp)
	return resp


func _advance_quest(quest_id: String, delta: int) -> void:
	for q in _state.get("shop", {}).get("daily_quests", []):
		if str(q.get("id", "")) == quest_id and not bool(q.get("claimed", false)):
			q["progress"] = mini(int(q.get("target", 1)), int(q.get("progress", 0)) + delta)


func _apply_lazy_income() -> float:
	var now_utc := int(Time.get_unix_time_from_system())
	for slot in _state.get("laboratory", {}).get("slots", []):
		var active_id := str(slot.get("active_tech_id", ""))
		if not active_id.is_empty() and int(slot.get("ends_utc", 0)) > 0 and now_utc >= int(slot.get("ends_utc", 0)):
			MetaOpsScript.complete_lab_slot(_state, slot)
	var economy: Dictionary = _state["economy"]
	var last_claim := int(economy.get("last_claim_utc", now_utc))
	var elapsed := clampi(now_utc - last_claim, 0, 86400)
	economy["last_claim_utc"] = now_utc
	if elapsed <= 0:
		return 0.0
	var boost_left := maxi(0, int(economy.get("boost_seconds_left", 0)) - elapsed)
	economy["boost_seconds_left"] = boost_left
	if boost_left == 0:
		economy["boost_multiplier"] = 1.0
	var mult := float(economy.get("boost_multiplier", 1.0))
	var earned := (float(economy.get("net_income_per_min", 0.0)) * mult / 60.0) * float(elapsed)
	if earned > 0.0:
		_state["currencies"]["money"] = float(_state["currencies"]["money"]) + earned
		var stats: Dictionary = _state["profile"].get("stats", {})
		stats["total_money_earned"] = float(stats.get("total_money_earned", 0.0)) + earned
		stats["playtime_seconds"] = int(stats.get("playtime_seconds", 0)) + mini(elapsed, 60)
	return earned


func _remember_request(req_id: String, response: Dictionary) -> void:
	if _processed_requests.size() > 128:
		_processed_requests.clear()
	_processed_requests[req_id] = response


func _load_or_seed_state() -> void:
	var now_utc := int(Time.get_unix_time_from_system())
	var defaults := MockSeedDataScript.create_default_state(now_utc)
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("profile") and parsed.has("currencies"):
				_state = _merge_missing_defaults(parsed, defaults)
				_save_state()
				return
	_state = defaults
	_save_state()


func _merge_missing_defaults(target: Dictionary, defaults: Dictionary) -> Dictionary:
	for key in defaults.keys():
		if not target.has(key):
			target[key] = defaults[key].duplicate(true) if typeof(defaults[key]) in [TYPE_DICTIONARY, TYPE_ARRAY] else defaults[key]
		elif typeof(target[key]) == TYPE_DICTIONARY and typeof(defaults[key]) == TYPE_DICTIONARY:
			_merge_missing_defaults(target[key], defaults[key])
	return target


func _save_state() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_state, "\t"))
