class_name LabSlotCard
extends PanelContainer
## Карточка потока изучения Лаборатории: пустой слот, активное исследование с UTC прогресс-баром и ускорением, либо закрытый слот за 💎.

signal speedup_requested(slot_index: int, mode: String)
signal unlock_requested(slot_index: int)

var slot_index: int = 1
var _slot_data: Dictionary = {}
var _progress_bar: ProgressBar
var _timer_label: Label


func configure(slot_data: Dictionary) -> void:
	_slot_data = slot_data.duplicate(true)
	slot_index = int(_slot_data.get("slot_index", 1))
	for child in get_children():
		child.queue_free()
	_progress_bar = null
	_timer_label = null

	var unlocked := bool(_slot_data.get("unlocked", false))
	var active_id := str(_slot_data.get("active_tech_id", ""))

	if not unlocked:
		_build_locked_view()
	elif active_id.is_empty():
		_build_empty_view()
	else:
		_build_active_view()


func refresh_timer(now_utc: int) -> void:
	if _progress_bar == null or _timer_label == null:
		return
	var start_ts := int(_slot_data.get("started_utc", now_utc))
	var end_ts := int(_slot_data.get("ends_utc", now_utc))
	var total := maxi(1, end_ts - start_ts)
	var rem := maxi(0, end_ts - now_utc)
	var pct := clampf(float(total - rem) * 100.0 / float(total), 0.0, 100.0)
	_progress_bar.value = pct
	_timer_label.text = "⏱ ОСТАЛОСЬ: %s (%.0f%%)" % [NumberFormatter.format_duration(rem), pct]


func _build_empty_view() -> void:
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM, UiPalette.BORDER_ACTIVE_TEAL, 18, 2, 22, 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)

	var idx_lbl := Label.new()
	idx_lbl.text = "СЛОТ %d" % slot_index
	idx_lbl.add_theme_font_size_override("font_size", 21)
	idx_lbl.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	row.add_child(idx_lbl)

	var msg := Label.new()
	msg.text = "ПУСТО  ·  ВЫБЕРИ ИССЛЕДОВАНИЕ НИЖЕ"
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg.add_theme_font_override("font", FontRegistry.get_bold())
	msg.add_theme_font_size_override("font_size", 21)
	msg.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	row.add_child(msg)

	var arrow := Label.new()
	arrow.text = "↓"
	arrow.add_theme_font_override("font", FontRegistry.get_bold())
	arrow.add_theme_font_size_override("font_size", 26)
	arrow.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	row.add_child(arrow)


func _build_locked_view() -> void:
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 18, 2, 22, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)

	var lbl := Label.new()
	lbl.text = "СЛОТ %d   🔒 ОТКРЫТЬ +1 ПОТОК ЛАБОРАТОРИИ" % slot_index
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_override("font", FontRegistry.get_bold())
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	row.add_child(lbl)

	var cost := int(_slot_data.get("unlock_cost_crystals", 120))
	var btn := Button.new()
	btn.text = "💎 %d" % cost
	btn.custom_minimum_size = Vector2(160, 62)
	btn.add_theme_font_override("font", FontRegistry.get_bold())
	btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_ELEVATED, UiPalette.ACCENT_CRYSTAL, UiPalette.ACCENT_AMBER, 14, 2)
	btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		unlock_requested.emit(slot_index)
	)
	row.add_child(btn)


func _build_active_view() -> void:
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD_ALT, UiPalette.ACCENT_CYAN, 18, 2, 22, 18))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)

	var title := Label.new()
	title.text = "СЛОТ %d · %s" % [slot_index, str(_slot_data.get("active_title", ""))]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", FontRegistry.get_bold())
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	top.add_child(title)

	_timer_label = Label.new()
	_timer_label.add_theme_font_override("font", FontRegistry.get_bold())
	_timer_label.add_theme_font_size_override("font_size", 20)
	_timer_label.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	top.add_child(_timer_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 20)
	_progress_bar.add_theme_stylebox_override("background", ThemeApplier.make_panel(UiPalette.SURFACE_SLOT, UiPalette.BORDER_STANDARD, 10, 1, 0, 0))
	_progress_bar.add_theme_stylebox_override("fill", ThemeApplier.make_panel(UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 10, 0, 0, 0))
	col.add_child(_progress_bar)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	col.add_child(btns)

	var ad_btn := Button.new()
	ad_btn.text = "▶ -15 МИН (РЕКЛАМА)"
	ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_btn.custom_minimum_size = Vector2(0, 58)
	ad_btn.add_theme_font_override("font", FontRegistry.get_bold())
	ad_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(ad_btn, UiPalette.SURFACE_CARD, UiPalette.ACCENT_EMERALD, UiPalette.ACCENT_EMERALD, 14, 2)
	ad_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		speedup_requested.emit(slot_index, "rewarded_ad")
	)
	btns.add_child(ad_btn)

	var gem_cost := int(_slot_data.get("instant_finish_crystals", 15))
	var gem_btn := Button.new()
	gem_btn.text = "⚡ ЗАВЕРШИТЬ (💎 %d)" % gem_cost
	gem_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gem_btn.custom_minimum_size = Vector2(0, 58)
	gem_btn.add_theme_font_override("font", FontRegistry.get_bold())
	gem_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(gem_btn, UiPalette.ACCENT_CYAN_PILL, UiPalette.ACCENT_CYAN, UiPalette.TEXT_ON_CYAN, 14, 2)
	gem_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		speedup_requested.emit(slot_index, "crystals")
	)
	btns.add_child(gem_btn)

	refresh_timer(TimeService.now_utc())
