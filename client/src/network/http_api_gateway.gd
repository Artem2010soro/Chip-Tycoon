class_name HttpApiGateway
extends "res://src/network/api_interface.gd"
## Заготовка HTTP/JSON + Gzip клиента для работы с авторитарным FastAPI сервером (Этап 5).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")

var base_url: String = "http://127.0.0.1:8000/api/v1"
var auth_token: String = ""
var max_retries: int = 2
var timeout_sec: float = 8.0


func _init(endpoint_url: String = "http://127.0.0.1:8000/api/v1") -> void:
	base_url = endpoint_url


func build_headers(request_id: String) -> PackedStringArray:
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Accept-Encoding: gzip",
		"X-Request-ID: %s" % request_id,
	])
	if not auth_token.is_empty():
		headers.append("Authorization: Bearer %s" % auth_token)
	return headers


func check_health() -> Dictionary:
	return _stub_response(ApiEnvelopeScript.generate_request_id())


func fetch_bootstrap_state(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func claim_idle_income(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func claim_afk_income(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func update_client_settings(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func rename_player(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func fetch_leaderboard(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func claim_community_reward(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func purchase_shop_offer(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func equip_cosmetic(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func claim_daily_quest(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func update_dc_allocation(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func upgrade_dc_infra(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func mount_dc_chip(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func fabricate_chip(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func start_lab_research(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func speedup_lab_research(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func unlock_lab_slot(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func list_market_chip(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func unlist_market_slot(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func reroll_pvp_targets(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func execute_pvp_hack(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func mutate_clan(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func buy_pvp_exploit(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func claim_spontaneous_ad_bonus(request: Dictionary) -> Dictionary:
	return _stub_response(str(request.get("request_id", "")))


func _stub_response(req_id: String) -> Dictionary:
	var id := req_id if not req_id.is_empty() else ApiEnvelopeScript.generate_request_id()
	return ApiEnvelopeScript.make_error(
		id,
		"HTTP_GATEWAY_STUB",
		"HttpApiGateway подготовлен как каркас; используйте LocalMockGateway на Этапах 0–4.",
		true
	)
