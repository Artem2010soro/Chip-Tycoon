extends Control
## Конструктор чипов (M2): выбор типа чипа (CPU/GPU/TPU) большими кнопками,
## сетка 4×4, палитра модулей, тепловизор, панель характеристик и сохранение
## чертежа в GameState. При сохранении требуется имя чипа и записываются
## краткие характеристики (макс. мощность, потребление, ядра, объём кэша).
##
## Установка компонентов: зажать ЛКМ и провести по ячейкам (drag-select).
## Тепловизор: цвет ячейки вычисляется по дельте температуры —
## самая холодная → жёлтый, самая горячая → красный.

const GRID_SIZE := 4
const ChipBlueprintScript = preload("res://scripts/models/chip_blueprint.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")

# Описание доступных типов чипов: id -> {name, icon, desc}.
const CHIP_TYPES := {
	"CPU": { "name": "CPU", "icon": "🧠", "desc": "Универсальный процессор" },
	"GPU": { "name": "GPU", "icon": "🎮", "desc": "Графический ускоритель" },
	"TPU": { "name": "TPU", "icon": "🤖", "desc": "Тензорный процессор" },
}

var _blueprint: ChipBlueprint
var _selected_module: String = ""
var _heatmap_enabled: bool = false

# Ссылки на ячейки сетки и кнопки палитры (заполняются в _ready).
var _grid_cells: Array[Panel] = []
var _grid_labels: Array[Label] = []
var _palette_buttons: Array[Button] = []

# Drag-select состояние
var _is_dragging: bool = false


func _ready() -> void:
	_blueprint = ChipBlueprintScript.new()
	ChipValidatorScript.load_module_db()
	add_child(HudScript.new())
	add_child(NavBarScript.new())
	_build_grid()
	_build_palette()
	_build_type_buttons()
	$MarginContainer/VBox/BottomBar/SaveBtn.pressed.connect(_on_save)
	$MarginContainer/VBox/TopBar/HeatmapBtn.toggled.connect(_on_heatmap_toggled)
	_select_module("core_v1")
	_show_type_selection()


func _build_grid() -> void:
	var grid := $MarginContainer/VBox/GridContainer
	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var panel := Panel.new()
			panel.name = "Cell_%d_%d" % [r, c]
			panel.custom_minimum_size = Vector2(96, 96)
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
			panel.mouse_filter = Control.MOUSE_FILTER_STOP
			panel.add_theme_stylebox_override("panel", _cell_stylebox())
			panel.gui_input.connect(_on_cell_gui_input.bind(r, c))
			panel.mouse_entered.connect(_on_cell_mouse_entered.bind(r, c))
			grid.add_child(panel)
			_grid_cells.append(panel)

			var label := Label.new()
			label.name = "CellLabel_%d_%d" % [r, c]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.size_flags_vertical = Control.SIZE_EXPAND_FILL
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(label)
			_grid_labels.append(label)


func _build_palette() -> void:
	var palette := $MarginContainer/VBox/PaletteScroll/Palette
	var modules := ChipValidatorScript.get_all_modules()
	for def in modules:
		var btn := Button.new()
		btn.text = "%s\n%d Вт" % [def.short_name, int(def.watt)]
		btn.custom_minimum_size = Vector2(150, 80)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.toggle_mode = true
		btn.set_meta("module_id", def.id)
		btn.pressed.connect(_on_palette_pressed.bind(def.id))
		palette.add_child(btn)
		_palette_buttons.append(btn)


func _cell_stylebox() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("10151f")
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color("2a3a52")
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	return sb


## Компактные кнопки выбора типа чипа с иконкой и описанием.
func _build_type_buttons() -> void:
	var hbox: HBoxContainer = $MarginContainer/VBox/TypeSelectPanel/TypeSelectVBox/TypeButtons
	var unlocked: Array = GameState.profile.unlocked_chip_types

	for type_id in CHIP_TYPES:
		var meta: Dictionary = CHIP_TYPES[type_id]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(230, 260)

		var bvbox := VBoxContainer.new()
		bvbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bvbox.alignment = BoxContainer.ALIGNMENT_CENTER
		bvbox.add_theme_constant_override("separation", 10)
		btn.add_child(bvbox)

		var icon := Label.new()
		icon.text = str(meta["icon"])
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.add_theme_font_size_override("font_size", 80)
		bvbox.add_child(icon)

		var type_name := Label.new()
		type_name.text = str(meta["name"])
		type_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		type_name.add_theme_font_size_override("font_size", 36)
		bvbox.add_child(type_name)

		var desc := Label.new()
		desc.text = str(meta["desc"])
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 20)
		bvbox.add_child(desc)

		var locked: bool = not (type_id in unlocked)
		if locked:
			var lock := Label.new()
			lock.text = "🔒 Недоступно"
			lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock.add_theme_color_override("font_color", Color("ff4444"))
			bvbox.add_child(lock)

		btn.disabled = locked
		btn.pressed.connect(_on_type_selected.bind(type_id))
		hbox.add_child(btn)


func _show_type_selection() -> void:
	$MarginContainer/VBox/TypeSelectPanel.visible = true
	$MarginContainer/VBox/ChipNameBox.visible = false
	$MarginContainer/VBox/GridContainer.visible = false
	$MarginContainer/VBox/PaletteScroll.visible = false
	$MarginContainer/VBox/StatsPanel.visible = false
	$MarginContainer/VBox/StatusLabel.visible = false
	$MarginContainer/VBox/BottomBar.visible = false


func _show_designer() -> void:
	$MarginContainer/VBox/TypeSelectPanel.visible = false
	$MarginContainer/VBox/ChipNameBox.visible = true
	$MarginContainer/VBox/GridContainer.visible = true
	$MarginContainer/VBox/PaletteScroll.visible = true
	$MarginContainer/VBox/StatsPanel.visible = true
	$MarginContainer/VBox/StatusLabel.visible = true
	$MarginContainer/VBox/BottomBar.visible = true
	_refresh()


func _on_type_selected(type_id: String) -> void:
	_blueprint.chip_type = type_id
	$MarginContainer/VBox/TopBar/Title.text = "Конструктор: %s" % type_id
	_show_designer()


func _on_back() -> void:
	# Если выбор типа открыт или чип пуст — просто назад, иначе — назад к выбору типа.
	if $MarginContainer/VBox/TypeSelectPanel.visible:
		SceneManager.back()
		return
	if _blueprint_is_empty():
		SceneManager.back()
		return
	_show_type_selection()


func _blueprint_is_empty() -> bool:
	for cell in _blueprint.grid:
		if not cell.is_empty():
			return false
	return true


func _on_cell_gui_input(event: InputEvent, row: int, col: int) -> void:
	if _selected_module.is_empty():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_apply_cell(row, col)
			else:
				_is_dragging = false


func _on_cell_mouse_entered(row: int, col: int) -> void:
	if _is_dragging:
		_apply_cell(row, col)


func _apply_cell(row: int, col: int) -> void:
	if _selected_module.is_empty():
		return
	if _blueprint.get_cell(row, col) != _selected_module:
		_blueprint.set_cell(row, col, _selected_module)
		_refresh()


func _on_palette_pressed(module_id: String) -> void:
	_select_module(module_id)


func _select_module(module_id: String) -> void:
	_selected_module = module_id
	for btn in _palette_buttons:
		if btn.get_meta("module_id") == module_id:
			btn.button_pressed = true
		else:
			btn.button_pressed = false


func _on_heatmap_toggled(enabled: bool) -> void:
	_heatmap_enabled = enabled
	_refresh()


func _on_save() -> void:
	var name_edit: LineEdit = $MarginContainer/VBox/ChipNameBox/ChipNameEdit
	var chip_name := name_edit.text.strip_edges()
	if chip_name.is_empty():
		$MarginContainer/VBox/StatusLabel.text = "⚠️ Укажите имя чипа перед сохранением"
		return

	_blueprint.chip_name = chip_name
	_blueprint.results = ChipValidatorScript.recalculate(_blueprint)
	_fill_short_stats(_blueprint)

	var id := new_id()
	GameState.profile.saved_blueprints[id] = _blueprint
	EventBus.chip_saved.emit(id)
	$MarginContainer/VBox/StatusLabel.text = "✅ Чип «%s» сохранён" % chip_name


## Заполняет краткие характеристики: макс. мощность, потребление, ядра, кэш.
func _fill_short_stats(bp: ChipBlueprint) -> void:
	var results := ChipValidatorScript.recalculate(bp)
	bp.max_power = float(results.get("effective_power", 0.0))
	bp.watt = float(results.get("watt", 0.0))

	var cores := 0
	var cache := 0.0
	for module_id in bp.grid:
		if str(module_id).is_empty():
			continue
		var def := ChipValidatorScript.get_module(module_id)
		if def == null:
			continue
		if def.type == "core":
			cores += 1
		elif def.type.begins_with("cache"):
			cache += def.power
	bp.core_count = cores
	bp.cache_volume = cache


func new_id() -> String:
	return "bp_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]


func _refresh() -> void:
	var results := ChipValidatorScript.recalculate(_blueprint)
	_blueprint.results = results

	var heatmap_values: Array[float] = []
	var min_heat := INF
	var max_heat := -INF
	var has_modules := false

	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var idx := r * GRID_SIZE + c
			var module_id := _blueprint.get_cell(r, c)
			if module_id.is_empty():
				heatmap_values.append(-1.0)
			else:
				var h: float = results.heatmap[idx]
				heatmap_values.append(h)
				if h < min_heat: min_heat = h
				if h > max_heat: max_heat = h
				has_modules = true

	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var idx := r * GRID_SIZE + c
			var panel := _grid_cells[idx]
			var label := _grid_labels[idx]
			var module_id := _blueprint.get_cell(r, c)
			var def := ChipValidatorScript.get_module(module_id)
			if def == null:
				label.text = ""
				panel.modulate = Color.WHITE
			else:
				label.text = def.short_name
				if _heatmap_enabled and has_modules:
					panel.modulate = _heat_delta_color(heatmap_values[idx], min_heat, max_heat)
				else:
					panel.modulate = Color.WHITE

	var stats := $MarginContainer/VBox/StatsPanel
	stats.text = "Мощность: %.1f\nЭнергия: %.1f Вт\nТепло: %.1f (порог 30.0)\nЭфф. мощность: %.1f" % [
		results.power, results.watt, results.heat, results.effective_power
	]
	if results.overheated:
		stats.text += "\n⚠️ ТРОТТЛИНГ %.0f%%" % (results.throttle_ratio * 100.0)


func _heat_delta_color(value: float, min_val: float, max_val: float) -> Color:
	if min_val == max_val:
		return Color.YELLOW
	var t := clampf((value - min_val) / (max_val - min_val), 0.0, 1.0)
	if t < 0.5:
		var t2 := t * 2.0
		return Color(1.0, 1.0 - t2 * 0.5, 0.0)
	else:
		var t2 := (t - 0.5) * 2.0
		return Color(1.0, 0.5 - t2 * 0.5, 0.0)
