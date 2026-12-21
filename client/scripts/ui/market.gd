extends Control
## Рынок (M3): слоты продажи, публикация сохранённых чертежей,
## кривая устаревания, глобальный тренд и сбор пассивного дохода.

const MarketListingScript = preload("res://scripts/models/market_listing.gd")
const MarketServiceScript = preload("res://scripts/services/market_service.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")


func _ready() -> void:
	MarketServiceScript.load_config()
	ChipValidatorScript.load_module_db()
	$MarginContainer/VBox/TopBar/BackBtn.pressed.connect(SceneManager.back)
	$MarginContainer/VBox/CollectBtn.pressed.connect(_on_collect)
	$MarginContainer/VBox/PublishBtn.pressed.connect(_on_publish)
	_refresh()


func _refresh() -> void:
	var profile: PlayerProfile = GameState.profile
	var now := Time.get_unix_time_from_system()
	var total_per_min := MarketServiceScript.total_income_per_min(profile)
	var used: int = profile.market_listings.size()
	var total_slots: int = profile.market_slots

	$MarginContainer/VBox/SummaryLabel.text = "💰 Доход: %.1f/мин  |  Слоты: %d/%d" % [
		total_per_min, used, total_slots
	]

	var trend: Dictionary = MarketServiceScript.cfg("global_trend", {})
	$MarginContainer/VBox/TrendLabel.text = "📈 Тренд: %s (×%.2f)" % [
		str(trend.get("name", "—")), float(trend.get("power_multiplier", 1.0))
	]

	var accumulated := MarketServiceScript.accumulated_income(profile, now)
	$MarginContainer/VBox/CollectBtn.text = "💵 Собрать доход: %d" % int(accumulated)
	$MarginContainer/VBox/CollectBtn.disabled = accumulated <= 0.0

	_build_slot_panels(profile, now)
	_refresh_publish_option(profile)


func _build_slot_panels(profile: PlayerProfile, now: float) -> void:
	var vbox: VBoxContainer = $MarginContainer/VBox/SlotsScroll/SlotsVBox
	for child in vbox.get_children():
		vbox.remove_child(child)
		child.queue_free()
	for slot in profile.market_slots:
		vbox.add_child(_make_slot_panel(slot, profile, now))


func _make_slot_panel(slot: int, profile: PlayerProfile, now: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var listing = profile.market_listings.get(slot, null)
	if listing == null:
		var free_label := Label.new()
		free_label.text = "Слот %d: свободен" % (slot + 1)
		free_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(free_label)
		return panel

	var bp = profile.saved_blueprints.get(listing.blueprint_id, null)
	var power := 0.0
	var modules := 0
	var income := 0.0
	if bp != null:
		var results := ChipValidatorScript.recalculate(bp)
		power = float(results.get("effective_power", 0.0))
		for cell in bp.grid:
			if not cell.is_empty():
				modules += 1
		income = MarketServiceScript.income_per_min(bp, listing.published_at, now)

	var label := Label.new()
	label.text = "Слот %d: %d модулей\nМощность %.1f | %.2f/мин\nВозраст %.1f ч" % [
		slot + 1, modules, power, income, listing.age_hours(now)
	]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(label)

	var remove_btn := Button.new()
	remove_btn.text = "Снять"
	remove_btn.pressed.connect(_on_remove.bind(slot))
	hbox.add_child(remove_btn)

	return panel


func _refresh_publish_option(profile: PlayerProfile) -> void:
	var option: OptionButton = $MarginContainer/VBox/PublishOption
	option.clear()
	var free_slots: int = profile.market_slots - profile.market_listings.size()

	for id in profile.saved_blueprints:
		if _is_published(profile, id):
			continue
		var bp = profile.saved_blueprints[id]
		var results := ChipValidatorScript.recalculate(bp)
		var label := "%s — %.1f" % [_short_id(id), float(results.get("effective_power", 0.0))]
		option.add_item(label)
		option.set_item_metadata(option.item_count - 1, id)

	var has_blueprints := profile.saved_blueprints.size() > 0
	$MarginContainer/VBox/PublishLabel.text = (
		"Опубликовать сохранённый чертёж:" if has_blueprints
		else "Нет сохранённых чертежей — создайте чип в Конструкторе."
	)
	option.disabled = option.item_count == 0 or free_slots <= 0
	$MarginContainer/VBox/PublishBtn.disabled = option.disabled


func _is_published(profile: PlayerProfile, blueprint_id: String) -> bool:
	for slot in profile.market_listings:
		var l = profile.market_listings[slot]
		if l.blueprint_id == blueprint_id:
			return true
	return false


func _short_id(id: String) -> String:
	var parts := id.split("_")
	return parts[parts.size() - 1] if parts.size() > 0 else id


func _find_free_slot(profile: PlayerProfile) -> int:
	for i in profile.market_slots:
		if not profile.market_listings.has(i):
			return i
	return -1


func _on_publish() -> void:
	var profile = GameState.profile
	var option: OptionButton = $MarginContainer/VBox/PublishOption
	var idx := option.selected
	if idx < 0:
		return
	var blueprint_id: String = str(option.get_item_metadata(idx))
	var slot := _find_free_slot(profile)
	if slot < 0:
		_set_status("Нет свободных слотов")
		return

	var listing := MarketListingScript.new()
	listing.slot = slot
	listing.blueprint_id = blueprint_id
	listing.published_at = Time.get_unix_time_from_system()
	profile.market_listings[slot] = listing
	profile.last_income_claim = Time.get_unix_time_from_system()

	var bp = profile.saved_blueprints[blueprint_id]
	Backend.publish_chip(bp.to_dict(), Backend.new_request_id())
	EventBus.chip_published.emit(blueprint_id)
	_set_status("📈 Опубликовано в слот %d" % (slot + 1))
	_refresh()


func _on_remove(slot: int) -> void:
	var profile = GameState.profile
	if profile.market_listings.has(slot):
		profile.market_listings.erase(slot)
	profile.last_income_claim = Time.get_unix_time_from_system()
	_set_status("🗑️ Снято с продажи")
	_refresh()


func _on_collect() -> void:
	var profile = GameState.profile
	var res := Backend.collect_income(Backend.new_request_id())
	if res.get("ok", false):
		var amount := int(res.get("amount", 0))
		profile.money += amount
		profile.last_income_claim = Time.get_unix_time_from_system()
		EventBus.money_changed.emit(profile.money)
		_set_status("💵 Собрано: %d" % amount)
	_refresh()


func _set_status(msg: String) -> void:
	$MarginContainer/VBox/StatusLabel.text = msg
