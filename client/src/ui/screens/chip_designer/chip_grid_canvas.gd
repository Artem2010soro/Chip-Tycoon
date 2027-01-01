class_name ChipGridCanvas
extends Control
## Интерактивная подложка кристалла (4x4..6x6) с отрисовкой модулей, бонусов соседства и режима «Тепловизор» (0 фонового _process).

signal cells_changed(new_cells: Array)

var grid_size: int = 4
var thermal_mode: bool = false
var active_brush: String = "core"

var _cell_map: Dictionary = {}
var _links: Array = []
var _thermal_map: Dictionary = {}
var _painting: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0, 520)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	EventBus.shop_updated.connect(func(_s: Dictionary): queue_redraw())


func load_cells(p_grid_size: int, cells: Array) -> void:
	grid_size = clampi(p_grid_size, 4, 6)
	_cell_map.clear()
	for entry in cells:
		if typeof(entry) == TYPE_DICTIONARY:
			var x := int(entry.get("x", -1))
			var y := int(entry.get("y", -1))
			var mod := str(entry.get("module", ""))
			if x >= 0 and x < grid_size and y >= 0 and y < grid_size and not mod.is_empty():
				_cell_map["%d:%d" % [x, y]] = mod
	queue_redraw()


func set_overlays(links: Array, thermal_map: Dictionary) -> void:
	_links = links
	_thermal_map = thermal_map
	queue_redraw()


func set_thermal_mode(enabled: bool) -> void:
	thermal_mode = enabled
	queue_redraw()


func clear_grid() -> void:
	_cell_map.clear()
	cells_changed.emit(export_cells())
	queue_redraw()


func export_cells() -> Array:
	var out: Array = []
	for key in _cell_map.keys():
		var parts := str(key).split(":")
		out.append({"x": int(parts[0]), "y": int(parts[1]), "module": str(_cell_map[key])})
	return out


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed
		if event.pressed:
			_apply_brush_at(event.position)
			accept_event()
	elif event is InputEventMouseMotion and _painting:
		_apply_brush_at(event.position)
		accept_event()


func _apply_brush_at(local_pos: Vector2) -> void:
	var board := _compute_board_rect()
	if not board.has_point(local_pos):
		return
	var cell_step := board.size.x / float(grid_size)
	var gx := clampi(int(floor((local_pos.x - board.position.x) / cell_step)), 0, grid_size - 1)
	var gy := clampi(int(floor((local_pos.y - board.position.y) / cell_step)), 0, grid_size - 1)
	var key := "%d:%d" % [gx, gy]

	if active_brush == "erase":
		if _cell_map.has(key):
			_cell_map.erase(key)
			AudioHaptics.tap_feedback(6)
			cells_changed.emit(export_cells())
			queue_redraw()
	else:
		if str(_cell_map.get(key, "")) != active_brush:
			_cell_map[key] = active_brush
			AudioHaptics.tap_feedback(6)
			cells_changed.emit(export_cells())
			queue_redraw()


func _compute_board_rect() -> Rect2:
	var side := minf(size.x - 64.0, size.y - 44.0)
	side = maxf(280.0, side)
	return Rect2((size.x - side) * 0.5, (size.y - side) * 0.5, side, side)


func _draw() -> void:
	var board := _compute_board_rect()
	var frame := board.grow(20.0)
	var font_b := FontRegistry.get_bold()
	var font_r := FontRegistry.get_regular()

	# Корпус микропроцессора и контактные пины по периметру (с поддержкой косметического скина корпуса)
	var obsidian_skin := str(GameState.shop.get("equipped_chip_skin", "skin_chip_default")) == "skin_chip_obsidian"
	var frame_bg := UiPalette.ACCENT_PURPLE_DIM if obsidian_skin else UiPalette.BG_DEEP
	var frame_border := UiPalette.ACCENT_AMBER if thermal_mode else (UiPalette.ACCENT_PURPLE_LIGHT if obsidian_skin else UiPalette.ACCENT_CYAN)
	draw_style_box(ThemeApplier.make_panel(frame_bg, frame_border, 22, 2, 0, 0), frame)
	if obsidian_skin:
		draw_string(font_r, frame.position + Vector2(18, 16), "OBSIDIAN CARBON", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiPalette.ACCENT_PURPLE_LIGHT)
	for p in range(grid_size * 2):
		var t := (float(p) + 0.5) / float(grid_size * 2)
		var px := board.position.x + t * board.size.x
		var py := board.position.y + t * board.size.y
		draw_line(Vector2(px, frame.position.y - 8), Vector2(px, frame.position.y), frame_border, 3.0)
		draw_line(Vector2(px, frame.end.y), Vector2(px, frame.end.y + 8), frame_border, 3.0)
		draw_line(Vector2(frame.position.x - 8, py), Vector2(frame.position.x, py), frame_border, 3.0)
		draw_line(Vector2(frame.end.x, py), Vector2(frame.end.x + 8, py), frame_border, 3.0)

	var step := board.size.x / float(grid_size)
	for y in range(grid_size):
		for x in range(grid_size):
			var c_rect := Rect2(board.position.x + float(x) * step + 4.0, board.position.y + float(y) * step + 4.0, step - 8.0, step - 8.0)
			var key := "%d:%d" % [x, y]
			var mod := str(_cell_map.get(key, ""))
			if thermal_mode:
				_draw_thermal_cell(c_rect, mod, float(_thermal_map.get(key, 36.0)), font_b, font_r)
			else:
				_draw_schematic_cell(c_rect, x, y, mod, font_b, font_r)

	# Неоновые линии бонусов соседства поверх ячеек в режиме «Схема»
	if not thermal_mode:
		for link in _links:
			var a := Vector2(board.position.x + (float(link["ax"]) + 0.5) * step, board.position.y + (float(link["ay"]) + 0.5) * step)
			var b := Vector2(board.position.x + (float(link["bx"]) + 0.5) * step, board.position.y + (float(link["by"]) + 0.5) * step)
			var l_col := UiPalette.ACCENT_EMERALD_BRIGHT
			if str(link.get("kind", "")) == "cooling":
				l_col = UiPalette.ACCENT_CRYSTAL
			elif str(link.get("kind", "")) == "bus":
				l_col = UiPalette.ACCENT_AMBER
			draw_line(a, b, l_col, 4.0, true)
			draw_circle(a.lerp(b, 0.5), 5.0, l_col)


func _draw_schematic_cell(rect: Rect2, x: int, y: int, mod: String, font_b: Font, font_r: Font) -> void:
	if mod.is_empty():
		draw_rect(rect, UiPalette.SURFACE_SLOT, true)
		var is_edge := (x == 0 or y == 0 or x == grid_size - 1 or y == grid_size - 1)
		draw_rect(rect, UiPalette.BORDER_HOVER if is_edge else UiPalette.BORDER_SUBTLE, false, 1.5)
		return

	var col := UiPalette.ACCENT_EMERALD
	var bg := UiPalette.ACCENT_EMERALD_DIM
	var tag := "COR"
	var sub := "ЯДРО"
	match mod:
		"cache_l1":
			col = UiPalette.ACCENT_CYAN
			bg = UiPalette.ACCENT_CYAN_DIM
			tag = "L1"
			sub = "КЭШ"
		"cache_l2":
			col = UiPalette.BORDER_ACTIVE_TEAL
			bg = UiPalette.ACCENT_CYAN_DIM
			tag = "L2"
			sub = "КЭШ"
		"mem_ctrl":
			col = UiPalette.ACCENT_PURPLE_LIGHT
			bg = UiPalette.ACCENT_PURPLE_DIM
			tag = "MC"
			sub = "КРАЙ+" if (x == 0 or y == 0 or x == grid_size - 1 or y == grid_size - 1) else "ПАМ."
		"bus":
			col = UiPalette.ACCENT_AMBER
			bg = UiPalette.ACCENT_AMBER_DIM
			tag = "BUS"
			sub = "ШИНА"
		"heatsink":
			col = UiPalette.ACCENT_CRYSTAL
			bg = UiPalette.ACCENT_CRYSTAL_DIM
			tag = "HS"
			sub = "ОТВОД"

	draw_rect(rect, bg, true)
	draw_rect(rect, col, false, 2.5)
	draw_string(font_b, rect.position + Vector2(10, rect.size.y * 0.48), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
	draw_string(font_r, rect.position + Vector2(10, rect.size.y * 0.78), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiPalette.TEXT_SECONDARY)


func _draw_thermal_cell(rect: Rect2, mod: String, temp_c: float, font_b: Font, font_r: Font) -> void:
	var col := UiPalette.get_temperature_color(temp_c, 82.0)
	var fill := col
	fill.a = clampf(0.18 + (temp_c - 30.0) / 110.0, 0.16, 0.72)
	draw_rect(rect, fill, true)
	draw_rect(rect, col, false, 2.0)
	draw_string(font_b, rect.position + Vector2(8, rect.size.y * 0.50), "%d°C" % int(roundf(temp_c)), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiPalette.TEXT_PRIMARY)
	var short_tag := "ПУСТО" if mod.is_empty() else str(ChipPreviewCalc.MODULE_SPECS.get(mod, {}).get("short", mod))
	draw_string(font_r, rect.position + Vector2(8, rect.size.y * 0.80), short_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
