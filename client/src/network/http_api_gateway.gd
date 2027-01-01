class_name HttpApiGateway
extends "res://src/network/api_interface.gd"
## Боевой HTTP/JSON + Gzip адаптер клиента для авторитарного сервера FastAPI (Этап 5, US-504).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const HttpJsonClientScript = preload("res://src/network/http_json_client.gd")
const DEFAULT_SESSION_PATH := "user://http_session_v1.json"

var base_url: String = "http://127.0.0.1:8000/api/v1"
var auth_token: String = ""
var device_fingerprint: String = ""
var active_battle_id: String = ""
var session_save_path: String = DEFAULT_SESSION_PATH
var _client: RefCounted


func _init(endpoint_url: String = "http://127.0.0.1:8000/api/v1", custom_session_path: String = DEFAULT_SESSION_PATH) -> void:
	base_url = endpoint_url
	session_save_path = custom_session_path
	_client = HttpJsonClientScript.new(endpoint_url)
	_load_or_init_session()


func set_status_listener(listener: Callable) -> void:
	_client.status_callback = listener


func build_headers(request_id: String) -> PackedStringArray:
	return _client.build_headers(request_id, auth_token)


func get_total_requests_sent() -> int:
	return int(_client.total_requests_sent)


func get_last_latency_ms() -> int:
	return int(_client.last_latency_ms)


func was_last_response_gzip() -> bool:
	return bool(_client.last_was_gzip)


func simulate_next_network_drops(drop_count: int) -> void:
	_client.simulated_drop_count = maxi(0, drop_count)


func ensure_authenticated() -> Dictionary:
	if not auth_token.is_empty():
		return {"ok": true, "access_token": auth_token}
	return authenticate_guest(ApiEnvelopeScript.generate_request_id())


func authenticate_guest(req_id: String) -> Dictionary:
	var platform := "android" if OS.get_name() == "Android" else ("ios" if OS.get_name() == "iOS" else "desktop")
	var body := {
		"request_id": req_id,
		"client_utc": int(Time.get_unix_time_from_system()),
		"device_fingerprint": device_fingerprint,
		"platform": platform,
		"locale": "RU",
	}
	var resp: Dictionary = _client.send_json(HTTPClient.METHOD_POST, "/auth/guest", body, req_id, "")
	resp.erase("_http_code")
	if resp.get("ok", false):
		var data: Dictionary = resp.get("data", {})
		auth_token = str(data.get("access_token", ""))
		_save_session()
	return resp


func bind_platform_account(provider: String, platform_token: String) -> Dictionary:
	var req := ApiEnvelopeScript.make_request({"provider": provider, "platform_token": platform_token})
	var resp := _authed_call(HTTPClient.METHOD_POST, "/auth/bind-platform", req)
	if resp.get("ok", false):
		var new_tok := str(resp.get("data", {}).get("access_token", ""))
		if not new_tok.is_empty():
			auth_token = new_tok
			_save_session()
	return resp


func check_health() -> Dictionary:
	var req_id := ApiEnvelopeScript.generate_request_id()
	var resp: Dictionary = _client.send_json(HTTPClient.METHOD_GET, "/ping", {}, req_id, auth_token)
	resp.erase("_http_code")
	return resp


func fetch_bootstrap_state(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/economy/bootstrap", request)


func claim_idle_income(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/economy/claim-idle", request)


func claim_afk_income(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/economy/claim-afk", request)


func update_client_settings(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_PATCH, "/profile/settings", request)


func rename_player(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/profile/rename", request)


func fetch_leaderboard(request: Dictionary) -> Dictionary:
	var board_type := str(request.get("payload", {}).get("board_type", "best_chip"))
	return _authed_call(HTTPClient.METHOD_GET, "/leaderboards/" + board_type, request)


func claim_community_reward(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/community-reward", request)


func purchase_shop_offer(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/purchase", request)


func equip_cosmetic(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/equip-cosmetic", request)


func claim_daily_quest(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/claim-quest", request)


func claim_spontaneous_ad_bonus(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/spontaneous-bonus", request)


func verify_iap_receipt(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/monetization/verify-iap", request)


func update_dc_allocation(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/datacenter/allocation", request)


func upgrade_dc_infra(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/datacenter/upgrade", request)


func mount_dc_chip(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/datacenter/mount", request)


func fabricate_chip(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/chips/fabricate", request)


func start_lab_research(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/laboratory/start", request)


func speedup_lab_research(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/laboratory/speedup", request)


func unlock_lab_slot(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/laboratory/unlock-slot", request)


func list_market_chip(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/market/list", request)


func unlist_market_slot(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/market/unlist", request)


func reroll_pvp_targets(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/pvp/reroll", request)


func buy_pvp_exploit(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/pvp/buy-exploit", request)


func start_pvp_session(target_id: String, exploit_id: String) -> Dictionary:
	var req := ApiEnvelopeScript.make_request({"target_id": target_id, "exploit_id": exploit_id})
	var resp := _authed_call(HTTPClient.METHOD_POST, "/pvp/start-session", req)
	if resp.get("ok", false):
		active_battle_id = str(resp.get("data", {}).get("battle_id", ""))
	return resp


func recover_pvp_session(battle_id: String) -> Dictionary:
	var bid := battle_id if not battle_id.is_empty() else active_battle_id
	if bid.is_empty():
		return ApiEnvelopeScript.make_error(ApiEnvelopeScript.generate_request_id(), "NO_BATTLE_ID", "Нет активного battle_id.")
	var req := ApiEnvelopeScript.make_request()
	return _authed_call(HTTPClient.METHOD_GET, "/pvp/session/" + bid, req)


func execute_pvp_hack(request: Dictionary) -> Dictionary:
	var payload: Dictionary = request.get("payload", {}).duplicate(true)
	if active_battle_id.is_empty():
		var s_resp := start_pvp_session(str(payload.get("target_id", "")), str(payload.get("exploit_id", "none")))
		if s_resp.get("ok", false):
			active_battle_id = str(s_resp.get("data", {}).get("battle_id", ""))
	if not active_battle_id.is_empty():
		payload["battle_id"] = active_battle_id
	var enriched := {
		"request_id": str(request.get("request_id", ApiEnvelopeScript.generate_request_id())),
		"client_utc": int(request.get("client_utc", Time.get_unix_time_from_system())),
		"payload": payload,
	}
	var resp := _authed_call(HTTPClient.METHOD_POST, "/pvp/hack", enriched)
	if resp.get("ok", false):
		active_battle_id = ""
	return resp


func mutate_clan(request: Dictionary) -> Dictionary:
	return _authed_call(HTTPClient.METHOD_POST, "/clans/mutate", request)


func _authed_call(method: int, subpath: String, request: Dictionary) -> Dictionary:
	var req_id := str(request.get("request_id", ApiEnvelopeScript.generate_request_id()))
	if auth_token.is_empty():
		var auth_resp := ensure_authenticated()
		if not auth_resp.get("ok", false):
			return auth_resp

	var resp: Dictionary = _client.send_json(method, subpath, request, req_id, auth_token)
	var http_code := int(resp.get("_http_code", 0))
	resp.erase("_http_code")
	if http_code == 401:
		auth_token = ""
		var reauth := authenticate_guest(ApiEnvelopeScript.generate_request_id())
		if not reauth.get("ok", false):
			return reauth
		resp = _client.send_json(method, subpath, request, req_id, auth_token)
		resp.erase("_http_code")
	return resp


func _load_or_init_session() -> void:
	if not session_save_path.is_empty() and FileAccess.file_exists(session_save_path):
		var f := FileAccess.open(session_save_path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				device_fingerprint = str(parsed.get("device_fingerprint", ""))
				if str(parsed.get("base_url", "")) == base_url:
					auth_token = str(parsed.get("auth_token", ""))
	if device_fingerprint.is_empty():
		device_fingerprint = "fp_" + ApiEnvelopeScript.generate_request_id().replace("-", "")
		_save_session()


func _save_session() -> void:
	if session_save_path.is_empty():
		return
	var f := FileAccess.open(session_save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"base_url": base_url,
			"device_fingerprint": device_fingerprint,
			"auth_token": auth_token,
		}, "\t"))
