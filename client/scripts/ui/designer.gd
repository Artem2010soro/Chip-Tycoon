extends Control
## Конструктор чипов (M2): сетка 4×4, палитра модулей, тепловизор,
## панель характеристик и сохранение чертежа в GameState.
##
## Установка компонентов: зажать ЛКМ и провести по ячейкам (drag-select).
## Тепловизор: цвет ячейки вычисляется по дельте температуры —
## самая холодная → жёлтый, самая горячая → красный.

const GRID_SIZE := 4
const ChipBlueprintScript = preload("res://scripts/models/chip_blueprint.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")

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
	_build_grid()
	_build_palette()
	$MarginContainer/VBox/TopBar/BackBtn.pressed.connect(SceneManager.back)
	$MarginContainer/VBox/BottomBar/SaveBtn.pressed.connect(_on_save)
	$MarginContainer/VBox/TopBar/HeatmapBtn.toggled.connect(_on_heatmap_toggled)
	_select_module("core_v1")
	_refresh()


func _build_grid() -> void:
	var grid := $MarginContainer/VBox/GridContainer
	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var panel := Panel.new()
			panel.name = "Cell_%d_%d" % [r, c]
			panel.custom_minimum_size = Vector2(140, 140)
			panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
			panel.mouse_filter = Control.MOUSE_FILTER_STOP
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
		btn.custom_minimum_size = Vector2(190, 110)
		btn.toggle_mode = true
		btn.set_meta("module_id", def.id)
		btn.pressed.connect(_on_palette_pressed.bind(def.id))
		palette.add_child(btn)
		_palette_buttons.append(btn)


func _on_cell_gui_input(event: InputEvent, row: int, col: int) -> void:
	if _selected_module.is_empty():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				# Начало drag — сразу заполняем начальную ячейку
				_is_dragging = true
				_apply_cell(row, col)
			else:
				# Конец drag
				_is_dragging = false


func _on_cell_mouse_entered(row: int, col: int) -> void:
	# При зажатой ЛКМ курсор «заходит» в соседние ячейки — продолжаем заполнение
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
	_blueprint.results = ChipValidatorScript.recalculate(_blueprint)
	var id := new_id()
	GameState.profile.saved_blueprints[id] = _blueprint
	EventBus.chip_saved.emit(id)
	$MarginContainer/VBox/StatusLabel.text = "✅ Чертеж сохранён"


func new_id() -> String:
	return "bp_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]


func _refresh() -> void:
	var results := ChipValidatorScript.recalculate(_blueprint)
	_blueprint.results = results

	# Тепловая карта для дельта-расчёта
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

	# Обновляем ячейки сетки: текст модуля и цвет.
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

	# Панель характеристик.
	var stats := $MarginContainer/VBox/StatsPanel
	stats.text = "Мощность: %.1f\nЭнергия: %.1f Вт\nТепло: %.1f (порог 30.0)\nЭфф. мощность: %.1f" % [
		results.power, results.watt, results.heat, results.effective_power
	]
	if results.overheated:
		stats.text += "\n⚠️ ТРОТТЛИНГ %.0f%%" % (results.throttle_ratio * 100.0)


func _heat_delta_color(value: float, min_val: float, max_val: float) -> Color:
	## Цвет от дельты температуры:
	## - самая холодная ячейка → жёлтый (Color.YELLOW)
	## - самая горячая → красный (Color.RED)
	## - промежуточные → линейная интерполяция
	if min_val == max_val:
		# Все ячейки с одинаковой температурой
		return Color.YELLOW
	var t := clampf((value - min_val) / (max_val - min_val), 0.0, 1.0)
	# Жёлтый (1, 1, 0) → Оранжевый (1, 0.5, 0) → Красный (1, 0, 0)
	if t < 0.5:
		var t2 := t * 2.0  # 0..1 -> жёлтый -> оранжевый
		return Color(1.0, 1.0 - t2 * 0.5, 0.0)
	else:
		var t2 := (t - 0.5) * 2.0  # 0..1 -> оранжевый -> красный
		return Color(1.0, 0.5 - t2 * 0.5, 0.0)
