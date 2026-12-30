class_name SegmentedTabs
extends HBoxContainer
## Горизонтальный переключатель подкатегорий с неоновой заливкой активного пункта и точками уведомлений.

signal tab_selected(tab_id: String, index: int)

var _items: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _dots: Array[Panel] = []
var _active_index: int = 0


func _init(items: Array[Dictionary] = [], initial_index: int = 0) -> void:
	add_theme_constant_override("separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not items.is_empty():
		set_tabs(items, initial_index)


func set_tabs(items: Array[Dictionary], initial_index: int = 0) -> void:
	for child in get_children():
		child.queue_free()
	_items = items.duplicate(true)
	_buttons.clear()
	_dots.clear()
	_active_index = clampi(initial_index, 0, maxi(0, _items.size() - 1))

	for i in range(_items.size()):
		var cfg := _items[i]
		var btn := Button.new()
		btn.text = str(cfg.get("label", ""))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(110, 78)
		btn.clip_text = true
		btn.add_theme_font_override("font", FontRegistry.get_bold())
		btn.add_theme_font_size_override("font_size", 22)
		var idx := i
		btn.pressed.connect(func(): _on_tab_clicked(idx))

		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size = Vector2(14, 14)
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -24
		dot.offset_right = -10
		dot.offset_top = 10
		dot.offset_bottom = 24
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(dot)

		add_child(btn)
		_buttons.append(btn)
		_dots.append(dot)
		_apply_dot_style(dot, str(cfg.get("dot", "")))

	_refresh_styles()


func set_active_index(index: int, emit_change: bool = false) -> void:
	if _items.is_empty():
		return
	_active_index = clampi(index, 0, _items.size() - 1)
	_refresh_styles()
	if emit_change:
		tab_selected.emit(str(_items[_active_index].get("id", "")), _active_index)


func set_tab_dot(tab_id: String, dot_color_key: String) -> void:
	for i in range(_items.size()):
		if str(_items[i].get("id", "")) == tab_id:
			_items[i]["dot"] = dot_color_key
			_apply_dot_style(_dots[i], dot_color_key)
			break


func _on_tab_clicked(index: int) -> void:
	if index == _active_index:
		return
	AudioHaptics.tap_feedback()
	set_active_index(index, true)


func _refresh_styles() -> void:
	for i in range(_buttons.size()):
		var btn := _buttons[i]
		if i == _active_index:
			ThemeApplier.apply_button_styles(
				btn,
				UiPalette.ACCENT_CYAN_PILL,
				UiPalette.ACCENT_CYAN,
				UiPalette.TEXT_ON_CYAN,
				16,
				2,
				14,
				12
			)
		else:
			ThemeApplier.apply_button_styles(
				btn,
				UiPalette.SURFACE_CARD_ALT,
				UiPalette.BORDER_STANDARD,
				UiPalette.TEXT_SECONDARY,
				16,
				2,
				14,
				12
			)


func _apply_dot_style(dot: Panel, color_key: String) -> void:
	if color_key.is_empty():
		dot.visible = false
		return
	var col := UiPalette.ACCENT_EMERALD
	match color_key:
		"cyan":
			col = UiPalette.ACCENT_CYAN
		"red":
			col = UiPalette.ACCENT_RED
		"purple":
			col = UiPalette.ACCENT_PURPLE_LIGHT
		"amber":
			col = UiPalette.ACCENT_AMBER
		"dark":
			col = UiPalette.TEXT_ON_CYAN
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(7)
	dot.add_theme_stylebox_override("panel", sb)
	dot.visible = true
