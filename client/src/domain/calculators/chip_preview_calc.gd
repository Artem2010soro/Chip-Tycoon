class_name ChipPreviewCalc
extends RefCounted
## Чистый калькулятор предпросмотра сетки Конструктора чипов (характеристики, связи соседства и тепловая карта °C).

const MODULE_SPECS := {
	"core": {"label": "ЯДРО", "short": "COR", "compute": 1250.0, "mem": 0.0, "watts": 18.0, "heat": 19.0},
	"cache_l1": {"label": "КЭШ L1", "short": "L1", "compute": 320.0, "mem": 45.0, "watts": 5.5, "heat": 5.0},
	"cache_l2": {"label": "КЭШ L2", "short": "L2", "compute": 480.0, "mem": 85.0, "watts": 8.0, "heat": 7.5},
	"mem_ctrl": {"label": "ПАМЯТЬ", "short": "MC", "compute": 180.0, "mem": 160.0, "watts": 9.5, "heat": 8.5},
	"bus": {"label": "ШИНА", "short": "BUS", "compute": 90.0, "mem": 65.0, "watts": 3.0, "heat": 2.2},
	"heatsink": {"label": "ОТВОД", "short": "HS", "compute": 0.0, "mem": 0.0, "watts": 1.0, "heat": -11.5},
}

const CLASS_MULTIPLIERS := {
	"CPU": {"compute": 1.0, "mem": 1.0, "watts": 1.0, "tdp_base": 95.0, "fab_cost": 120000000.0},
	"GPU": {"compute": 2.35, "mem": 2.1, "watts": 1.85, "tdp_base": 185.0, "fab_cost": 340000000.0},
	"TPU": {"compute": 4.80, "mem": 3.4, "watts": 2.60, "tdp_base": 275.0, "fab_cost": 880000000.0},
}


static func evaluate_blueprint(chip_class: String, grid_size: int, cells: Array) -> Dictionary:
	var g_size := clampi(grid_size, 4, 8)
	var cls_cfg: Dictionary = CLASS_MULTIPLIERS.get(chip_class, CLASS_MULTIPLIERS["CPU"])
	var grid_map: Dictionary = {}
	for entry in cells:
		if typeof(entry) == TYPE_DICTIONARY:
			var cx := int(entry.get("x", -1))
			var cy := int(entry.get("y", -1))
			var mod := str(entry.get("module", ""))
			if cx >= 0 and cx < g_size and cy >= 0 and cy < g_size and MODULE_SPECS.has(mod):
				grid_map[_key(cx, cy)] = mod

	var raw_compute := 0.0
	var raw_mem := 40.0
	var power_w := 12.0
	var heat_w := 10.0
	var bonus_links: Array[Dictionary] = []
	var bonus_score_accum := 0.0

	for pos_key in grid_map.keys():
		var parts := str(pos_key).split(":")
		var x := int(parts[0])
		var y := int(parts[1])
		var mod := str(grid_map[pos_key])
		var spec: Dictionary = MODULE_SPECS[mod]

		var cell_compute := float(spec["compute"])
		var cell_mem := float(spec["mem"])
		power_w += float(spec["watts"])
		heat_w += float(spec["heat"])

		# Бонус Контроллера памяти на краю кристалла (+25% пропускной способности)
		if mod == "mem_ctrl" and (x == 0 or y == 0 or x == g_size - 1 or y == g_size - 1):
			cell_mem *= 1.25
			bonus_score_accum += 6.0

		# Проверка ортогонального соседства (право и низ, чтобы не дублировать линии)
		var ortho_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
		for dir in ortho_dirs:
			var nx: int = x + dir.x
			var ny: int = y + dir.y
			var nkey := _key(nx, ny)
			if grid_map.has(nkey):
				var nmod := str(grid_map[nkey])
				var link_kind := _classify_link(mod, nmod)
				if not link_kind.is_empty():
					bonus_links.append({"ax": x, "ay": y, "bx": nx, "by": ny, "kind": link_kind})
					if link_kind == "synergy":
						cell_compute *= 1.18
						bonus_score_accum += 9.0
					elif link_kind == "cooling":
						heat_w -= 3.5
						bonus_score_accum += 4.0
					elif link_kind == "bus":
						cell_compute *= 1.08
						cell_mem += 18.0
						bonus_score_accum += 5.0

		raw_compute += cell_compute
		raw_mem += cell_mem

	var mult_c := float(cls_cfg["compute"])
	var mult_m := float(cls_cfg["mem"])
	var mult_w := float(cls_cfg["watts"])
	power_w = maxf(10.0, power_w * mult_w)
	heat_w = maxf(8.0, heat_w * mult_w)
	var tdp_limit := float(cls_cfg["tdp_base"]) + float(g_size - 4) * 35.0 * mult_w

	var throttle_pct := 0.0
	if heat_w > tdp_limit:
		throttle_pct = clampf(((heat_w - tdp_limit) / maxf(1.0, heat_w)) * 100.0, 0.0, 85.0)

	var final_compute := roundf(raw_compute * mult_c * (1.0 - throttle_pct / 100.0))
	var final_mem := roundf(raw_mem * mult_m)

	# Поклеточная тепловая карта для режима «Тепловизор» (°C)
	var thermal_cells: Dictionary = {}
	var peak_temp := 36.0
	for y in range(g_size):
		for x in range(g_size):
			var k := _key(x, y)
			var cell_temp := 36.0
			if grid_map.has(k):
				var c_spec: Dictionary = MODULE_SPECS[str(grid_map[k])]
				cell_temp += float(c_spec["heat"]) * 1.95 * sqrt(mult_w)
			var all_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
			for n_off in all_dirs:
				var nk := _key(x + n_off.x, y + n_off.y)
				if grid_map.has(nk):
					var n_spec: Dictionary = MODULE_SPECS[str(grid_map[nk])]
					cell_temp += float(n_spec["heat"]) * 0.42
			cell_temp = clampf(cell_temp, 28.0, 112.0)
			thermal_cells[k] = cell_temp
			peak_temp = maxf(peak_temp, cell_temp)

	return {
		"compute_score": final_compute,
		"memory_bw_gbps": final_mem,
		"power_watts": snappedf(power_w, 0.1),
		"heat_output_watts": snappedf(heat_w, 0.1),
		"tdp_limit_watts": snappedf(tdp_limit, 0.1),
		"local_throttling_pct": snappedf(throttle_pct, 0.1),
		"adjacency_bonus_pct": snappedf(minf(bonus_score_accum, 180.0), 0.1),
		"peak_cell_temp_c": snappedf(peak_temp, 0.1),
		"fabrication_cost": float(cls_cfg["fab_cost"]) + float(grid_map.size()) * 14000000.0,
		"links": bonus_links,
		"thermal_map": thermal_cells,
	}


static func _classify_link(a: String, b: String) -> String:
	if (a == "core" and b.begins_with("cache")) or (b == "core" and a.begins_with("cache")):
		return "synergy"
	if a == "heatsink" or b == "heatsink":
		return "cooling"
	if a == "bus" or b == "bus":
		return "bus"
	return ""


static func _key(x: int, y: int) -> String:
	return "%d:%d" % [x, y]
