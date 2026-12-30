class_name ApiEnvelope
extends RefCounted
## Контракт JSON-конверта запросов и ответов между клиентом и FastAPI (common.py).


## Генерирует идемпотентный UUID v4 для заголовка/поля request_id.
static func generate_request_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bytes := PackedByteArray()
	bytes.resize(16)
	for i in range(16):
		bytes[i] = rng.randi_range(0, 255)
	# RFC 4122 UUID v4 bits
	bytes[6] = (bytes[6] & 0x0F) | 0x40
	bytes[8] = (bytes[8] & 0x3F) | 0x80

	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8),
		hex.substr(8, 4),
		hex.substr(12, 4),
		hex.substr(16, 4),
		hex.substr(20, 12)
	]


static func make_request(payload: Dictionary = {}, existing_request_id: String = "") -> Dictionary:
	var req_id := existing_request_id if not existing_request_id.is_empty() else generate_request_id()
	return {
		"request_id": req_id,
		"client_utc": int(Time.get_unix_time_from_system()),
		"payload": payload,
	}


static func make_success(request_id: String, data: Dictionary, server_utc: int = -1) -> Dictionary:
	var now_utc := server_utc if server_utc > 0 else int(Time.get_unix_time_from_system())
	return {
		"ok": true,
		"request_id": request_id,
		"server_utc": now_utc,
		"data": data,
		"error": null,
	}


static func make_error(request_id: String, code: String, message: String, retryable: bool = false) -> Dictionary:
	return {
		"ok": false,
		"request_id": request_id,
		"server_utc": int(Time.get_unix_time_from_system()),
		"data": {},
		"error": {
			"code": code,
			"message": message,
			"retryable": retryable,
		},
	}
