extends Node
## Единая точка обращения клиента к серверной логике (Autoload: BackendGateway).
## UI никогда не мутирует балансы напрямую — только через методы BackendGateway.

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const LocalMockGatewayScript = preload("res://src/network/local_mock_gateway.gd")
const HttpApiGatewayScript = preload("res://src/network/http_api_gateway.gd")
const FontRegistryScript = preload("res://src/theme/font_registry.gd")

enum Mode {
	LOCAL_MOCK,
	HTTP_FASTAPI,
}

var current_mode: Mode = Mode.LOCAL_MOCK
var _adapter: RefCounted


func _ready() -> void:
	FontRegistryScript.apply_to_project_theme()
	use_local_mock()


func use_local_mock() -> void:
	current_mode = Mode.LOCAL_MOCK
	_adapter = LocalMockGatewayScript.new()


func use_http_api(endpoint_url: String = "http://127.0.0.1:8000/api/v1") -> void:
	current_mode = Mode.HTTP_FASTAPI
	_adapter = HttpApiGatewayScript.new(endpoint_url)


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


func _finish(response: Dictionary) -> Dictionary:
	if response.get("ok", false):
		TimeService.sync_with_server_utc(int(response.get("server_utc", 0)))
	return response
