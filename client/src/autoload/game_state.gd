extends Node
## Реактивный клиентский стейт, гидрируемый ответами BackendGateway (Autoload: GameState).

const SYNC_INTERVAL_SEC := 1.0

var profile: Dictionary = {}
var currencies: Dictionary = {}
var economy: Dictionary = {}
var settings: Dictionary = {}
var shop: Dictionary = {}
var datacenter: Dictionary = {}
var chip_designer: Dictionary = {}
var chip_inventory: Array = []
var laboratory: Dictionary = {}
var market: Dictionary = {}
var pvp: Dictionary = {}
var clan: Dictionary = {}
var pending_afk_report: Dictionary = {}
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
	return _consume(BackendGateway.claim_daily_quest(quest_id))


func claim_afk_income(double_via_ad: bool = false) -> Dictionary:
	return _consume(BackendGateway.claim_afk_income(double_via_ad))


func update_dc_allocation(farm_pct: int, firewall_pct: int, attack_pct: int) -> Dictionary:
	return _consume(BackendGateway.update_dc_allocation(farm_pct, firewall_pct, attack_pct))


func upgrade_dc_infra(upgrade_id: String) -> Dictionary:
	return _consume(BackendGateway.upgrade_dc_infra(upgrade_id))


func mount_dc_chip(chip_id: String, rack_id: String = "", slot_index: int = -1) -> Dictionary:
	return _consume(BackendGateway.mount_dc_chip(chip_id, rack_id, slot_index))


func fabricate_chip(blueprint: Dictionary, target: String) -> Dictionary:
	return _consume(BackendGateway.fabricate_chip(blueprint, target))


func start_lab_research(tech_id: String) -> Dictionary:
	return _consume(BackendGateway.start_lab_research(tech_id))


func speedup_lab_research(slot_index: int, mode: String) -> Dictionary:
	return _consume(BackendGateway.speedup_lab_research(slot_index, mode))


func unlock_lab_slot(slot_index: int) -> Dictionary:
	return _consume(BackendGateway.unlock_lab_slot(slot_index))


func list_market_chip(slot_index: int, chip_id: String) -> Dictionary:
	return _consume(BackendGateway.list_market_chip(slot_index, chip_id))


func unlist_market_slot(slot_index: int) -> Dictionary:
	return _consume(BackendGateway.unlist_market_slot(slot_index))


func reroll_pvp_targets(mode: String) -> Dictionary:
	return _consume(BackendGateway.reroll_pvp_targets(mode))


func execute_pvp_hack(target_id: String, exploit_id: String) -> Dictionary:
	return _consume(BackendGateway.execute_pvp_hack(target_id, exploit_id))


func mutate_clan(action: String, extra: Dictionary = {}) -> Dictionary:
	return _consume(BackendGateway.mutate_clan(action, extra))


func buy_pvp_exploit(exploit_id: String) -> Dictionary:
	return _consume(BackendGateway.buy_pvp_exploit(exploit_id))


func claim_spontaneous_ad_bonus() -> Dictionary:
	return _consume(BackendGateway.claim_spontaneous_ad_bonus())


func _consume(resp: Dictionary) -> Dictionary:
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
	if data.has("datacenter"):
		datacenter = data["datacenter"]
		EventBus.datacenter_updated.emit(datacenter)
	if data.has("chip_inventory"):
		chip_inventory = data["chip_inventory"]
	if data.has("chip_designer"):
		chip_designer = data["chip_designer"]
	if data.has("chip_designer") or data.has("chip_inventory"):
		EventBus.chip_designer_updated.emit(chip_designer, chip_inventory)
	if data.has("laboratory"):
		laboratory = data["laboratory"]
		EventBus.laboratory_updated.emit(laboratory)
	if data.has("market"):
		market = data["market"]
		EventBus.market_updated.emit(market)
	if data.has("pvp"):
		pvp = data["pvp"]
		EventBus.pvp_updated.emit(pvp)
	if data.has("clan"):
		clan = data["clan"]
		EventBus.clan_updated.emit(clan)
	if data.has("pending_afk_report"):
		pending_afk_report = data["pending_afk_report"]
	if data.has("notifications"):
		notifications = data["notifications"]


func _tick_passive_sync() -> void:
	if economy.is_empty():
		return
	var resp := BackendGateway.claim_idle_income()
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
