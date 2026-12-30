class_name ModalFrame
extends PanelContainer
## Универсальная рамка модального окна с заголовком, опциональной доп. кнопкой (например ⚙️), скроллом и футером.

signal close_requested
signal aux_action_requested

var content_vbox: VBoxContainer
var footer_vbox: VBoxContainer
var _title_label: Label
var _subtitle_label: Label
var _aux_btn: Button
var _aux_icon: VectorIcon


func _init(
	title_text: String = "ОКНО",
	subtitle_text: String = "",
	center_title: bool = false
) -> void:
	custom_minimum_size = Vector2(980, 0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.BG_SCREEN, UiPalette.BORDER_HOVER, 28, 2, 32, 28)
	)
	_build_frame(title_text, subtitle_text, center_title)


func _build_frame(title_text: String, subtitle_text: String, center_title: bool) -> void:
	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 22)
	add_child(root_col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	root_col.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	header.add_child(title_col)

	_title_label = Label.new()
	_title_label.text = title_text
	_title_label.add_theme_font_override("font", FontRegistry.get_bold())
	_title_label.add_theme_font_size_override("font_size", 40)
	_title_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	if center_title:
		_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_col.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = subtitle_text
	_subtitle_label.visible = not subtitle_text.is_empty()
	_subtitle_label.add_theme_font_size_override("font_size", 20)
	_subtitle_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	if center_title:
		_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_col.add_child(_subtitle_label)

	# Опциональная дополнительная кнопка справа (например, Настройки ⚙️ в окне Профиля)
	_aux_btn = Button.new()
	_aux_btn.visible = false
	_aux_btn.custom_minimum_size = Vector2(74, 74)
	ThemeApplier.apply_button_styles(_aux_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 18, 2, 0, 0)
	_aux_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		aux_action_requested.emit()
	)
	_aux_icon = VectorIcon.new(VectorIcon.Kind.SETTINGS_GEAR, UiPalette.ACCENT_CYAN, 3.0)
	_aux_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aux_btn.add_child(_aux_icon)
	header.add_child(_aux_btn)

	# Кнопка закрытия ✕
	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(74, 74)
	ThemeApplier.apply_button_styles(close_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 18, 2, 0, 0)
	close_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		close_requested.emit()
	)
	var close_icon := VectorIcon.new(VectorIcon.Kind.CLOSE_X, UiPalette.TEXT_SECONDARY, 3.2)
	close_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_btn.add_child(close_icon)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(scroll)

	content_vbox = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 20)
	scroll.add_child(content_vbox)

	footer_vbox = VBoxContainer.new()
	footer_vbox.visible = false
	footer_vbox.add_theme_constant_override("separation", 12)
	root_col.add_child(footer_vbox)


func set_titles(title_text: String, subtitle_text: String = "") -> void:
	_title_label.text = title_text
	_subtitle_label.text = subtitle_text
	_subtitle_label.visible = not subtitle_text.is_empty()


func enable_aux_button(icon_kind: VectorIcon.Kind, tooltip: String = "") -> void:
	_aux_icon.icon_kind = icon_kind
	_aux_btn.tooltip_text = tooltip
	_aux_btn.visible = true
