class_name MarketSlotCard
extends PanelContainer
## Карточка торгового слота Рынка с векторным мини-графиком 24-часовой кривой устаревания чипа.

signal list_requested(slot_index: int)
signal unlist_requested(slot_index: int)
signal open_lab_requested()


class DecayCurvePreview extends Control:
	var age_hours: float = 6.0
	var retention_pct: int = 100

	func _init(p_age: float, p_ret: int) -> void:
		age_hours = p_age
		retention_pct = p_ret
		custom_minimum_size = Vector2(0, 78)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var r := Rect2(0, 0, size.x, size.y)
		draw_rect(r, UiPalette.SURFACE_SLOT, true)
		draw_rect(r, UiPalette.BORDER_SUBTLE, false, 1.5)

		var pad := 14.0
		var w := maxf(40.0, size.x - pad * 2.0)
		var h := maxf(24.0, size.y - 24.0)
		var x24 := pad + w * (24.0 / 72.0)
		var top_y := 12.0
		var base_y := 12.0 + h * 0.72

		# Вертикальная отметка 24ч пика и точная кривая MarketCurve.retention_ratio(0..72ч)
		draw_line(Vector2(x24, 6), Vector2(x24, size.y - 6), UiPalette.BORDER_HOVER, 1.5)
		var pts := PackedVector2Array()
		for step_i in range(19):
			var h_val := float(step_i) * 4.0
			var ret_val := MarketCurve.retention_ratio(h_val)
			var px := pad + (h_val / 72.0) * w
			var py := lerpf(base_y, top_y, (ret_val - MarketCurve.BASELINE_RETENTION) / (1.0 - MarketCurve.BASELINE_RETENTION))
			pts.append(Vector2(px, py))
		draw_polyline(pts, UiPalette.ACCENT_CYAN, 3.0, true)

		# Точка текущего возраста модели на кривой 0..72ч
		var clamped_h := clampf(age_hours, 0.0, 72.0)
		var cur_ret := MarketCurve.retention_ratio(clamped_h)
		var dot_x := pad + (clamped_h / 72.0) * w
		var dot_y := lerpf(base_y, top_y, (cur_ret - MarketCurve.BASELINE_RETENTION) / (1.0 - MarketCurve.BASELINE_RETENTION))
		var dot_col := UiPalette.ACCENT_EMERALD if retention_pct >= 80 else UiPalette.ACCENT_AMBER
		draw_circle(Vector2(dot_x, dot_y), 6.5, dot_col)

		var font_r := FontRegistry.get_regular()
		draw_string(font_r, Vector2(pad + 4, size.y - 6), "ПИК 0–24Ч (100%)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiPalette.TEXT_MUTED)
		draw_string(font_r, Vector2(size.x - 190, size.y - 6), "КПД СПРОСА: %d%%" % retention_pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, dot_col)


func configure(slot_data: Dictionary, has_inventory_chip: bool) -> void:
	for child in get_children():
		child.queue_free()

	var idx := int(slot_data.get("slot_index", 1))
	var unlocked := bool(slot_data.get("unlocked", false))
	var chip_id := str(slot_data.get("chip_id", ""))

	if not unlocked:
		_build_locked(idx, str(slot_data.get("required_tech_label", "ЛАБОРАТОРИЯ")))
	elif chip_id.is_empty():
		_build_empty(idx, has_inventory_chip)
	else:
		_build_occupied(idx, slot_data)


func _build_locked(idx: int, req_label: String) -> void:
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 20, 2, 22, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	var lbl := Label.new()
	lbl.text = "ТОРГОВЫЙ СЛОТ #%d  ·  🔒 %s" % [idx, req_label]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_override("font", FontRegistry.get_bold())
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "В ЛАБОРАТОРИЮ ›"
	btn.custom_minimum_size = Vector2(240, 62)
	btn.add_theme_font_override("font", FontRegistry.get_bold())
	btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_CARD_ALT, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 14, 2)
	btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		open_lab_requested.emit()
	)
	row.add_child(btn)


func _build_empty(idx: int, has_inventory_chip: bool) -> void:
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_ACTIVE_TEAL, 20, 2, 22, 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	var lbl := Label.new()
	lbl.text = "ТОРГОВЫЙ СЛОТ #%d  ·  СВОБОДЕН ДЛЯ ПРОДАЖИ" % idx
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_override("font", FontRegistry.get_bold())
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "ВЫСТАВИТЬ ЧИП" if has_inventory_chip else "СОЗДАТЬ ЧИП ›"
	btn.custom_minimum_size = Vector2(240, 66)
	btn.add_theme_font_override("font", FontRegistry.get_bold())
	btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		list_requested.emit(idx)
	)
	row.add_child(btn)


func _build_occupied(idx: int, d: Dictionary) -> void:
	var matched := bool(d.get("trend_matched", false))
	var border := UiPalette.ACCENT_EMERALD if matched else UiPalette.BORDER_STANDARD
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, border, 20, 2, 22, 18))

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)

	var title := Label.new()
	title.text = "СЛОТ #%d · [%s] %s" % [idx, str(d.get("chip_class", "CPU")), str(d.get("model_name", ""))]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", FontRegistry.get_bold())
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	top.add_child(title)

	var inc := Label.new()
	inc.text = "+%s/мин" % NumberFormatter.format_money(float(d.get("income_per_min", 0.0)))
	inc.add_theme_font_override("font", FontRegistry.get_bold())
	inc.add_theme_font_size_override("font_size", 25)
	inc.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	top.add_child(inc)

	var meta := Label.new()
	var trend_txt := "🔥 БОНУС ТРЕНДА АКТИВЕН" if matched else "БАЗОВЫЙ СПРОС"
	meta.text = "МОЩЬ: %s  ·  %d Вт  ·  ВОЗРАСТ: %.1fЧ  ·  %s" % [
		NumberFormatter.format_compact(float(d.get("compute_score", 0.0))),
		int(d.get("power_watts", 90.0)),
		float(d.get("age_hours", 1.0)),
		trend_txt,
	]
	meta.add_theme_font_size_override("font_size", 18)
	meta.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN if matched else UiPalette.TEXT_SECONDARY)
	col.add_child(meta)

	col.add_child(DecayCurvePreview.new(float(d.get("age_hours", 6.0)), int(d.get("retention_pct", 100))))

	var un_btn := Button.new()
	un_btn.text = "СНЯТЬ С ПРОДАЖИ (ОСВОБОДИТЬ СЛОТ)"
	un_btn.custom_minimum_size = Vector2(0, 58)
	un_btn.add_theme_font_override("font", FontRegistry.get_bold())
	un_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(un_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_HOVER, UiPalette.TEXT_SECONDARY, 14, 2)
	un_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		unlist_requested.emit(idx)
	)
	col.add_child(un_btn)
