extends MarginContainer
## Главный экран Вкладки 3 — Дата-центр / ЦОД (US-201, US-601): телеметрия, советник фазы прогрессии, мнемосхема, баланс мощностей и апгрейды.

const ProgressionBalanceScript = preload("res://src/domain/calculators/progression_balance_calc.gd")

var _gross_card: StatMiniCard
var _elec_card: StatMiniCard
var _net_card: StatMiniCard
var _eco_badge: Label
var _advisor_lbl: Label
var _spontaneous_ad_btn: Button
var _mnemonic: DatacenterMnemonicView
var _alloc_card: DatacenterAllocationCard
var _sub_tabs: SegmentedTabs
var _cards_grid: GridContainer
var _active_subtab: String = "rack"


func _ready() -> void:
	add_theme_constant_override("margin_left", 22)
	add_theme_constant_override("margin_right", 22)
	add_theme_constant_override("margin_top", 16)
	add_theme_constant_override("margin_bottom", 16)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _refresh_all())
	EventBus.datacenter_updated.connect(func(_d: Dictionary): _refresh_all())
	EventBus.economy_updated.connect(func(_e: Dictionary): _refresh_top_and_cooldown())
	EventBus.currencies_updated.connect(func(_c: Dictionary): _rebuild_bottom_cards())
	EventBus.chip_designer_updated.connect(func(_cd: Dictionary, _inv: Array): _rebuild_bottom_cards())
	EventBus.shop_updated.connect(func(_sh: Dictionary): _mnemonic.queue_redraw())
	EventBus.spontaneous_bonus_changed.connect(func(_r: bool): _refresh_spontaneous_beacon())
	_refresh_all()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	# 1. Верхняя строка телеметрии зала + индикатор энергосбережения
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 12)
	root.add_child(head_row)

	var title := Label.new()
	title.text = "ДАТА-ЦЕНТР · МАШИННЫЙ ЗАЛ"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", FontRegistry.get_bold())
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	head_row.add_child(title)

	_eco_badge = Label.new()
	_eco_badge.add_theme_font_override("font", FontRegistry.get_bold())
	_eco_badge.add_theme_font_size_override("font_size", 18)
	head_row.add_child(_eco_badge)

	_spontaneous_ad_btn = Button.new()
	_spontaneous_ad_btn.custom_minimum_size = Vector2(280, 48)
	_spontaneous_ad_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_spontaneous_ad_btn.add_theme_font_size_override("font_size", 17)
	ThemeApplier.apply_button_styles(_spontaneous_ad_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 22, 2, 14, 6)
	_spontaneous_ad_btn.pressed.connect(func():
		RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.DC_SPONTANEOUS_BONUS)
		_refresh_spontaneous_beacon()
	)
	head_row.add_child(_spontaneous_ad_btn)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 12)
	root.add_child(stats_row)

	_gross_card = StatMiniCard.new("ВАЛОВЫЙ ДОХОД", "$0/м", UiPalette.ACCENT_EMERALD)
	_elec_card = StatMiniCard.new("ОПЛАТА СВЕТА", "-$0/м", UiPalette.ACCENT_AMBER)
	_net_card = StatMiniCard.new("ЧИСТАЯ ПРИБЫЛЬ", "$0/м", UiPalette.ACCENT_CYAN)
	stats_row.add_child(_gross_card)
	stats_row.add_child(_elec_card)
	stats_row.add_child(_net_card)

	_advisor_lbl = Label.new()
	_advisor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advisor_lbl.add_theme_font_size_override("font_size", 17)
	_advisor_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	root.add_child(_advisor_lbl)

	# 2. Центральная интерактивная трёхколоночная мнемосхема
	_mnemonic = DatacenterMnemonicView.new()
	_mnemonic.rack_selected.connect(func(_rack_id: String): _rebuild_bottom_cards())
	root.add_child(_mnemonic)

	# 3. Нижние подвкладки управления (СТОЙКИ | ПИТАНИЕ | ОХЛАЖДЕНИЕ | БАЛАНС | СКЛАД)
	_sub_tabs = SegmentedTabs.new([
		{"id": "rack", "label": "СТОЙКИ", "dot": "cyan"},
		{"id": "psu", "label": "ПИТАНИЕ"},
		{"id": "cooling", "label": "ОХЛАЖДЕНИЕ", "dot": "emerald"},
		{"id": "balance", "label": "БАЛАНС %"},
		{"id": "inventory", "label": "СКЛАД ЧИПОВ"},
	], 0)
	_sub_tabs.tab_selected.connect(_on_subtab_selected)
	root.add_child(_sub_tabs)

	_alloc_card = DatacenterAllocationCard.new()
	_alloc_card.visible = false
	root.add_child(_alloc_card)

	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.add_theme_constant_override("h_separation", 14)
	_cards_grid.add_theme_constant_override("v_separation", 14)
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_cards_grid)


func _on_subtab_selected(tab_id: String, _idx: int) -> void:
	_active_subtab = tab_id
	_alloc_card.visible = (_active_subtab == "balance")
	_cards_grid.visible = (_active_subtab != "balance")
	_rebuild_bottom_cards()


func _refresh_all() -> void:
	_refresh_top_and_cooldown()
	_mnemonic.set_telemetry(GameState.datacenter, GameState.economy)
	_alloc_card.sync_from_state(
		GameState.economy.get("allocation", {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15}),
		int(GameState.datacenter.get("allocation_cooldown_until_utc", 0))
	)
	_rebuild_bottom_cards()


func _refresh_top_and_cooldown() -> void:
	var eco := GameState.economy
	var gross := float(eco.get("gross_income_per_min", 0.0))
	var elec := float(eco.get("electricity_cost_per_min", 0.0))
	var net := float(eco.get("net_income_per_min", 0.0))
	_gross_card.set_stat("ВАЛОВЫЙ ДОХОД", "%s/м" % NumberFormatter.format_money(gross), UiPalette.ACCENT_EMERALD)
	_elec_card.set_stat("ОПЛАТА СВЕТА", "-%s/м" % NumberFormatter.format_money(elec), UiPalette.ACCENT_AMBER)
	_net_card.set_stat("ЧИСТАЯ ПРИБЫЛЬ", "%s/м" % NumberFormatter.format_money(net, true), UiPalette.ACCENT_CYAN)

	var saving := bool(eco.get("power_saving_active", false))
	_eco_badge.text = "⚠ ЗАЩИТА ОТ БАНКРОТСТВА (ЭКО)" if saving else "⚡ ЭНЕРГОСЕТЬ В НОРМЕ"
	_eco_badge.add_theme_color_override("font_color", UiPalette.ACCENT_RED if saving else UiPalette.ACCENT_EMERALD)
	if _advisor_lbl != null:
		var prog := ProgressionBalanceScript.evaluate_progression_stage(
			GameState.chip_designer.get("unlocked_classes", ["CPU", "GPU"]),
			int(GameState.chip_designer.get("max_unlocked_grid", 5)),
			float(GameState.profile.get("datacenter_power", 0.0)),
			float(GameState.datacenter.get("cpu_bottleneck_pct", 0.0)),
			float(GameState.datacenter.get("system_throttling_pct", 0.0)),
			ProgressionBalanceScript.sum_infinite_levels(GameState.laboratory)
		)
		_advisor_lbl.text = "%s  ·  %s" % [str(prog["phase_label"]), str(prog["advisor_hint"])]
		var has_warn := str(prog["advisor_code"]) in ["CPU_BOTTLENECK", "INFRA_THROTTLE"]
		_advisor_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER if has_warn else UiPalette.ACCENT_CYAN)
	_mnemonic.set_telemetry(GameState.datacenter, eco)
	_alloc_card.refresh_cooldown(int(GameState.datacenter.get("allocation_cooldown_until_utc", 0)))
	_sub_tabs.set_tab_dot("inventory", "cyan" if not GameState.chip_inventory.is_empty() else "")
	_refresh_spontaneous_beacon()


func _refresh_spontaneous_beacon() -> void:
	if _spontaneous_ad_btn == null:
		return
	var is_ready := RewardedAdsService.spontaneous_bonus_ready
	_spontaneous_ad_btn.visible = is_ready
	if is_ready:
		var bonus_est := maxf(15000000.0, float(GameState.economy.get("gross_income_per_min", 50000000.0))) * 3.0
		_spontaneous_ad_btn.text = "🎁 ▶ БОНУС +%s" % NumberFormatter.format_money(bonus_est)


func _rebuild_bottom_cards() -> void:
	if _cards_grid == null or _active_subtab == "balance":
		return
	for child in _cards_grid.get_children():
		child.queue_free()

	if _active_subtab == "inventory":
		_populate_inventory_cards()
		return

	var money := float(GameState.currencies.get("money", 0.0))
	for upg in GameState.datacenter.get("upgrades", []):
		if str(upg.get("category", "")) != _active_subtab:
			continue
		var card := UpgradeCard.new(str(upg.get("upgrade_id", "")))
		var lvl := int(upg.get("level", 0))
		var max_l := int(upg.get("max_level", 1))
		var cost := float(upg.get("cost_money", 0.0))
		var st := UpgradeCard.ActionState.MAXED
		var btn_txt := "МАКС"
		if lvl < max_l:
			st = UpgradeCard.ActionState.AVAILABLE if money >= cost else UpgradeCard.ActionState.UNAFFORDABLE
			btn_txt = NumberFormatter.format_money(cost)
		card.configure({
			"id": str(upg.get("upgrade_id", "")),
			"title": str(upg.get("title", "")),
			"level_text": "УР. %d / %d" % [lvl, max_l],
			"current_value": str(upg.get("current_label", "")),
			"next_value": str(upg.get("next_label", "")) if lvl < max_l else "",
			"description": str(upg.get("description", "")),
			"button_text": btn_txt,
			"state": st,
		})
		card.action_pressed.connect(func(id: String):
			var r := GameState.upgrade_dc_infra(id)
			AudioHaptics.play_sfx("upgrade" if r.get("ok", false) else "alert", 16)
		)
		_cards_grid.add_child(card)


func _populate_inventory_cards() -> void:
	if GameState.chip_inventory.is_empty():
		var empty_card := UpgradeCard.new("goto_designer")
		empty_card.configure({
			"title": "СКЛАД ЧИПОВ ПУСТ",
			"level_text": "КОНСТРУКТОР ЧИПОВ",
			"description": "Спроектируйте процессор во вкладке Конструктора и нажмите «Собрать для ЦОД».",
			"button_text": "ОТКРЫТЬ КОНСТРУКТОР",
			"state": UpgradeCard.ActionState.EQUIP_READY,
		})
		empty_card.action_pressed.connect(func(_id: String): EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER))
		_cards_grid.add_child(empty_card)
		return

	var target_rack := _mnemonic.selected_rack_id
	for chip in GameState.chip_inventory:
		var cid := str(chip.get("chip_id", ""))
		var card := UpgradeCard.new(cid)
		card.configure({
			"id": cid,
			"title": "%s · %s" % [str(chip.get("chip_class", "CPU")), str(chip.get("model_name", ""))],
			"level_text": "ТЕХПРОЦЕСС %s" % str(chip.get("tech_node", "7NM")),
			"meta_text": "%d Вт" % int(chip.get("power_watts", 90.0)),
			"current_value": NumberFormatter.format_compact(float(chip.get("compute_score", 0.0))),
			"next_value": target_rack.to_upper().replace("RACK_", "C"),
			"description": "Установить чип в свободный слот выбранной стойки ЦОД",
			"button_text": "МОНТАЖ В СТОЙКУ",
			"state": UpgradeCard.ActionState.EQUIP_READY,
		})
		card.action_pressed.connect(func(id: String):
			var r := GameState.mount_dc_chip(id, target_rack)
			AudioHaptics.play_sfx("upgrade" if r.get("ok", false) else "alert", 16)
		)
		_cards_grid.add_child(card)
