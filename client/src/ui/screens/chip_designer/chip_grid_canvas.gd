class_name ChipGridCanvas
extends Control
## Интерактивная подложка кристалла (4x4..7x7) с бонусами соседства и GPU-шейдером «Тепловизор» по ImageTexture (US-601, 0 StyleBox аллокаций в _draw).

signal cells_changed(new_cells: Array)

const ThermalShaderRes = preload("res://assets/shaders/thermal_vision.gdshader")
const MIN_TEMP_C := 26.0
const MAX_TEMP_C := 118.0

var grid_size: int = 4
var thermal_mode: bool = false
var active_brush: String = "core"

var _cell_map: Dictionary = {}
var _links: Array = []
var _thermal_map: Dictionary = {}
var _painting: bool = false

var _thermal_rect: ColorRect
var _shader_mat: ShaderMaterial
var _thermal_tex: ImageTexture

var _sb_frame_cyan: StyleBoxFlat
var _sb_frame_obsidian: StyleBoxFlat
var _sb_frame_thermal_hollow: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(0, 520)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP

	_sb_frame_cyan = ThemeApplier.make_panel(UiPalette.BG_DEEP, UiPalette.ACCENT_CYAN, 22, 2, 0, 0)
	_sb_frame_obsidian = ThemeApplier.make_panel(UiPalette.ACCENT_PURPLE_DIM, UiPalette.ACCENT_PURPLE_LIGHT, 22, 2, 0, 0)
	_sb_frame_thermal_hollow = ThemeApplier.make_panel(Color(0.03, 0.05, 0.07, 0.18), UiPalette.ACCENT_AMBER, 22, 2, 0, 0)

	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = ThermalShaderRes

	_thermal_rect = ColorRect.new()
	_thermal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thermal_rect.show_behind_parent = true
	_thermal_rect.visible = false
	_thermal_rect.material = _shader_mat
	add_child(_thermal_rect)
	_rebuild_thermal_texture()


func _ready() -> void:
	resized.connect(_sync_thermal_rect_geometry)
	EventBus.shop_updated.connect(func(_s: Dictionary): queue_redraw())
	_sync_thermal_rect_geometry()


func load_cells(p_grid_size: int, cells: Array) -> void:
	grid_size = clampi(p_grid_size, 4, 7)
	_cell_map.clear()
	for entry in cells:
		if typeof(entry) == TYPE_DICTIONARY:
			var x := int(entry.get("x", -1))
			var y := int(entry.get("y", -1))
			var mod := str(entry.get("module", ""))
			if x >= 0 and x < grid_size and y >= 0 and y < grid_size and not mod.is_empty():
				_cell_map["%d:%d" % [x, y]] = mod
	_rebuild_thermal_texture()
	queue_redraw()


func set_overlays(links: Array, thermal_map: Dictionary) -> void:
	_links = links
	_thermal_map = thermal_map
	_rebuild_thermal_texture()
	queue_redraw()


func set_thermal_mode(enabled: bool) -> void:
	thermal_mode = enabled
	if _thermal_rect != null:
		_thermal_rect.visible = enabled
	_sync_thermal_rect_geometry()
	queue_redraw()


func has_active_thermal_shader() -> bool:
	return thermal_mode and _thermal_rect != null and _thermal_rect.visible and _thermal_tex != null


func get_thermal_texture_size() -> Vector2i:
	return Vector2i(_thermal_tex.get_width(), _thermal_tex.get_height()) if _thermal_tex != null else Vector2i.ZERO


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
	var side := maxf(280.0, minf(size.x - 64.0, size.y - 44.0))
	return Rect2((size.x - side) * 0.5, (size.y - side) * 0.5, side, side)


func _sync_thermal_rect_geometry() -> void:
	if _thermal_rect == null:
		return
	var board := _compute_board_rect()
	_thermal_rect.position = board.position
	_thermal_rect.size = board.size


func _rebuild_thermal_texture() -> void:
	var g := clampi(grid_size, 4, 8)
	var img := Image.create(g, g, false, Image.FORMAT_RGBA8)
	var span := MAX_TEMP_C - MIN_TEMP_C
	for y in range(g):
		for x in range(g):
			var temp_c := float(_thermal_map.get("%d:%d" % [x, y], 34.0))
			var norm := clampf((temp_c - MIN_TEMP_C) / span, 0.0, 1.0)
			img.set_pixel(x, y, Color(norm, 0.0, 0.0, 1.0))
	if _thermal_tex == null or _thermal_tex.get_width() != g or _thermal_tex.get_height() != g:
		_thermal_tex = ImageTexture.create_from_image(img)
	else:
		_thermal_tex.update(img)
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("thermal_tex", _thermal_tex)


func _draw() -> void:
	_sync_thermal_rect_geometry()
	var board := _compute_board_rect()
	var frame := board.grow(20.0)
	var font_b := FontRegistry.get_bold()
	var font_r := FontRegistry.get_regular()

	var obsidian_skin := str(GameState.shop.get("equipped_chip_skin", "skin_chip_default")) == "skin_chip_obsidian"
	var frame_border := UiPalette.ACCENT_AMBER if thermal_mode else (UiPalette.ACCENT_PURPLE_LIGHT if obsidian_skin else UiPalette.ACCENT_CYAN)
	var frame_sb := _sb_frame_thermal_hollow if thermal_mode else (_sb_frame_obsidian if obsidian_skin else _sb_frame_cyan)
	draw_style_box(frame_sb, frame)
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
				_draw_thermal_cell(c_rect, mod, float(_thermal_map.get(key, 34.0)), font_b, font_r)
			else:
				_draw_schematic_cell(c_rect, x, y, mod, font_b, font_r)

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

	var font_sz := 19 if grid_size >= 7 else 22
	var sub_sz := 13 if grid_size >= 7 else 15
	draw_rect(rect, bg, true)
	draw_rect(rect, col, false, 2.5)
	draw_string(font_b, rect.position + Vector2(8, rect.size.y * 0.48), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, col)
	draw_string(font_r, rect.position + Vector2(8, rect.size.y * 0.78), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_sz, UiPalette.TEXT_SECONDARY)


func _draw_thermal_cell(rect: Rect2, mod: String, temp_c: float, font_b: Font, font_r: Font) -> void:
	# ИК-заливка рендерится GPU-шейдером на _thermal_rect позади; поверх рисуем только контур клетки и температуру
	var col := UiPalette.get_temperature_color(temp_c, 82.0)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.85), false, 1.8)
	var font_sz := 18 if grid_size >= 7 else 21
	var sub_sz := 13 if grid_size >= 7 else 15
	draw_string(font_b, rect.position + Vector2(6, rect.size.y * 0.50), "%d°C" % int(roundf(temp_c)), HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, UiPalette.TEXT_PRIMARY)
	var short_tag := "·" if mod.is_empty() else str(ChipPreviewCalc.MODULE_SPECS.get(mod, {}).get("short", mod))
	draw_string(font_r, rect.position + Vector2(6, rect.size.y * 0.80), short_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_sz, UiPalette.TEXT_PRIMARY)
