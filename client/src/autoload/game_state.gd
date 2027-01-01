extends Node
## Реактивный клиентский стейт, гидрируемый ответами BackendGateway (Autoload: GameState).

const MOCK_SYNC_INTERVAL_SEC := 1.0
const HTTP_SYNC_INTERVAL_SEC := 10.0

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
var _bg_sync_thread: Thread = null
var _bg_sync_busy: bool = false


func _ready() -> void:
	bootstrap()


func _exit_tree() -> void:
	if _bg_sync_thread != null and _bg_sync_thread.is_started():
		_bg_sync_thread.wait_to_finish()


func _process(delta: float) -> void:
	_sync_accum += delta
	var interval := HTTP_SYNC_INTERVAL_SEC if BackendGateway.is_online_mode() else MOCK_SYNC_INTERVAL_SEC
	if _sync_accum >= interval:
		_sync_accum = 0.0
		_tick_passive_sync()


func bootstrap() -> Dictionary:
	var resp := BackendGateway.fetch_bootstrap_state()
	if not resp.get("ok", false):
		push_warning("GameState: bootstrap failed: %s" % str(resp.get("error")))
		return resp
	var data: Dictionary = resp.get("data", {})
	_apply_state_patch(data)
	EventBus.state_bootstrapped.emit(data)
	return resp


func switch_gateway_mode(use_online: bool, url: String = "http://127.0.0.1:8000/api/v1") -> Dictionary:
	if _bg_sync_thread != null and _bg_sync_thread.is_started():
		_bg_sync_thread.wait_to_finish()
		_bg_sync_thread = null
		_bg_sync_busy = false
	if use_online:
		BackendGateway.use_http_api(url)
		var boot := bootstrap()
		if not boot.get("ok", false):
			BackendGateway.use_local_mock()
			bootstrap()
			return boot
		return boot
	BackendGateway.use_local_mock()
	return bootstrap()


func bind_cloud_account(provider: String = "google", platform_token: String = "gp_verified_dev_token") -> Dictionary:
	return _consume(BackendGateway.bind_platform_account(provider, platform_token))


func update_settings(patch: Dictionary) -> Dictionary:
	return _consume(BackendGateway.update_settings(patch))


func set_battery_saver(enabled: bool) -> void:
	update_settings({"battery_saver": enabled})


func rename_player(new_nickname: String) -> Dictionary:
	return _consume(BackendGateway.rename_player(new_nickname))


func fetch_leaderboard(board_type: String) -> Dictionary:
	return _consume(BackendGateway.fetch_leaderboard(board_type))


func claim_community_reward() -> Dictionary:
	return _consume(BackendGateway.claim_community_reward())


func purchase_shop_offer(offer_id: String) -> Dictionary:
	return _consume(BackendGateway.purchase_shop_offer(offer_id))


func equip_cosmetic(cosmetic_id: String) -> Dictionary:
	return _consume(BackendGateway.equip_cosmetic(cosmetic_id))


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


func verify_iap_receipt(store: String, product_id: String, purchase_token: String, receipt_signature: String) -> Dictionary:
	return _consume(BackendGateway.verify_iap_receipt(store, product_id, purchase_token, receipt_signature))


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
	if typeof(data.get("profile")) == TYPE_DICTIONARY:
		profile = data["profile"]
		EventBus.profile_updated.emit(profile)
	if typeof(data.get("currencies")) == TYPE_DICTIONARY:
		currencies = data["currencies"]
		EventBus.currencies_updated.emit(currencies)
	if typeof(data.get("economy")) == TYPE_DICTIONARY:
		economy = data["economy"]
		EventBus.economy_updated.emit(economy)
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		settings = data["settings"]
		AudioHaptics.apply_settings(settings)
		EventBus.settings_updated.emit(settings)
	if typeof(data.get("shop")) == TYPE_DICTIONARY:
		shop = data["shop"]
		EventBus.shop_updated.emit(shop)
	if typeof(data.get("datacenter")) == TYPE_DICTIONARY:
		datacenter = data["datacenter"]
		EventBus.datacenter_updated.emit(datacenter)
	if typeof(data.get("chip_inventory")) == TYPE_ARRAY:
		chip_inventory = data["chip_inventory"]
	if typeof(data.get("chip_designer")) == TYPE_DICTIONARY:
		chip_designer = data["chip_designer"]
	if typeof(data.get("chip_designer")) == TYPE_DICTIONARY or typeof(data.get("chip_inventory")) == TYPE_ARRAY:
		EventBus.chip_designer_updated.emit(chip_designer, chip_inventory)
	if typeof(data.get("laboratory")) == TYPE_DICTIONARY:
		laboratory = data["laboratory"]
		EventBus.laboratory_updated.emit(laboratory)
	if typeof(data.get("market")) == TYPE_DICTIONARY:
		market = data["market"]
		EventBus.market_updated.emit(market)
	if typeof(data.get("pvp")) == TYPE_DICTIONARY:
		pvp = data["pvp"]
		EventBus.pvp_updated.emit(pvp)
	if typeof(data.get("clan")) == TYPE_DICTIONARY:
		clan = data["clan"]
		EventBus.clan_updated.emit(clan)
	if typeof(data.get("pending_afk_report")) == TYPE_DICTIONARY:
		pending_afk_report = data["pending_afk_report"]
	if typeof(data.get("notifications")) == TYPE_DICTIONARY:
		notifications = data["notifications"]


func _tick_passive_sync() -> void:
	if economy.is_empty():
		return
	if BackendGateway.is_online_mode():
		if _bg_sync_busy:
			return
		if _bg_sync_thread != null and _bg_sync_thread.is_started():
			_bg_sync_thread.wait_to_finish()
		_bg_sync_busy = true
		_bg_sync_thread = Thread.new()
		_bg_sync_thread.start(_run_bg_http_idle_claim)
		return
	var resp := BackendGateway.claim_idle_income()
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))


func _run_bg_http_idle_claim() -> void:
	var resp := BackendGateway.claim_idle_income()
	call_deferred("_on_bg_http_idle_finished", resp)


func _on_bg_http_idle_finished(resp: Dictionary) -> void:
	if _bg_sync_thread != null and _bg_sync_thread.is_started():
		_bg_sync_thread.wait_to_finish()
	_bg_sync_thread = null
	_bg_sync_busy = false
	if resp.get("ok", false):
		_apply_state_patch(resp.get("data", {}))
