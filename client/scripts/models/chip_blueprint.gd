class_name ChipBlueprint
extends RefCounted
## ChipBlueprint — сетка размещения модулей чипа + тип чипа.
## Расчётные результаты (мощность, Вт, тепло, троттлинг, тепловая карта)
## вычисляются отдельно в ChipValidator и не хранятся здесь как источник истины.
##
## При сохранении сюда записывается имя чипа и краткие характеристики
## (макс. мощность, потребление, количество ядер, объём кэша).

const GRID_SIZE := 4
const CELL_COUNT := GRID_SIZE * GRID_SIZE

var chip_type: String = "CPU"
## Имя чипа (обязательное при сохранении).
var chip_name: String = ""

## grid — одномерный массив из CELL_COUNT элементов, каждый содержит module_id или "".
var grid: Array[String] = []

var results: Dictionary = {}

# --- Краткие характеристики чипа (заполняются при сохранении) ---
var max_power: float = 0.0    # эффективная мощность после троттлинга
var watt: float = 0.0         # энергопотребление, Вт
var core_count: int = 0       # количество ядер
var cache_volume: float = 0.0 # суммарный объём кэша (аппроксимация мощностью)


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
		"chip_name": chip_name,
		"grid": grid.duplicate(),
		"max_power": max_power,
		"watt": watt,
		"core_count": core_count,
		"cache_volume": cache_volume,
	}


static func from_dict(d: Dictionary) -> ChipBlueprint:
	var bp := ChipBlueprint.new()
	bp.chip_type = str(d.get("chip_type", "CPU"))
	bp.chip_name = str(d.get("chip_name", ""))
	var g: Array = d.get("grid", [])
	for i in mini(CELL_COUNT, g.size()):
		bp.grid[i] = str(g[i])
	bp.max_power = float(d.get("max_power", 0.0))
	bp.watt = float(d.get("watt", 0.0))
	bp.core_count = int(d.get("core_count", 0))
	bp.cache_volume = float(d.get("cache_volume", 0.0))
	return bp
