class_name ChipValidator
extends RefCounted
## ChipValidator — зеркало серверной валидации чипа на клиенте.
## Пересчитывает производительность, энергопотребление, тепловыделение,
## бонусы соседства, тепловую карту и троттлинг на основе modules.json.

const MODULES_PATH := "res://resources/modules.json"
const GRID_SIZE := 4
const COOLING_THRESHOLD := 30.0
const _DIRS := [[-1, 0], [1, 0], [0, -1], [0, 1]]

static var _module_db: Dictionary = {}


static func load_module_db() -> void:
	if not _module_db.is_empty():
		return
	var file := FileAccess.open(MODULES_PATH, FileAccess.READ)
	if file == null:
		push_error("ChipValidator: не удалось открыть modules.json")
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data == null or typeof(data) != TYPE_DICTIONARY:
		push_error("ChipValidator: некорректный JSON в modules.json")
		return
	_module_db = data.get("modules", {})


static func get_module(module_id: String) -> ModuleDef:
	load_module_db()
	if module_id.is_empty() or not _module_db.has(module_id):
		return null
	return ModuleDef.from_dict(_module_db[module_id])


static func get_all_modules() -> Array[ModuleDef]:
	load_module_db()
	var list: Array[ModuleDef] = []
	for id in _module_db:
		list.append(ModuleDef.from_dict(_module_db[id]))
	return list


## Полный пересчёт чертежа. Возвращает словарь:
##   power, watt, heat, throttle_ratio, effective_power, heatmap, overheated
static func recalculate(bp: ChipBlueprint) -> Dictionary:
	load_module_db()

	var total_power := 0.0
	var total_watt := 0.0
	var total_heat := 0.0
	var heatmap: Array[float] = []
	heatmap.resize(GRID_SIZE * GRID_SIZE)
	for i in GRID_SIZE * GRID_SIZE:
		heatmap[i] = 0.0

	# Базовые характеристики модулей.
	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var def := get_module(bp.get_cell(r, c))
			if def == null:
				continue
			total_power += def.power
			total_watt += def.watt
			total_heat += def.heat
			heatmap[r * GRID_SIZE + c] = def.heat
			# Бонус размещения на краю кристалла (например, контроллер памяти).
			if def.edge_bonus > 0.0 and _is_edge(r, c):
				total_power += def.edge_bonus

	# Бонусы соседства: каждый модуль получает прирост за соседей нужного типа.
	for r in GRID_SIZE:
		for c in GRID_SIZE:
			var def := get_module(bp.get_cell(r, c))
			if def == null or def.adjacency_bonus.is_empty():
				continue
			for dir in _DIRS:
				var nr := r + int(dir[0])
				var nc := c + int(dir[1])
				if not _in_bounds(nr, nc):
					continue
				var n_def := get_module(bp.get_cell(nr, nc))
				if n_def == null:
					continue
				if def.adjacency_bonus.has(n_def.type):
					var bonus: Dictionary = def.adjacency_bonus[n_def.type]
					var b_power := float(bonus.get("power", 0.0))
					var b_watt := float(bonus.get("watt", 0.0))
					var b_heat := float(bonus.get("heat", 0.0))
					total_power += b_power
					total_watt += b_watt
					total_heat += b_heat
					heatmap[r * GRID_SIZE + c] += b_heat

	# Троттлинг при превышении теплового порога корпуса.
	var overheated := total_heat > COOLING_THRESHOLD
	var throttle_ratio := 1.0
	if overheated:
		throttle_ratio = clampf(COOLING_THRESHOLD / total_heat, 0.3, 1.0)
	var effective_power := total_power * throttle_ratio

	return {
		"power": total_power,
		"watt": total_watt,
		"heat": total_heat,
		"throttle_ratio": throttle_ratio,
		"effective_power": effective_power,
		"heatmap": heatmap,
		"overheated": overheated,
	}


static func _is_edge(row: int, col: int) -> bool:
	return row == 0 or row == GRID_SIZE - 1 or col == 0 or col == GRID_SIZE - 1


static func _in_bounds(row: int, col: int) -> bool:
	return row >= 0 and row < GRID_SIZE and col >= 0 and col < GRID_SIZE
