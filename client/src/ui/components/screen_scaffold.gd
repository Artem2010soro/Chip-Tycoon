class_name ScreenScaffold
extends MarginContainer
## Базовый каркас экрана раздела для Этапа 0 (единая дизайн-система до детальной верстки на Этапе 2).

var section_title: String = "РАЗДЕЛ"
var section_subtitle: String = "СИСТЕМНЫЙ КАРКАС · ЭТАП 0"
var accent_color: Color = UiPalette.ACCENT_CYAN
var planned_widgets: Array[String] = []
var tab_key: String = "datacenter"

var _font_bold: Font = FontRegistry.get_bold()
var _telemetry_label: Label
var _eco_btn: Button


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("margin_left", 28)
	add_theme_constant_override("margin_right", 28)
	add_theme_constant_override("margin_top", 24)
	add_theme_constant_override("margin_bottom", 24)

	_build_scaffold()
	EventBus.economy_updated.connect(_on_telemetry_refresh)
	EventBus.power_saving_changed.connect(func(_on: bool): _refresh_eco_button())
	_on_telemetry_refresh(GameState.economy)
	_refresh_eco_button()


func _build_scaffold() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 22)
	scroll.add_child(col)

	# Заголовок экрана (как в референсе ИССЛЕДОВАНИЯ / ПРОФИЛЬ)
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 6)
	col.add_child(header_box)

	var title_lbl := Label.new()
	title_lbl.text = section_title
	title_lbl.add_theme_font_override("font", _font_bold)
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	header_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = section_subtitle
	sub_lbl.add_theme_font_size_override("font_size", 21)
	sub_lbl.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	header_box.add_child(sub_lbl)

	# Карточка живой телеметрии (проверка NumberFormatter + BackendGateway)
	var telemetry_card := PanelContainer.new()
	telemetry_card.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.SURFACE_CARD, accent_color.darkened(0.45), 22, 2, 28, 24)
	)
	col.add_child(telemetry_card)

	var tele_col := VBoxContainer.new()
	tele_col.add_theme_constant_override("separation", 12)
	telemetry_card.add_child(tele_col)

	var tele_cap := Label.new()
	tele_cap.text = "ТЕЛЕМЕТРИЯ MOCK-GATEWAY (UTC SYNC)"
	tele_cap.add_theme_font_override("font", _font_bold)
	tele_cap.add_theme_font_size_override("font_size", 20)
	tele_cap.add_theme_color_override("font_color", accent_color)
	tele_col.add_child(tele_cap)

	_telemetry_label = Label.new()
	_telemetry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telemetry_label.add_theme_font_size_override("font_size", 25)
	_telemetry_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	tele_col.add_child(_telemetry_label)

	# Список модулей экрана по плану Этапа 2
	var plan_card := PanelContainer.new()
	plan_card.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, 22, 2, 28, 24)
	)
	col.add_child(plan_card)

	var plan_col := VBoxContainer.new()
	plan_col.add_theme_constant_override("separation", 14)
	plan_card.add_child(plan_col)

	var plan_cap := Label.new()
	plan_cap.text = "ГОТОВО К ВЕРСТКЕ ВИДЖЕТОВ (ЭТАП 2)"
	plan_cap.add_theme_font_override("font", _font_bold)
	plan_cap.add_theme_font_size_override("font_size", 20)
	plan_cap.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	plan_col.add_child(plan_cap)

	for item_text in planned_widgets:
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override(
			"panel",
			ThemeApplier.make_panel(UiPalette.SURFACE_SLOT, UiPalette.BORDER_SUBTLE, 16, 2, 20, 16)
		)
		var row_lbl := Label.new()
		row_lbl.text = "▸  " + item_text
		row_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_lbl.add_theme_font_size_override("font_size", 24)
		row_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
		slot.add_child(row_lbl)
		plan_col.add_child(slot)

	# Интерактивные переключатели для проверки UI-темы и бейджей на Этапе 0
	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 16)
	col.add_child(actions_row)

	var badge_btn := Button.new()
	badge_btn.text = "ТЕСТ ТОЧКИ ВКЛАДКИ"
	badge_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_btn.custom_minimum_size = Vector2(0, 82)
	ThemeApplier.apply_button_styles(
		badge_btn,
		UiPalette.SURFACE_CARD_ALT,
		UiPalette.BORDER_STANDARD,
		UiPalette.TEXT_PRIMARY,
		18,
		2
	)
	badge_btn.pressed.connect(_on_toggle_badge_pressed)
	actions_row.add_child(badge_btn)

	_eco_btn = Button.new()
	_eco_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_eco_btn.custom_minimum_size = Vector2(0, 82)
	_eco_btn.pressed.connect(_on_toggle_eco_pressed)
	actions_row.add_child(_eco_btn)


func _on_telemetry_refresh(eco: Dictionary) -> void:
	if _telemetry_label == null or eco.is_empty():
		return
	var used_kw := NumberFormatter.format_power_kw(float(eco.get("power_used_kw", 4.7)))
	var max_kw := NumberFormatter.format_power_kw(float(eco.get("power_limit_kw", 6.7)))
	var temp_str := NumberFormatter.format_temperature(float(eco.get("hall_temp_c", 77.0)))
	var boost_left := NumberFormatter.format_duration(int(eco.get("boost_seconds_left", 421)))
	var freq_demo := NumberFormatter.format_frequency_ghz(3.07)

	_telemetry_label.text = (
		"Питание PSU: %s из %s  ·  Нагрев: %s\n"
		+ "Эталон частоты: %s  ·  Буст ×2: %s"
	) % [used_kw, max_kw, temp_str, freq_demo, boost_left]


func _refresh_eco_button() -> void:
	if _eco_btn == null:
		return
	if AudioHaptics.battery_saver_enabled:
		_eco_btn.text = "ЭКО 30 FPS: ВКЛ"
		ThemeApplier.apply_button_styles(
			_eco_btn,
			UiPalette.ACCENT_EMERALD_BRIGHT,
			UiPalette.ACCENT_EMERALD,
			UiPalette.TEXT_ON_EMERALD,
			18,
			2
		)
	else:
		_eco_btn.text = "ЭКО 30 FPS: ВЫКЛ"
		ThemeApplier.apply_button_styles(
			_eco_btn,
			UiPalette.SURFACE_CARD_ALT,
			UiPalette.BORDER_STANDARD,
			UiPalette.TEXT_SECONDARY,
			18,
			2
		)


func _on_toggle_badge_pressed() -> void:
	AudioHaptics.tap_feedback()
	var current: String = str(GameState.notifications.get(tab_key, ""))
	var next_color := "" if not current.is_empty() else "emerald"
	EventBus.tab_badge_changed.emit(tab_key, next_color)


func _on_toggle_eco_pressed() -> void:
	AudioHaptics.tap_feedback()
	GameState.set_battery_saver(not AudioHaptics.battery_saver_enabled)
