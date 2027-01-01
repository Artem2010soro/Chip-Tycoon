extends MarginContainer
## Экран Вкладки 1 — Рынок чипов (US-203): 2-недельный глобальный тренд, кривая устаревания 24ч и торговые слоты.

var _trend_panel: TechPanel
var _trend_title_lbl: Label
var _trend_focus_lbl: Label
var _market_rev_card: StatMiniCard
var _active_slots_card: StatMiniCard
var _picker_panel: TechPanel
var _slots_vbox: VBoxContainer
var _selected_chip_id: String = ""


func _ready() -> void:
	add_theme_constant_override("margin_left", 24)
	add_theme_constant_override("margin_right", 24)
	add_theme_constant_override("margin_top", 18)
	add_theme_constant_override("margin_bottom", 18)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _refresh_all())
	EventBus.market_updated.connect(func(_m: Dictionary): _refresh_all())
	EventBus.chip_designer_updated.connect(func(_cd: Dictionary, _inv: Array): _refresh_all())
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

	# 1. Баннер глобального 2-недельного тренда рынка
	_trend_panel = TechPanel.new(TechPanel.Tier.CARD_ALT, "ГЛОБАЛЬНЫЙ ТРЕНД РЫНКА (14 ДНЕЙ)", "СМЕНА: --", UiPalette.ACCENT_EMERALD, 24, 20)
	root.add_child(_trend_panel)

	_trend_title_lbl = Label.new()
	_trend_title_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_trend_title_lbl.add_theme_font_size_override("font_size", 28)
	_trend_title_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	_trend_panel.body_vbox.add_child(_trend_title_lbl)

	_trend_focus_lbl = Label.new()
	_trend_focus_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_trend_focus_lbl.add_theme_font_size_override("font_size", 20)
	_trend_focus_lbl.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	_trend_panel.body_vbox.add_child(_trend_focus_lbl)

	var summary_row := HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 12)
	root.add_child(summary_row)

	_market_rev_card = StatMiniCard.new("ВЫРУЧКА С РЫНКА", "$0/м", UiPalette.ACCENT_EMERALD)
	_active_slots_card = StatMiniCard.new("ЗАНЯТО СЛОТОВ", "0 / 0", UiPalette.ACCENT_CYAN)
	summary_row.add_child(_market_rev_card)
	summary_row.add_child(_active_slots_card)

	# 2. Выбор готового чипа со склада для выставления в пустой слот
	_picker_panel = TechPanel.new(TechPanel.Tier.CARD, "ГОТОВЫЕ ПАРТИИ НА СКЛАДЕ", "ДЛЯ ПРОДАЖИ", UiPalette.BORDER_STANDARD, 20, 16)
	root.add_child(_picker_panel)

	# 3. Список торговых слотов
	_slots_vbox = VBoxContainer.new()
	_slots_vbox.add_theme_constant_override("separation", 14)
	root.add_child(_slots_vbox)


func _refresh_all() -> void:
	var m := GameState.market
	var trend: Dictionary = m.get("trend", {})
	var rem_sec := TimeService.remaining_seconds(int(trend.get("rotates_at_utc", 0)))
	_trend_panel.set_header("ГЛОБАЛЬНЫЙ ТРЕНД РЫНКА (14 ДНЕЙ)", "СМЕНА ЧЕРЕЗ %s" % NumberFormatter.format_duration(rem_sec))
	_trend_title_lbl.text = "🔥 %s (+%d%%)" % [str(trend.get("title", "БАЗОВЫЙ СПРОС")), int(trend.get("bonus_pct", 35))]
	_trend_focus_lbl.text = str(trend.get("focus_label", "Доходность новых моделей максимальна в первые 24 часа после выпуска."))

	_rebuild_inventory_picker()
	_rebuild_slots(m.get("slots", []))


func _rebuild_inventory_picker() -> void:
	for child in _picker_panel.body_vbox.get_children():
		child.queue_free()

	var inv := GameState.chip_inventory
	if inv.is_empty():
		_selected_chip_id = ""
		var btn := Button.new()
		btn.text = "СКЛАД ПУСТ — СПРОЕКТИРОВАТЬ НОВЫЙ ЧИП ›"
		btn.custom_minimum_size = Vector2(0, 62)
		btn.add_theme_font_override("font", FontRegistry.get_bold())
		btn.add_theme_font_size_override("font_size", 20)
		ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_CARD_ALT, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 14, 2)
		btn.pressed.connect(func(): EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER))
		_picker_panel.body_vbox.add_child(btn)
		return

	var valid_sel := false
	for c in inv:
		if str(c.get("chip_id", "")) == _selected_chip_id:
			valid_sel = true
			break
	if not valid_sel:
		_selected_chip_id = str(inv[0].get("chip_id", ""))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_picker_panel.body_vbox.add_child(row)

	for c in inv:
		var cid := str(c.get("chip_id", ""))
		var b := Button.new()
		b.text = "[%s] %s (%s)" % [str(c.get("chip_class", "CPU")), str(c.get("model_name", "")), NumberFormatter.format_compact(float(c.get("compute_score", 0.0)))]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 60)
		b.add_theme_font_override("font", FontRegistry.get_bold())
		b.add_theme_font_size_override("font_size", 18)
		if cid == _selected_chip_id:
			ThemeApplier.apply_button_styles(b, UiPalette.ACCENT_CYAN_PILL, UiPalette.ACCENT_CYAN, UiPalette.TEXT_ON_CYAN, 14, 2)
		else:
			ThemeApplier.apply_button_styles(b, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 14, 2)
		b.pressed.connect(func():
			AudioHaptics.tap_feedback()
			_selected_chip_id = cid
			_rebuild_inventory_picker()
		)
		row.add_child(b)


func _rebuild_slots(slots: Array) -> void:
	for child in _slots_vbox.get_children():
		child.queue_free()

	var total_rev := 0.0
	var used_slots := 0
	var open_slots := 0
	var has_inv := not _selected_chip_id.is_empty()

	for s in slots:
		if bool(s.get("unlocked", false)):
			open_slots += 1
			if not str(s.get("chip_id", "")).is_empty():
				used_slots += 1
				total_rev += float(s.get("income_per_min", 0.0))
		var card := MarketSlotCard.new()
		card.configure(s, has_inv)
		card.list_requested.connect(_on_list_slot_pressed)
		card.unlist_requested.connect(func(idx: int): GameState.unlist_market_slot(idx))
		card.open_lab_requested.connect(func(): EventBus.tab_requested.emit(EventBus.TabId.LABORATORY))
		_slots_vbox.add_child(card)

	_market_rev_card.set_stat("ВЫРУЧКА С РЫНКА", "+%s/м" % NumberFormatter.format_money(total_rev), UiPalette.ACCENT_EMERALD)
	_active_slots_card.set_stat("ЗАНЯТО СЛОТОВ", "%d / %d" % [used_slots, open_slots], UiPalette.ACCENT_CYAN)


func _on_list_slot_pressed(slot_idx: int) -> void:
	if _selected_chip_id.is_empty():
		EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER)
		return
	GameState.list_market_chip(slot_idx, _selected_chip_id)
