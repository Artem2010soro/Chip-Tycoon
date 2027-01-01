class_name AppShell
extends Control
## Главная оболочка приложения: Safe Area + TopHud + 6 постоянных экранов + BottomNavBar + ModalLayer.

const SCREEN_SCENES := {
	EventBus.TabId.MARKET: preload("res://src/ui/screens/market/market_screen.tscn"),
	EventBus.TabId.CHIP_DESIGNER: preload("res://src/ui/screens/chip_designer/chip_designer_screen.tscn"),
	EventBus.TabId.DATACENTER: preload("res://src/ui/screens/datacenter/datacenter_screen.tscn"),
	EventBus.TabId.LABORATORY: preload("res://src/ui/screens/laboratory/laboratory_screen.tscn"),
	EventBus.TabId.PVP: preload("res://src/ui/screens/pvp/pvp_screen.tscn"),
	EventBus.TabId.CLANS: preload("res://src/ui/screens/clans/clans_screen.tscn"),
}

var _safe_area_margin: MarginContainer
var _screen_container: Control
var _screens: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_shell()
	_apply_safe_area_insets()
	get_viewport().size_changed.connect(_apply_safe_area_insets)

	EventBus.tab_requested.connect(switch_to_tab)
	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _check_afk_modal())
	switch_to_tab(EventBus.TabId.DATACENTER)
	_check_afk_modal()


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = UiPalette.BG_DEEP
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_safe_area_margin = MarginContainer.new()
	_safe_area_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_area_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 0)
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_area_margin.add_child(main_vbox)

	# 1. Верхний HUD
	var top_hud := TopHud.new()
	main_vbox.add_child(top_hud)

	# 2. Центральная рабочая область с 6 предзагруженными экранами (без перезагрузки сцен)
	_screen_container = Control.new()
	_screen_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_screen_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_screen_container.clip_contents = true
	main_vbox.add_child(_screen_container)

	var workspace_bg := ColorRect.new()
	workspace_bg.color = UiPalette.BG_SCREEN
	workspace_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_container.add_child(workspace_bg)

	for tab_id in SCREEN_SCENES.keys():
		var packed: PackedScene = SCREEN_SCENES[tab_id]
		var instance: Control = packed.instantiate()
		instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		instance.visible = false
		instance.process_mode = Node.PROCESS_MODE_DISABLED
		_screen_container.add_child(instance)
		_screens[tab_id] = instance

	# 3. Нижний бар навигации (6 вкладок)
	var bottom_nav := BottomNavBar.new()
	main_vbox.add_child(bottom_nav)

	# 4. Поверхностный слой модальных окон
	var modal_layer := ModalLayer.new()
	add_child(modal_layer)


func switch_to_tab(tab_id: int) -> void:
	if not _screens.has(tab_id):
		return
	for id in _screens.keys():
		var screen_node: Control = _screens[id]
		var is_active := (int(id) == tab_id)
		screen_node.visible = is_active
		screen_node.process_mode = Node.PROCESS_MODE_INHERIT if is_active else Node.PROCESS_MODE_DISABLED

	GameState.active_tab = tab_id
	EventBus.tab_changed.emit(tab_id)


func _check_afk_modal() -> void:
	if float(GameState.pending_afk_report.get("net_earned", 0.0)) > 0.0:
		EventBus.modal_requested.emit("afk_income", {})


func _apply_safe_area_insets() -> void:
	if _safe_area_margin == null:
		return

	var top_inset := 0
	var bottom_inset := 0
	var left_inset := 0
	var right_inset := 0

	if OS.has_feature("mobile"):
		var win_size := Vector2(DisplayServer.window_get_size())
		var safe_rect := Rect2(DisplayServer.get_display_safe_area())
		var vp_size := get_viewport_rect().size
		if win_size.x > 0.0 and win_size.y > 0.0 and safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0:
			var scale_x := vp_size.x / win_size.x
			var scale_y := vp_size.y / win_size.y
			left_inset = maxi(0, int(roundf(safe_rect.position.x * scale_x)))
			top_inset = maxi(0, int(roundf(safe_rect.position.y * scale_y)))
			right_inset = maxi(0, int(roundf((win_size.x - safe_rect.end.x) * scale_x)))
			bottom_inset = maxi(0, int(roundf((win_size.y - safe_rect.end.y) * scale_y)))

	_safe_area_margin.add_theme_constant_override("margin_top", top_inset)
	_safe_area_margin.add_theme_constant_override("margin_bottom", bottom_inset)
	_safe_area_margin.add_theme_constant_override("margin_left", left_inset)
	_safe_area_margin.add_theme_constant_override("margin_right", right_inset)
