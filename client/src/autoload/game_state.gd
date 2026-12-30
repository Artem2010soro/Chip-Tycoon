extends Node
## Реактивный клиентский стейт, гидрируемый ответами BackendGateway (Autoload: GameState).

const SYNC_INTERVAL_SEC := 1.0

var profile: Dictionary = {}
var currencies: Dictionary = {}
var economy: Dictionary = {}
var settings: Dictionary = {}
var notifications: Dictionary = {}
var active_tab: int = EventBus.TabId.DATACENTER

var _sync_accum: float = 0.0


func _ready() -> void:
	bootstrap()


func _process(delta: float) -> void:
	_sync_accum += delta
	if _sync_accum >= SYNC_INTERVAL_SEC:
		_sync_accum = 0.0
		_tick_passive_sync()


func bootstrap() -> void:
	var resp := BackendGateway.fetch_bootstrap_state()
	if not resp.get("ok", false):
		push_warning("GameState: bootstrap failed: %s" % str(resp.get("error")))
		return

	var data: Dictionary = resp.get("data", {})
	profile = data.get("profile", {})
	currencies = data.get("currencies", {})
	economy = data.get("economy", {})
	settings = data.get("settings", {})
	notifications = data.get("notifications", {})

	AudioHaptics.apply_settings(settings)
	EventBus.state_bootstrapped.emit(data)
	EventBus.profile_updated.emit(profile)
	EventBus.currencies_updated.emit(currencies)
	EventBus.economy_updated.emit(economy)
	EventBus.settings_updated.emit(settings)


func set_battery_saver(enabled: bool) -> void:
	var resp := BackendGateway.update_settings({"battery_saver": enabled})
	if resp.get("ok", false):
		settings = resp["data"].get("settings", settings)
		AudioHaptics.apply_settings(settings)
		EventBus.settings_updated.emit(settings)


func _tick_passive_sync() -> void:
	if economy.is_empty():
		return
	var resp := BackendGateway.claim_idle_income()
	if resp.get("ok", false):
		var data: Dictionary = resp.get("data", {})
		currencies = data.get("currencies", currencies)
		economy = data.get("economy", economy)
		EventBus.currencies_updated.emit(currencies)
		EventBus.economy_updated.emit(economy)
