class_name ChipBlueprint
extends RefCounted
## ChipBlueprint — сетка размещения модулей чипа + тип чипа.
## Расчётные результаты (мощность, Вт, тепло, троттлинг, тепловая карта)
## вычисляются отдельно в ChipValidator и не хранятся здесь как источник истины.

const GRID_SIZE := 4
const CELL_COUNT := GRID_SIZE * GRID_SIZE

var chip_type: String = "CPU"
## grid — одномерный массив из CELL_COUNT элементов, каждый содержит module_id или "".
var grid: Array[String] = []

var results: Dictionary = {}


func _init() -> void:
	grid.resize(CELL_COUNT)
	for i in CELL_COUNT:
		grid[i] = ""


func get_cell(row: int, col: int) -> String:
	return grid[row * GRID_SIZE + col]


func set_cell(row: int, col: int, module_id: String) -> void:
	grid[row * GRID_SIZE + col] = module_id


func clear() -> void:
	for i in CELL_COUNT:
		grid[i] = ""
	results = {}


func to_dict() -> Dictionary:
	return {
		"chip_type": chip_type,
		"grid": grid.duplicate(),
	}


static func from_dict(d: Dictionary) -> ChipBlueprint:
	var bp := ChipBlueprint.new()
	bp.chip_type = str(d.get("chip_type", "CPU"))
	var g: Array = d.get("grid", [])
	for i in mini(CELL_COUNT, g.size()):
		bp.grid[i] = str(g[i])
	return bp
