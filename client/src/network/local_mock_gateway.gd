class_name LocalMockGateway
extends "res://src/network/api_interface.gd"
## Оффлайн-реализация серверного API для UI-First разработки клиента.
## Принимает и возвращает структуры JSON, идентичные контрактам FastAPI (app/schemas/).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const SAVE_PATH := "user://local_mock_state_v1.json"

var _processed_requests: Dictionary = {}
var _state: Dictionary = {}


func _init() -> void:
	_load_or_seed_state()


func check_health() -> Dictionary:
	return ApiEnvelopeScript.make_success(
		ApiEnvelopeScript.generate_request_id(),
		{
			"status": "healthy",
			"mode": "local_mock",
			"api_version": "v1",
		}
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


func _apply_lazy_income() -> float:
	var now_utc := int(Time.get_unix_time_from_system())
	var economy: Dictionary = _state["economy"]
	var last_claim: int = int(economy.get("last_claim_utc", now_utc))
	var elapsed := clampi(now_utc - last_claim, 0, 86400)
	economy["last_claim_utc"] = now_utc
	if elapsed <= 0:
		return 0.0

	var net_per_min: float = float(economy.get("net_income_per_min", 0.0))
	var multiplier: float = float(economy.get("boost_multiplier", 1.0))
	var earned := (net_per_min * multiplier / 60.0) * float(elapsed)
	if earned > 0.0:
		_state["currencies"]["money"] = float(_state["currencies"]["money"]) + earned
	return earned


func _remember_request(req_id: String, response: Dictionary) -> void:
	if _processed_requests.size() > 128:
		_processed_requests.clear()
	_processed_requests[req_id] = response


func _load_or_seed_state() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("profile") and parsed.has("currencies"):
				_state = parsed
				return

	var now_utc := int(Time.get_unix_time_from_system())
	_state = {
		"profile": {
			"player_id": "cxvErZf4qtQ33aAMbbjuVb6dcp8s",
			"nickname": "Asortini",
			"free_rename_available": false,
			"country_code": "RU",
			"country_name": "РОССИЯ",
			"clan_tag": "HESH",
			"clan_name": "RUSSIA",
			"tech_node_label": "7NM",
			"datacenter_power": 9580.0,
			"best_chip_score": 9580.0,
			"hack_rating": 1484,
			"created_at_label": "дек. 2026 г.",
		},
		"currencies": {
			"money": 9660000000.0,
			"crystals": 251,
			"tech_points": 35,
		},
		"economy": {
			"gross_income_per_min": 91500000.0,
			"electricity_cost_per_min": 8500000.0,
			"net_income_per_min": 83000000.0,
			"boost_multiplier": 2.0,
			"boost_seconds_left": 421,
			"power_used_kw": 4.7,
			"power_limit_kw": 6.7,
			"hall_temp_c": 77.0,
			"throttle_temp_c": 83.0,
			"power_saving_active": false,
			"allocation": {
				"farm_pct": 65,
				"firewall_pct": 20,
				"attack_pct": 15,
			},
			"last_claim_utc": now_utc,
		},
		"settings": {
			"music_volume": 30,
			"sfx_volume": 30,
			"haptics_enabled": true,
			"battery_saver": false,
			"notifications_enabled": true,
			"notify_daily": true,
			"notify_timers": true,
			"notify_clan": true,
			"language": "ru",
		},
		"notifications": {
			"market": "emerald",
			"chip_designer": "cyan",
			"datacenter": "",
			"laboratory": "emerald",
			"pvp": "",
			"clans": "emerald",
		},
	}
	_save_state()


func _save_state() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_state, "\t"))
