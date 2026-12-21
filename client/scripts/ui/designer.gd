extends Control
## Конструктор чипов (M2): сетка 4×4, палитра модулей, тепловизор,
## панель характеристик и сохранение чертежа в GameState.

const GRID_SIZE := 4
const ChipBlueprintScript = preload("res://scripts/models/chip_blueprint.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")

var _blueprint: ChipBlueprint
var _selected_module: String = ""
var _heatmap_enabled: bool = false

# Ссылки на ячейки сетки и кнопки палитры (заполняются в _ready).
var _grid_buttons: Array[Button] = []
var _palette_buttons: Array[Button] = []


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
			var btn := Button.new()
			btn.name = "Cell_%d_%d" % [r, c]
			btn.custom_minimum_size = Vector2(72, 72)
			btn.pressed.connect(_on_cell_pressed.bind(r, c))
			grid.add_child(btn)
			_grid_buttons.append(btn)


func _build_palette() -> void:
	var palette := $MarginContainer/VBox/PaletteScroll/Palette
	var modules := ChipValidatorScript.get_all_modules()
	for def in modules:
		var btn := Button.new()
		btn.text = "%s\n%d Вт" % [def.short_name, int(def.watt)]
		btn.custom_minimum_size = Vector2(96, 64)
		btn.toggle_mode = true
		btn.set_meta("module_id", def.id)
		btn.pressed.connect(_on_palette_pressed.bind(def.id))
		palette.add_child(btn)
		_palette_buttons.append(btn)


func _on_cell_pressed(row: int, col: int) -> void:
	if _selected_module.is_empty():
		return
	_blueprint.set_cell(row, col, _selected_module)
	_refresh()


func _on_palette_pressed(module_id: String) -> void:
	_select_module(module_id)


func _select_module(module_id: String) -> void:
	_selected_module = module_id
	for btn in _palette_buttons:
		# Выделяем активную кнопку палитры через метаданные.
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

	# Обновляем ячейки сетки: текст модуля и цвет тепловизора.
	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var idx := r * GRID_SIZE + c
			var btn := _grid_buttons[idx]
			var module_id := _blueprint.get_cell(r, c)
			var def := ChipValidatorScript.get_module(module_id)
			if def == null:
				btn.text = ""
				btn.modulate = Color.WHITE
			else:
				btn.text = def.short_name
				if _heatmap_enabled:
					btn.modulate = _heat_color(results.heatmap[idx])
				else:
					btn.modulate = Color.WHITE

	# Панель характеристик.
	var stats := $MarginContainer/VBox/StatsPanel
	stats.text = "Мощность: %.1f\nЭнергия: %.1f Вт\nТепло: %.1f (порог 30.0)\nЭфф. мощность: %.1f" % [
		results.power, results.watt, results.heat, results.effective_power
	]
	if results.overheated:
		stats.text += "\n⚠️ ТРОТТЛИНГ %.0f%%" % (results.throttle_ratio * 100.0)


func _heat_color(value: float) -> Color:
	# 0 → холодный (синий), 30+ → перегрев (красный).
	var t := clampf(value / 30.0, 0.0, 1.0)
	return Color(t, 0.4 - t * 0.4, 0.8 - t * 0.8)
