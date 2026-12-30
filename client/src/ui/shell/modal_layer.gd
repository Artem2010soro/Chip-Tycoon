class_name ModalLayer
extends Control
## Слой модальных окон с затемнением фона и плавной анимацией открытия (каркас Этапа 0 под Этап 1).

var _font_bold: Font = FontRegistry.get_bold()
var _backdrop: ColorRect
var _dialog_card: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _body_label: Label
var _current_modal_id: String = ""


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_ui()
	EventBus.modal_requested.connect(open_modal)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = UiPalette.BG_MODAL_DIM
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_dialog_card = PanelContainer.new()
	_dialog_card.custom_minimum_size = Vector2(960, 0)
	_dialog_card.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.BG_SCREEN, UiPalette.BORDER_STANDARD, 28, 2, 36, 32)
	)
	center.add_child(_dialog_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	_dialog_card.add_child(col)

	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	header.add_child(title_col)

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", _font_bold)
	_title_label.add_theme_font_size_override("font_size", 40)
	_title_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	title_col.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	title_col.add_child(_subtitle_label)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(76, 76)
	ThemeApplier.apply_button_styles(
		close_btn,
		UiPalette.SURFACE_CARD_ALT,
		UiPalette.BORDER_STANDARD,
		UiPalette.TEXT_SECONDARY,
		18,
		2
	)
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	var body_panel := PanelContainer.new()
	body_panel.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 20, 2, 28, 24)
	)
	col.add_child(body_panel)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 25)
	_body_label.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	body_panel.add_child(_body_label)

	var ok_btn := Button.new()
	ok_btn.text = "ЗАКРЫТЬ ОКНО"
	ok_btn.custom_minimum_size = Vector2(0, 82)
	ThemeApplier.apply_button_styles(
		ok_btn,
		UiPalette.ACCENT_EMERALD_BRIGHT,
		UiPalette.ACCENT_EMERALD,
		UiPalette.TEXT_ON_EMERALD,
		18,
		2
	)
	ok_btn.pressed.connect(close_modal)
	col.add_child(ok_btn)


func open_modal(modal_id: String, _payload: Dictionary = {}) -> void:
	_current_modal_id = modal_id
	var p := GameState.profile
	var c := GameState.currencies

	match modal_id:
		"profile":
			_title_label.text = "ПРОФИЛЬ"
			_subtitle_label.text = "%s · ID: %s" % [
				str(p.get("tech_node_label", "7NM")),
				str(p.get("player_id", "")).substr(0, 12) + "..."
			]
			_body_label.text = (
				"Игрок: %s [%s]\nСтрана: %s\nМощность ЦОД: %s\nРейтинг взломов: %s\n\n"
				+ "Полная верстка карточек Профиля, Настроек и Таблиц лидеров подключается на Этапе 1."
			) % [
				str(p.get("nickname", "Asortini")),
				str(p.get("clan_tag", "HESH")),
				str(p.get("country_name", "РОССИЯ")),
				NumberFormatter.format_compact(float(p.get("datacenter_power", 0.0))),
				NumberFormatter.format_grouped_int(int(p.get("hack_rating", 0))),
			]
		"shop":
			_title_label.text = "МАГАЗИН И ВАЛЮТА"
			_subtitle_label.text = "КАРКАС МОДАЛЬНОГО СЛОЯ · ЭТАП 0"
			_body_label.text = (
				"Текущий баланс: %s\nКристаллы: %s\nОчки технологий: %s\n\n"
				+ "Витрина Кристаллов, скинов корпусов/стоек и ежедневных заданий подключается на Этапе 1."
			) % [
				NumberFormatter.format_money(float(c.get("money", 0.0))),
				NumberFormatter.format_compact(float(c.get("crystals", 0))),
				NumberFormatter.format_compact(float(c.get("tech_points", 0))),
			]
		_:
			_title_label.text = modal_id.to_upper()
			_subtitle_label.text = "СИСТЕМНОЕ ОКНО"
			_body_label.text = "Модальный контейнер AppShell активен."

	visible = true
	modulate.a = 0.0
	_dialog_card.pivot_offset = _dialog_card.size * 0.5
	_dialog_card.scale = Vector2(0.96, 0.96)

	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.14)
	tw.tween_property(_dialog_card, "scale", Vector2.ONE, 0.16)


func close_modal() -> void:
	if not visible:
		return
	AudioHaptics.tap_feedback()
	var closed_id := _current_modal_id
	_current_modal_id = ""
	visible = false
	EventBus.modal_closed.emit(closed_id)


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_modal()
