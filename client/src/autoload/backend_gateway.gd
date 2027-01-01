extends Node
## Единая точка обращения клиента к серверной логике (Autoload: BackendGateway).
## UI никогда не мутирует балансы напрямую — только через методы BackendGateway (Dual-Mode: LocalMock / HttpFastApi).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const LocalMockGatewayScript = preload("res://src/network/local_mock_gateway.gd")
const HttpApiGatewayScript = preload("res://src/network/http_api_gateway.gd")
const FontRegistryScript = preload("res://src/theme/font_registry.gd")

enum Mode {
	LOCAL_MOCK,
	HTTP_FASTAPI,
}

var current_mode: Mode = Mode.LOCAL_MOCK
var endpoint_url: String = "http://127.0.0.1:8000/api/v1"
var network_status: String = "mock"
var last_latency_ms: int = 0
var _adapter: RefCounted


func _ready() -> void:
	FontRegistryScript.apply_to_project_theme()
	var env_url := OS.get_environment("CHIP_TYCOON_API_URL").strip_edges()
	if not env_url.is_empty():
		use_http_api(env_url)
	else:
		use_local_mock()


func use_local_mock() -> void:
	current_mode = Mode.LOCAL_MOCK
	network_status = "mock"
	last_latency_ms = 0
	_adapter = LocalMockGatewayScript.new()
	EventBus.network_status_changed.emit("MOCK", "mock", 0)


func use_http_api(url: String = "http://127.0.0.1:8000/api/v1", session_path: String = "user://http_session_v1.json") -> void:
	current_mode = Mode.HTTP_FASTAPI
	endpoint_url = url
	network_status = "connecting"
	var http_gw := HttpApiGatewayScript.new(url, session_path)
	http_gw.set_status_listener(_on_http_status_updated)
	_adapter = http_gw
	EventBus.network_status_changed.emit("ONLINE", "connecting", 0)


func is_online_mode() -> bool:
	return current_mode == Mode.HTTP_FASTAPI


func get_adapter() -> RefCounted:
	return _adapter


func check_health() -> Dictionary:
	return _finish(_adapter.check_health())


func bind_platform_account(provider: String, platform_token: String) -> Dictionary:
	if current_mode == Mode.HTTP_FASTAPI and _adapter.has_method("bind_platform_account"):
		return _finish(_adapter.bind_platform_account(provider, platform_token))
	return update_settings({"cloud_linked": true})


func start_pvp_session(target_id: String, exploit_id: String) -> Dictionary:
	if current_mode == Mode.HTTP_FASTAPI and _adapter.has_method("start_pvp_session"):
		return _finish(_adapter.start_pvp_session(target_id, exploit_id))
	return ApiEnvelopeScript.make_success(ApiEnvelopeScript.generate_request_id(), {"battle_id": "mock_btl", "recovered": false})


func recover_pvp_session(battle_id: String) -> Dictionary:
	if current_mode == Mode.HTTP_FASTAPI and _adapter.has_method("recover_pvp_session"):
		return _finish(_adapter.recover_pvp_session(battle_id))
	return ApiEnvelopeScript.make_error(ApiEnvelopeScript.generate_request_id(), "MOCK_MODE", "Сессии Redis активны только в онлайн-режиме.")


func fetch_bootstrap_state() -> Dictionary:
	return _finish(_adapter.fetch_bootstrap_state(ApiEnvelopeScript.make_request()))


func claim_idle_income() -> Dictionary:
	return _finish(_adapter.claim_idle_income(ApiEnvelopeScript.make_request()))


func claim_afk_income(double_via_ad: bool = false) -> Dictionary:
	return _finish(_adapter.claim_afk_income(ApiEnvelopeScript.make_request({"double_via_ad": double_via_ad})))


func update_settings(patch: Dictionary) -> Dictionary:
	return _finish(_adapter.update_client_settings(ApiEnvelopeScript.make_request(patch)))


func rename_player(new_nickname: String) -> Dictionary:
	return _finish(_adapter.rename_player(ApiEnvelopeScript.make_request({"new_nickname": new_nickname})))


func fetch_leaderboard(board_type: String) -> Dictionary:
	return _finish(_adapter.fetch_leaderboard(ApiEnvelopeScript.make_request({"board_type": board_type})))


func claim_community_reward() -> Dictionary:
	return _finish(_adapter.claim_community_reward(ApiEnvelopeScript.make_request()))


func purchase_shop_offer(offer_id: String) -> Dictionary:
	return _finish(_adapter.purchase_shop_offer(ApiEnvelopeScript.make_request({"offer_id": offer_id})))


func equip_cosmetic(cosmetic_id: String) -> Dictionary:
	return _finish(_adapter.equip_cosmetic(ApiEnvelopeScript.make_request({"cosmetic_id": cosmetic_id})))


func claim_daily_quest(quest_id: String) -> Dictionary:
	return _finish(_adapter.claim_daily_quest(ApiEnvelopeScript.make_request({"quest_id": quest_id})))


func update_dc_allocation(farm_pct: int, firewall_pct: int, attack_pct: int) -> Dictionary:
	return _finish(_adapter.update_dc_allocation(ApiEnvelopeScript.make_request({
		"farm_pct": farm_pct,
		"firewall_pct": firewall_pct,
		"attack_pct": attack_pct,
	})))


func upgrade_dc_infra(upgrade_id: String) -> Dictionary:
	return _finish(_adapter.upgrade_dc_infra(ApiEnvelopeScript.make_request({"upgrade_id": upgrade_id})))


func mount_dc_chip(chip_id: String, rack_id: String = "", slot_index: int = -1) -> Dictionary:
	return _finish(_adapter.mount_dc_chip(ApiEnvelopeScript.make_request({
		"chip_id": chip_id,
		"rack_id": rack_id,
		"slot_index": slot_index,
	})))


func fabricate_chip(blueprint: Dictionary, target: String) -> Dictionary:
	return _finish(_adapter.fabricate_chip(ApiEnvelopeScript.make_request({
		"blueprint": blueprint,
		"target": target,
	})))


func start_lab_research(tech_id: String) -> Dictionary:
	return _finish(_adapter.start_lab_research(ApiEnvelopeScript.make_request({"tech_id": tech_id})))


func speedup_lab_research(slot_index: int, mode: String) -> Dictionary:
	return _finish(_adapter.speedup_lab_research(ApiEnvelopeScript.make_request({
		"slot_index": slot_index,
		"mode": mode,
	})))


func unlock_lab_slot(slot_index: int) -> Dictionary:
	return _finish(_adapter.unlock_lab_slot(ApiEnvelopeScript.make_request({"slot_index": slot_index})))


func list_market_chip(slot_index: int, chip_id: String) -> Dictionary:
	return _finish(_adapter.list_market_chip(ApiEnvelopeScript.make_request({
		"slot_index": slot_index,
		"chip_id": chip_id,
	})))


func unlist_market_slot(slot_index: int) -> Dictionary:
	return _finish(_adapter.unlist_market_slot(ApiEnvelopeScript.make_request({"slot_index": slot_index})))


func reroll_pvp_targets(mode: String) -> Dictionary:
	return _finish(_adapter.reroll_pvp_targets(ApiEnvelopeScript.make_request({"mode": mode})))


func execute_pvp_hack(target_id: String, exploit_id: String) -> Dictionary:
	return _finish(_adapter.execute_pvp_hack(ApiEnvelopeScript.make_request({
		"target_id": target_id,
		"exploit_id": exploit_id,
	})))


func mutate_clan(action: String, extra: Dictionary = {}) -> Dictionary:
	var payload := extra.duplicate(true)
	payload["action"] = action
	return _finish(_adapter.mutate_clan(ApiEnvelopeScript.make_request(payload)))


func buy_pvp_exploit(exploit_id: String) -> Dictionary:
	return _finish(_adapter.buy_pvp_exploit(ApiEnvelopeScript.make_request({"exploit_id": exploit_id})))


func claim_spontaneous_ad_bonus() -> Dictionary:
	return _finish(_adapter.claim_spontaneous_ad_bonus(ApiEnvelopeScript.make_request()))


func verify_iap_receipt(store: String, product_id: String, purchase_token: String, receipt_signature: String) -> Dictionary:
	return _finish(_adapter.verify_iap_receipt(ApiEnvelopeScript.make_request({
		"store": store,
		"product_id": product_id,
		"purchase_token": purchase_token,
		"receipt_signature": receipt_signature,
	})))


func _on_http_status_updated(state_name: String, latency_ms: int) -> void:
	network_status = state_name
	last_latency_ms = latency_ms
	EventBus.network_status_changed.emit.call_deferred("ONLINE", state_name, latency_ms)


func _finish(response: Dictionary) -> Dictionary:
	if response.get("ok", false):
		TimeService.sync_with_server_utc(int(response.get("server_utc", 0)))
	return response
