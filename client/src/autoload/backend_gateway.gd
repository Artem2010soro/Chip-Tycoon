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
	var resp: Dictionary = _adapter.fetch_bootstrap_state(ApiEnvelopeScript.make_request())
	_sync_clock(resp)
	return resp


func claim_idle_income() -> Dictionary:
	var resp: Dictionary = _adapter.claim_idle_income(ApiEnvelopeScript.make_request())
	_sync_clock(resp)
	return resp


func update_settings(patch: Dictionary) -> Dictionary:
	var resp: Dictionary = _adapter.update_client_settings(ApiEnvelopeScript.make_request(patch))
	_sync_clock(resp)
	return resp


func _sync_clock(response: Dictionary) -> void:
	if response.get("ok", false):
		TimeService.sync_with_server_utc(int(response.get("server_utc", 0)))
