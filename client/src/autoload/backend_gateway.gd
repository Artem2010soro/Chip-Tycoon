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


func _finish(response: Dictionary) -> Dictionary:
	if response.get("ok", false):
		TimeService.sync_with_server_utc(int(response.get("server_utc", 0)))
	return response
