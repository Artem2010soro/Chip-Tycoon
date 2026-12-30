class_name BottomNavBar
extends PanelContainer
## Нижняя панель навигации на 6 вкладок с векторными иконками и неоновыми точками уведомлений.

const TAB_CONFIGS := [
	{"id": EventBus.TabId.MARKET, "key": "market", "label": "РЫНОК", "icon": VectorIcon.Kind.TAB_MARKET},
	{"id": EventBus.TabId.CHIP_DESIGNER, "key": "chip_designer", "label": "ЧИПЫ", "icon": VectorIcon.Kind.TAB_CHIP},
	{"id": EventBus.TabId.DATACENTER, "key": "datacenter", "label": "ЦОД", "icon": VectorIcon.Kind.TAB_DATACENTER},
	{"id": EventBus.TabId.LABORATORY, "key": "laboratory", "label": "ЛАБА", "icon": VectorIcon.Kind.TAB_LAB},
	{"id": EventBus.TabId.PVP, "key": "pvp", "label": "ВЗЛОМ", "icon": VectorIcon.Kind.TAB_PVP},
	{"id": EventBus.TabId.CLANS, "key": "clans", "label": "КЛАНЫ", "icon": VectorIcon.Kind.TAB_CLANS},
]

var _font_bold: Font = FontRegistry.get_bold()
var _tab_nodes: Dictionary = {}
var _active_tab_id: int = EventBus.TabId.DATACENTER


func _ready() -> void:
	custom_minimum_size = Vector2(0, 152)
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = UiPalette.BG_BOTTOM_BAR
	bar_style.border_color = UiPalette.BORDER_SUBTLE
	bar_style.border_width_top = 2
	bar_style.content_margin_left = 14
	bar_style.content_margin_right = 14
	bar_style.content_margin_top = 14
	bar_style.content_margin_bottom = 14
	add_theme_stylebox_override("panel", bar_style)

	_build_tabs()
	EventBus.tab_changed.connect(_on_tab_changed)
	EventBus.tab_badge_changed.connect(_on_badge_changed)
	EventBus.state_bootstrapped.connect(func(_state: Dictionary): _apply_badges_from_state())

	_apply_badges_from_state()
	_refresh_active_visuals()


func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)

	for cfg in TAB_CONFIGS:
		var tab_id: int = cfg["id"]
		var tab_key: String = cfg["key"]

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(148, 120)
		btn.pressed.connect(func(): _on_tab_button_pressed(tab_id))

		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(col)

		var icon_holder := Control.new()
		icon_holder.custom_minimum_size = Vector2(56, 54)
		icon_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(icon_holder)

		var icon := VectorIcon.new(cfg["icon"], UiPalette.TEXT_MUTED, 3.2)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_holder.add_child(icon)

		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size = Vector2(14, 14)
		dot.position = Vector2(46, -2)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		icon_holder.add_child(dot)

		var caption := Label.new()
		caption.text = cfg["label"]
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_override("font", _font_bold)
		caption.add_theme_font_size_override("font_size", 18)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(caption)

		row.add_child(btn)
		_tab_nodes[tab_id] = {
			"key": tab_key,
			"button": btn,
			"icon": icon,
			"caption": caption,
			"dot": dot,
		}


func _on_tab_button_pressed(tab_id: int) -> void:
	if tab_id == _active_tab_id:
		return
	AudioHaptics.tap_feedback()
	EventBus.tab_requested.emit(tab_id)


func _on_tab_changed(tab_id: int) -> void:
	_active_tab_id = tab_id
	_refresh_active_visuals()


func _refresh_active_visuals() -> void:
	for tab_id in _tab_nodes.keys():
		var item: Dictionary = _tab_nodes[tab_id]
		var btn: Button = item["button"]
		var icon: VectorIcon = item["icon"]
		var caption: Label = item["caption"]
		var is_active: bool = (int(tab_id) == _active_tab_id)

		if is_active:
			var active_sb := ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, 24, 2, 8, 8)
			btn.add_theme_stylebox_override("normal", active_sb)
			btn.add_theme_stylebox_override("hover", active_sb)
			btn.add_theme_stylebox_override("pressed", active_sb)
			btn.add_theme_stylebox_override("focus", active_sb)
			icon.stroke_color = UiPalette.ACCENT_CYAN
			caption.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
		else:
			var idle_sb := ThemeApplier.make_panel(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 24, 0, 8, 8)
			var hover_sb := ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_SUBTLE, 24, 1, 8, 8)
			btn.add_theme_stylebox_override("normal", idle_sb)
			btn.add_theme_stylebox_override("hover", hover_sb)
			btn.add_theme_stylebox_override("pressed", hover_sb)
			btn.add_theme_stylebox_override("focus", idle_sb)
			icon.stroke_color = UiPalette.TEXT_MUTED
			caption.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)


func _apply_badges_from_state() -> void:
	for tab_id in _tab_nodes.keys():
		var item: Dictionary = _tab_nodes[tab_id]
		var key: String = item["key"]
		var badge_col_key: String = str(GameState.notifications.get(key, ""))
		_set_dot_visual(item["dot"], badge_col_key)


func _on_badge_changed(tab_key: String, badge_color_key: String) -> void:
	GameState.notifications[tab_key] = badge_color_key
	for tab_id in _tab_nodes.keys():
		var item: Dictionary = _tab_nodes[tab_id]
		if item["key"] == tab_key:
			_set_dot_visual(item["dot"], badge_color_key)
			break


func _set_dot_visual(dot: Panel, badge_color_key: String) -> void:
	if badge_color_key.is_empty():
		dot.visible = false
		return

	var col := UiPalette.ACCENT_EMERALD
	match badge_color_key:
		"cyan":
			col = UiPalette.ACCENT_CYAN
		"amber":
			col = UiPalette.ACCENT_AMBER
		"red":
			col = UiPalette.ACCENT_RED
		"purple":
			col = UiPalette.ACCENT_PURPLE_LIGHT
		_:
			col = UiPalette.ACCENT_EMERALD

	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(7)
	dot.add_theme_stylebox_override("panel", sb)
	dot.visible = true
