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
	return ApiEnvelopeScript.make_error(
		ApiEnvelopeScript.generate_request_id(),
		"HTTP_GATEWAY_STUB",
		"HttpApiGateway подготовлен как каркас; активен LocalMockGateway до Этапа 5.",
		true
	)


func fetch_bootstrap_state(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	return ApiEnvelopeScript.make_error(req_id, "HTTP_GATEWAY_STUB", "Используйте LocalMockGateway на Этапе 0-4.", true)


func claim_idle_income(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	return ApiEnvelopeScript.make_error(req_id, "HTTP_GATEWAY_STUB", "Используйте LocalMockGateway на Этапе 0-4.", true)


func update_client_settings(request: Dictionary) -> Dictionary:
	var req_id: String = request.get("request_id", ApiEnvelopeScript.generate_request_id())
	return ApiEnvelopeScript.make_error(req_id, "HTTP_GATEWAY_STUB", "Используйте LocalMockGateway на Этапе 0-4.", true)
