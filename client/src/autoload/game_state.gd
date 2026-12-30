extends Node
## Реактивный клиентский стейт, гидрируемый ответами BackendGateway (Autoload: GameState).

const SYNC_INTERVAL_SEC := 1.0

var profile: Dictionary = {}
var currencies: Dictionary = {}
var economy: Dictionary = {}
var settings: Dictionary = {}
var shop: Dictionary = {}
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
	_apply_state_patch(data)
	EventBus.state_bootstrapped.emit(data)


func update_settings(patch: Dictionary) -> Dictionary:
	var resp := BackendGateway.update_settings(patch)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func set_battery_saver(enabled: bool) -> void:
	update_settings({"battery_saver": enabled})


func rename_player(new_nickname: String) -> Dictionary:
	var resp := BackendGateway.rename_player(new_nickname)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func fetch_leaderboard(board_type: String) -> Dictionary:
	var resp := BackendGateway.fetch_leaderboard(board_type)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func claim_community_reward() -> Dictionary:
	var resp := BackendGateway.claim_community_reward()
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func purchase_shop_offer(offer_id: String) -> Dictionary:
	var resp := BackendGateway.purchase_shop_offer(offer_id)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func equip_cosmetic(cosmetic_id: String) -> Dictionary:
	var resp := BackendGateway.equip_cosmetic(cosmetic_id)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func claim_daily_quest(quest_id: String) -> Dictionary:
	var resp := BackendGateway.claim_daily_quest(quest_id)
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
	return resp


func has_claimable_quests() -> bool:
	for q in shop.get("daily_quests", []):
		if not bool(q.get("claimed", false)) and int(q.get("progress", 0)) >= int(q.get("target", 1)):
			return true
	return false


func _apply_state_patch(data: Dictionary) -> void:
	if data.has("profile"):
		profile = data["profile"]
		EventBus.profile_updated.emit(profile)
	if data.has("currencies"):
		currencies = data["currencies"]
		EventBus.currencies_updated.emit(currencies)
	if data.has("economy"):
		economy = data["economy"]
		EventBus.economy_updated.emit(economy)
	if data.has("settings"):
		settings = data["settings"]
		AudioHaptics.apply_settings(settings)
		EventBus.settings_updated.emit(settings)
	if data.has("shop"):
		shop = data["shop"]
		EventBus.shop_updated.emit(shop)
	if data.has("notifications"):
		notifications = data["notifications"]


func _tick_passive_sync() -> void:
	if economy.is_empty():
		return
	var resp := BackendGateway.claim_idle_income()
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
