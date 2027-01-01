extends MarginContainer
## Экран Вкладки 2 — Конструктор чипов (US-202, US-601): выбор CPU/GPU/TPU, сетка 4x4..7x7, GPU-тепловизор, прогноз ROI и выпуск.

const ProgressionBalanceScript = preload("res://src/domain/calculators/progression_balance_calc.gd")

const BRUSH_ITEMS := [
	{"id": "core", "label": "ЯДРО"},
	{"id": "cache_l1", "label": "КЭШ L1"},
	{"id": "cache_l2", "label": "КЭШ L2"},
	{"id": "mem_ctrl", "label": "ПАМЯТЬ"},
	{"id": "bus", "label": "ШИНА"},
	{"id": "heatsink", "label": "ОТВОД"},
	{"id": "erase", "label": "ЛАСТИК"},
]

var _class_tabs: SegmentedTabs
var _name_edit: LineEdit
var _grid_btn: Button
var _thermal_btn: Button
var _canvas: ChipGridCanvas
var _stat_compute: StatMiniCard
var _stat_mem: StatMiniCard
var _stat_watts: StatMiniCard
var _stat_tdp: StatMiniCard
var _stat_throttle: StatMiniCard
var _hint_label: Label
var _brush_buttons: Dictionary = {}
var _market_btn: Button
var _dc_btn: Button

var _chip_class: String = "CPU"
var _grid_size: int = 4
var _last_eval: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("margin_left", 22)
	add_theme_constant_override("margin_right", 22)
	add_theme_constant_override("margin_top", 16)
	add_theme_constant_override("margin_bottom", 16)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _load_from_state())
	EventBus.chip_designer_updated.connect(func(_cd: Dictionary, _inv: Array): _refresh_unlocks_and_costs())
	EventBus.laboratory_updated.connect(func(_lab: Dictionary): _refresh_unlocks_and_costs())
	_load_from_state()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	# 1. Выбор архитектуры CPU / GPU / TPU
	_class_tabs = SegmentedTabs.new([
		{"id": "CPU", "label": "CPU · БАЗА"},
		{"id": "GPU", "label": "GPU · ИИ"},
		{"id": "TPU", "label": "TPU · ЭНДГЕЙМ"},
	], 0)
	_class_tabs.tab_selected.connect(_on_class_selected)
	root.add_child(_class_tabs)

	# 2. Строка имени модели, масштаба сетки и переключателя «Схема ↔ Тепловизор»
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "МОДЕЛЬ ЧИПА"
	_name_edit.text = "TITAN-X4"
	_name_edit.max_length = 18
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size = Vector2(220, 68)
	_name_edit.add_theme_font_override("font", FontRegistry.get_bold())
	_name_edit.add_theme_font_size_override("font_size", 22)
	ThemeApplier.style_line_edit(_name_edit)
	top_bar.add_child(_name_edit)

	_grid_btn = Button.new()
	_grid_btn.text = "СЕТКА 4×4"
	_grid_btn.custom_minimum_size = Vector2(180, 68)
	_grid_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_grid_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(_grid_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_PRIMARY, 16, 2)
	_grid_btn.pressed.connect(_on_cycle_grid_size)
	top_bar.add_child(_grid_btn)

	_thermal_btn = Button.new()
	_thermal_btn.text = "🌡 ТЕПЛОВИЗОР"
	_thermal_btn.custom_minimum_size = Vector2(240, 68)
	_thermal_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_thermal_btn.add_theme_font_size_override("font_size", 20)
	_thermal_btn.pressed.connect(_on_toggle_thermal)
	top_bar.add_child(_thermal_btn)
	_update_thermal_btn_style()

	# 3. Центральное поле подложки кристалла
	_canvas = ChipGridCanvas.new()
	_canvas.cells_changed.connect(func(_cells: Array): _recalculate_preview())
	root.add_child(_canvas)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 19)
	_hint_label.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	root.add_child(_hint_label)

	# 4. Инженерная сводка характеристик в реальном времени (5 карточек)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	root.add_child(row1)
	_stat_compute = StatMiniCard.new("ВЫЧИСЛ. МОЩЬ", "0", UiPalette.ACCENT_EMERALD)
	_stat_mem = StatMiniCard.new("ПАМЯТЬ GB/S", "0", UiPalette.ACCENT_PURPLE_LIGHT)
	_stat_watts = StatMiniCard.new("ПИТАНИЕ (ВТ)", "0 W", UiPalette.ACCENT_AMBER)
	row1.add_child(_stat_compute)
	row1.add_child(_stat_mem)
	row1.add_child(_stat_watts)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	root.add_child(row2)
	_stat_tdp = StatMiniCard.new("ТЕПЛО / ЛИМИТ TDP", "0 / 95 W", UiPalette.ACCENT_CYAN)
	_stat_throttle = StatMiniCard.new("ЛОК. ТРОТТЛИНГ", "0%", UiPalette.ACCENT_EMERALD)
	row2.add_child(_stat_tdp)
	row2.add_child(_stat_throttle)

	# 5. Палитра модулей (выбор кисти + очистка)
	var palette_panel := TechPanel.new(TechPanel.Tier.CARD, "ПАЛИТРА МОДУЛЕЙ КРИСТАЛЛА", "ТАП / ПРОВЕДИ ПО СЕТКЕ", UiPalette.BORDER_STANDARD, 18, 16)
	root.add_child(palette_panel)

	var palette_grid := GridContainer.new()
	palette_grid.columns = 4
	palette_grid.add_theme_constant_override("h_separation", 10)
	palette_grid.add_theme_constant_override("v_separation", 10)
	palette_panel.body_vbox.add_child(palette_grid)

	for item in BRUSH_ITEMS:
		var bid := str(item["id"])
		var b := Button.new()
		b.text = str(item["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 62)
		b.add_theme_font_override("font", FontRegistry.get_bold())
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(func():
			AudioHaptics.tap_feedback()
			_canvas.active_brush = bid
			_refresh_brush_styles()
		)
		palette_grid.add_child(b)
		_brush_buttons[bid] = b

	var clear_btn := Button.new()
	clear_btn.text = "ОЧИСТИТЬ"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.custom_minimum_size = Vector2(0, 62)
	clear_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(clear_btn, UiPalette.ACCENT_RED_DIM, UiPalette.ACCENT_RED, UiPalette.ACCENT_RED, 14, 2)
	clear_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		_canvas.clear_grid()
	)
	palette_grid.add_child(clear_btn)
	_refresh_brush_styles()

	# 6. Кнопки финализации: Выпустить на Рынок и Собрать для ЦОД
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	root.add_child(actions)

	_market_btn = Button.new()
	_market_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_market_btn.custom_minimum_size = Vector2(0, 82)
	_market_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_market_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_market_btn, UiPalette.ACCENT_CYAN_PILL, UiPalette.ACCENT_CYAN, UiPalette.TEXT_ON_CYAN, 18, 2)
	_market_btn.pressed.connect(func(): _fabricate("market"))
	actions.add_child(_market_btn)

	_dc_btn = Button.new()
	_dc_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dc_btn.custom_minimum_size = Vector2(0, 82)
	_dc_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_dc_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_dc_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 18, 2)
	_dc_btn.pressed.connect(func(): _fabricate("datacenter"))
	actions.add_child(_dc_btn)


func _load_from_state() -> void:
	var cd := GameState.chip_designer
	if cd.is_empty():
		return
	_chip_class = str(cd.get("selected_class", "CPU"))
	_grid_size = clampi(int(cd.get("grid_size", 4)), 4, 7)
	_name_edit.text = str(cd.get("draft_name", "TITAN-X4"))
	_grid_btn.text = "СЕТКА %d×%d" % [_grid_size, _grid_size]
	_canvas.load_cells(_grid_size, cd.get("draft_cells", []))
	_recalculate_preview()


func _on_class_selected(cls_id: String, _idx: int) -> void:
	var unlocked: Array = GameState.chip_designer.get("unlocked_classes", ["CPU"])
	if not unlocked.has(cls_id):
		_hint_label.text = "🔒 Архитектура %s изучается в Лаборатории (доступен предпросмотр чертежа)." % cls_id
	_chip_class = cls_id
	_recalculate_preview()


func _on_cycle_grid_size() -> void:
	AudioHaptics.tap_feedback()
	var max_g := clampi(int(GameState.chip_designer.get("max_unlocked_grid", 5)), 4, 7)
	var prev_cells := _canvas.export_cells()
	_grid_size = 4 if _grid_size >= max_g else (_grid_size + 1)
	_grid_btn.text = "СЕТКА %d×%d" % [_grid_size, _grid_size]
	_canvas.load_cells(_grid_size, prev_cells)
	_recalculate_preview()


func _on_toggle_thermal() -> void:
	AudioHaptics.tap_feedback()
	_canvas.set_thermal_mode(not _canvas.thermal_mode)
	_update_thermal_btn_style()


func _update_thermal_btn_style() -> void:
	if _canvas != null and _canvas.thermal_mode:
		_thermal_btn.text = "🔥 ТЕПЛОВИЗОР: ВКЛ"
		ThemeApplier.apply_button_styles(_thermal_btn, UiPalette.ACCENT_AMBER, UiPalette.ACCENT_AMBER_CORE, UiPalette.TEXT_ON_EMERALD, 16, 2)
	else:
		_thermal_btn.text = "🌡 СХЕМА ↔ ТЕПЛО"
		ThemeApplier.apply_button_styles(_thermal_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 16, 2)


func _refresh_brush_styles() -> void:
	for bid in _brush_buttons.keys():
		var btn: Button = _brush_buttons[bid]
		if bid == _canvas.active_brush:
			ThemeApplier.apply_button_styles(btn, UiPalette.ACCENT_CYAN_PILL, UiPalette.ACCENT_CYAN, UiPalette.TEXT_ON_CYAN, 14, 2)
		else:
			ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 14, 2)


func _recalculate_preview() -> void:
	var bonuses := LabProgressionCalc.extract_bonuses(GameState.laboratory)
	_last_eval = ChipPreviewCalc.evaluate_blueprint(_chip_class, _grid_size, _canvas.export_cells(), bonuses)
	_canvas.set_overlays(_last_eval.get("links", []), _last_eval.get("thermal_map", {}))

	_stat_compute.set_stat("ВЫЧИСЛ. МОЩЬ", NumberFormatter.format_compact(float(_last_eval["compute_score"])), UiPalette.ACCENT_EMERALD)
	_stat_mem.set_stat("ПАМЯТЬ GB/S", "%d GB/s" % int(_last_eval["memory_bw_gbps"]), UiPalette.ACCENT_PURPLE_LIGHT)
	_stat_watts.set_stat("ПИТАНИЕ (ВТ)", "%d W" % int(roundf(float(_last_eval["power_watts"]))), UiPalette.ACCENT_AMBER)
	_stat_tdp.set_stat("ТЕПЛО / ЛИМИТ TDP", "%d / %d W" % [int(roundf(float(_last_eval["heat_output_watts"]))), int(roundf(float(_last_eval["tdp_limit_watts"])))], UiPalette.ACCENT_CYAN)

	var thr := float(_last_eval["local_throttling_pct"])
	_stat_throttle.set_stat("ЛОК. ТРОТТЛИНГ", ("-%.1f%%" % thr) if thr > 0.1 else "0% (НОРМА)", UiPalette.ACCENT_RED if thr > 0.1 else UiPalette.ACCENT_EMERALD)

	var warn_parts: Array[String] = []
	var iso_cnt := int(_last_eval.get("isolated_blocks", 0))
	if iso_cnt > 0:
		warn_parts.append("⚠ Изоляция: %d бл. (-35%%)" % iso_cnt)
	if not bool(_last_eval.get("has_bus", true)) and _canvas.export_cells().size() >= 4:
		warn_parts.append("⚠ Нет ШИНЫ (-12%)")
	var warn_str := ("  ·  " + " · ".join(warn_parts)) if not warn_parts.is_empty() else ""

	var farm_pct := int(GameState.economy.get("allocation", {}).get("farm_pct", 65))
	var roi_min := ProgressionBalanceScript.estimate_chip_payback_minutes(
		float(_last_eval.get("fabrication_cost", 120000000.0)),
		float(_last_eval.get("compute_score", 1.0)),
		"datacenter",
		farm_pct
	)

	_hint_label.text = "Соседство: %+.0f%%  ·  Пик: %d°C  ·  Окуп. ЦОД: ~%.1f мин%s" % [
		float(_last_eval["adjacency_bonus_pct"]),
		int(roundf(float(_last_eval["peak_cell_temp_c"]))),
		roi_min,
		warn_str,
	]
	_refresh_unlocks_and_costs()


func _refresh_unlocks_and_costs() -> void:
	var unlocked: Array = GameState.chip_designer.get("unlocked_classes", ["CPU"])
	var is_open := unlocked.has(_chip_class)
	var cost_str := NumberFormatter.format_money(float(_last_eval.get("fabrication_cost", 120000000.0)))
	_market_btn.disabled = not is_open
	_dc_btn.disabled = not is_open
	_market_btn.text = ("🛒 НА РЫНОК (%s)" % cost_str) if is_open else ("🔒 ИЗУЧИТЕ %s В ЛАБЕ" % _chip_class)
	_dc_btn.text = ("🖥️ ДЛЯ ЦОД (%s)" % cost_str) if is_open else ("🔒 %s ЗАКРЫТ" % _chip_class)


func _fabricate(target: String) -> void:
	var bp := {
		"chip_class": _chip_class,
		"model_name": _name_edit.text.strip_edges(),
		"grid_size": _grid_size,
		"cells": _canvas.export_cells(),
	}
	var resp := GameState.fabricate_chip(bp, target)
	if resp.get("ok", false):
		AudioHaptics.play_sfx("fabricate", 20)
		var c: Dictionary = resp["data"].get("chip", {})
		_hint_label.text = "✅ Выпущен %s %s (%s) → %s!" % [
			str(c.get("chip_class", "")),
			str(c.get("model_name", "")),
			NumberFormatter.format_compact(float(c.get("compute_score", 0.0))),
			"РЫНОК" if target == "market" else "СКЛАД ЦОД",
		]
	else:
		AudioHaptics.play_sfx("alert", 25)
		_hint_label.text = "⚠ " + str(resp.get("error", {}).get("message", "Ошибка выпуска чипа."))
