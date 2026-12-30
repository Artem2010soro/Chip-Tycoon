class_name StatMiniCard
extends PanelContainer
## Компактная карточка показателя (заголовок капсом сверху + крупное цветное значение снизу, сетка Профиля/ЦОД).

var _caption_label: Label
var _value_label: Label


func _init(
	caption_text: String = "",
	value_text: String = "0",
	value_color: Color = UiPalette.TEXT_PRIMARY
) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(180, 128)
	add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 20, 2, 18, 16)
	)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(col)

	_caption_label = Label.new()
	_caption_label.text = caption_text
	_caption_label.clip_text = true
	_caption_label.add_theme_font_size_override("font_size", 18)
	_caption_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	col.add_child(_caption_label)

	_value_label = Label.new()
	_value_label.text = value_text
	_value_label.clip_text = true
	_value_label.add_theme_font_override("font", FontRegistry.get_bold())
	_value_label.add_theme_font_size_override("font_size", 31)
	_value_label.add_theme_color_override("font_color", value_color)
	col.add_child(_value_label)


func set_stat(caption_text: String, value_text: String, value_color: Color = UiPalette.TEXT_PRIMARY) -> void:
	_caption_label.text = caption_text
	_value_label.text = value_text
	_value_label.add_theme_color_override("font_color", value_color)
