class_name HttpJsonClient
extends RefCounted
## Низкоуровневый HTTP/1.1 + Gzip клиент на базе HTTPClient с экспоненциальными ретраями без смены request_id.

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")

var host: String = "127.0.0.1"
var port: int = 8000
var use_tls: bool = false
var base_prefix: String = "/api/v1"
var max_retries: int = 2
var timeout_ms: int = 6000

var last_latency_ms: int = 0
var last_was_gzip: bool = false
var total_requests_sent: int = 0
var simulated_drop_count: int = 0
var status_callback: Callable = Callable()


func _init(endpoint_url: String = "http://127.0.0.1:8000/api/v1") -> void:
	configure_endpoint(endpoint_url)


func configure_endpoint(endpoint_url: String) -> void:
	var clean := endpoint_url.strip_edges()
	if clean.ends_with("/"):
		clean = clean.left(clean.length() - 1)
	use_tls = clean.begins_with("https://")
	var without_scheme := clean.trim_prefix("https://").trim_prefix("http://")
	var slash_idx := without_scheme.find("/")
	var authority := without_scheme if slash_idx < 0 else without_scheme.left(slash_idx)
	base_prefix = "" if slash_idx < 0 else without_scheme.substr(slash_idx)

	var colon_idx := authority.rfind(":")
	if colon_idx > 0:
		host = authority.left(colon_idx)
		port = int(authority.substr(colon_idx + 1))
	else:
		host = authority
		port = 443 if use_tls else 80


func build_headers(request_id: String, auth_token: String) -> PackedStringArray:
	var headers := PackedStringArray([
		"Host: %s:%d" % [host, port],
		"Content-Type: application/json",
		"Accept: application/json",
		"Accept-Encoding: gzip",
		"X-Request-ID: %s" % request_id,
	])
	if not auth_token.is_empty():
		headers.append("Authorization: Bearer %s" % auth_token)
	return headers


## Выполняет запрос с авто-повторами при обрыве связи или 5xx/429, строго сохраняя исходный request_id.
func send_json(
	method: int,
	subpath: String,
	body_dict: Dictionary,
	request_id: String,
	auth_token: String
) -> Dictionary:
	var req_id := request_id if not request_id.is_empty() else ApiEnvelopeScript.generate_request_id()
	var body_text := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body_dict)
	var full_path := base_prefix + subpath
	var headers := build_headers(req_id, auth_token)

	var last_err: Dictionary = {}
	for attempt in range(max_retries + 1):
		if attempt > 0:
			_notify_status("retrying", last_latency_ms)
			OS.delay_msec(45 * attempt)

		if simulated_drop_count > 0:
			simulated_drop_count -= 1
			total_requests_sent += 1
			last_err = ApiEnvelopeScript.make_error(req_id, "SIMULATED_DROP", "Симуляция потери пакета мобильной сети.", true)
			continue

		var outcome := _execute_once(method, full_path, headers, body_text, req_id)
		total_requests_sent += 1
		var http_code := int(outcome.get("_http_code", 0))
		outcome.erase("_http_code")

		if outcome.get("ok", false):
			_notify_status("online", last_latency_ms)
			return outcome

		last_err = outcome
		var is_retryable := bool(outcome.get("error", {}).get("retryable", false)) or http_code >= 500 or http_code == 429 or http_code == 0
		if http_code == 401 or not is_retryable:
			if http_code > 0:
				_notify_status("online", last_latency_ms)
			else:
				_notify_status("offline", 0)
			last_err["_http_code"] = http_code
			return last_err

	_notify_status("offline", 0)
	return last_err


func _execute_once(
	method: int,
	full_path: String,
	headers: PackedStringArray,
	body_text: String,
	req_id: String
) -> Dictionary:
	var start_ms := Time.get_ticks_msec()
	var http := HTTPClient.new()
	var tls_opts: TLSOptions = TLSOptions.client() if use_tls else null
	var err := http.connect_to_host(host, port, tls_opts)
	if err != OK:
		return _net_err(req_id, "CONNECT_FAILED", "Не удалось подключиться к %s:%d." % [host, port])

	while http.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		http.poll()
		if Time.get_ticks_msec() - start_ms > timeout_ms:
			http.close()
			return _net_err(req_id, "CONNECT_TIMEOUT", "Таймаут соединения с сервером.")
		OS.delay_msec(2)

	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		http.close()
		return _net_err(req_id, "HOST_UNREACHABLE", "Сервер недоступен (статус %d)." % http.get_status())

	err = http.request(method, full_path, headers, body_text)
	if err != OK:
		http.close()
		return _net_err(req_id, "REQUEST_SEND_FAILED", "Ошибка отправки HTTP-запроса.")

	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		if Time.get_ticks_msec() - start_ms > timeout_ms:
			http.close()
			return _net_err(req_id, "RESPONSE_TIMEOUT", "Превышено время ожидания ответа сервера.")
		OS.delay_msec(2)

	var code := http.get_response_code()
	var resp_headers := http.get_response_headers_as_dictionary()
	var raw := PackedByteArray()
	while http.get_status() == HTTPClient.STATUS_BODY:
		http.poll()
		var chunk := http.read_response_body_chunk()
		if chunk.size() > 0:
			raw.append_array(chunk)
		else:
			OS.delay_msec(1)
		if Time.get_ticks_msec() - start_ms > timeout_ms:
			http.close()
			return _net_err(req_id, "BODY_TIMEOUT", "Обрыв потока данных ответа.")
	http.close()

	last_latency_ms = maxi(1, Time.get_ticks_msec() - start_ms)
	var decoded_bytes := _maybe_gunzip(raw, resp_headers)
	var text := decoded_bytes.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		var bad := _net_err(req_id, "INVALID_JSON", "Некорректный JSON от сервера (HTTP %d)." % code)
		bad["_http_code"] = code
		return bad

	var env: Dictionary = parsed
	env["_http_code"] = code
	return env


func _maybe_gunzip(raw: PackedByteArray, resp_headers: Dictionary) -> PackedByteArray:
	last_was_gzip = false
	if raw.is_empty():
		return raw
	var is_gzip_hdr := false
	for k in resp_headers.keys():
		if str(k).to_lower() == "content-encoding" and str(resp_headers[k]).to_lower().contains("gzip"):
			is_gzip_hdr = true
			break
	var is_gzip_magic := raw.size() >= 2 and raw[0] == 0x1F and raw[1] == 0x8B
	if is_gzip_hdr or is_gzip_magic:
		var unzipped := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if not unzipped.is_empty():
			last_was_gzip = true
			return unzipped
	return raw


func _net_err(req_id: String, code: String, msg: String) -> Dictionary:
	var err := ApiEnvelopeScript.make_error(req_id, code, msg, true)
	err["_http_code"] = 0
	return err


func _notify_status(state_name: String, latency: int) -> void:
	if status_callback.is_valid():
		status_callback.call(state_name, latency)
