class_name UpgradeCard
extends PanelContainer
## Карточка покупки, улучшения или исследования (уровень, текущий -> следующий параметр, кнопка цены или МАКС).

signal action_pressed(card_id: String)

enum ActionState {
	AVAILABLE,
	UNAFFORDABLE,
	MAXED,
	EQUIP_READY,
}

var card_id: String = ""
var _title_label: Label
var _level_label: Label
var _meta_label: Label
var _current_val_label: Label
var _arrow_label: Label
var _next_val_label: Label
var _desc_label: Label
var _action_btn: Button


func _init(p_card_id: String = "") -> void:
	card_id = p_card_id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()


func _build_ui() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", FontRegistry.get_bold())
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	col.add_child(_title_label)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	col.add_child(sub_row)

	_level_label = Label.new()
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_label.add_theme_font_size_override("font_size", 20)
	_level_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	sub_row.add_child(_level_label)

	_meta_label = Label.new()
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meta_label.add_theme_font_size_override("font_size", 20)
	_meta_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	sub_row.add_child(_meta_label)

	var val_row := HBoxContainer.new()
	val_row.add_theme_constant_override("separation", 10)
	col.add_child(val_row)

	_current_val_label = Label.new()
	_current_val_label.add_theme_font_override("font", FontRegistry.get_bold())
	_current_val_label.add_theme_font_size_override("font_size", 32)
	_current_val_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	val_row.add_child(_current_val_label)

	_arrow_label = Label.new()
	_arrow_label.text = "→"
	_arrow_label.add_theme_font_size_override("font_size", 26)
	_arrow_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	val_row.add_child(_arrow_label)

	_next_val_label = Label.new()
	_next_val_label.add_theme_font_override("font", FontRegistry.get_bold())
	_next_val_label.add_theme_font_size_override("font_size", 32)
	_next_val_label.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	val_row.add_child(_next_val_label)

	_desc_label = Label.new()
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_font_size_override("font_size", 21)
	_desc_label.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	col.add_child(_desc_label)

	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(0, 74)
	_action_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		action_pressed.emit(card_id)
	)
	col.add_child(_action_btn)


func configure(data: Dictionary) -> void:
	if data.has("id"):
		card_id = str(data["id"])
	_title_label.text = str(data.get("title", ""))
	_level_label.text = str(data.get("level_text", ""))
	_meta_label.text = str(data.get("meta_text", ""))
	_desc_label.text = str(data.get("description", ""))
	_desc_label.visible = not _desc_label.text.is_empty()

	var cur_val := str(data.get("current_value", ""))
	var nxt_val := str(data.get("next_value", ""))
	_current_val_label.text = cur_val
	_current_val_label.visible = not cur_val.is_empty()
	_arrow_label.visible = (not cur_val.is_empty() and not nxt_val.is_empty())
	_next_val_label.text = nxt_val
	_next_val_label.visible = not nxt_val.is_empty()

	var state: int = int(data.get("state", ActionState.AVAILABLE))
	_action_btn.text = str(data.get("button_text", "КУПИТЬ"))

	match state:
		ActionState.AVAILABLE:
			_action_btn.disabled = false
			add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_EMERALD, 20, 2, 22, 20))
			ThemeApplier.apply_button_styles(_action_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
		ActionState.EQUIP_READY:
			_action_btn.disabled = false
			add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.ACCENT_CYAN, 20, 2, 22, 20))
			ThemeApplier.apply_button_styles(_action_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 16, 2)
		ActionState.UNAFFORDABLE:
			_action_btn.disabled = true
			add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 20, 2, 22, 20))
			ThemeApplier.apply_button_styles(_action_btn, UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, UiPalette.TEXT_DISABLED, 16, 2)
		_:
			_action_btn.disabled = true
			add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 20, 2, 22, 20))
			ThemeApplier.apply_button_styles(_action_btn, UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, UiPalette.TEXT_MUTED, 16, 2)
