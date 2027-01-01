class_name ChipCalculator
extends RefCounted
## Инженерный калькулятор микропроцессоров CPU/GPU/TPU: матрица соседства, штрафы изоляции, бонусы Лаборатории и TDP (100% паритет с chip_validator.py).

const ThermalSolverScript = preload("res://src/domain/calculators/thermal_solver.gd")

const MODULE_SPECS := {
	"core": {"label": "ЯДРО", "short": "COR", "compute": 1250.0, "mem": 0.0, "watts": 18.0, "heat": 19.0},
	"cache_l1": {"label": "КЭШ L1", "short": "L1", "compute": 320.0, "mem": 45.0, "watts": 5.5, "heat": 5.0},
	"cache_l2": {"label": "КЭШ L2", "short": "L2", "compute": 480.0, "mem": 85.0, "watts": 8.0, "heat": 7.5},
	"mem_ctrl": {"label": "ПАМЯТЬ", "short": "MC", "compute": 180.0, "mem": 160.0, "watts": 9.5, "heat": 8.5},
	"bus": {"label": "ШИНА", "short": "BUS", "compute": 90.0, "mem": 65.0, "watts": 3.0, "heat": 2.2},
	"heatsink": {"label": "ОТВОД", "short": "HS", "compute": 0.0, "mem": 0.0, "watts": 1.0, "heat": -11.5},
}

const CLASS_MULTIPLIERS := {
	"CPU": {"compute": 1.00, "mem": 1.00, "watts": 1.00, "tdp_base": 95.0, "fab_cost": 120000000.0},
	"GPU": {"compute": 2.35, "mem": 2.10, "watts": 1.85, "tdp_base": 185.0, "fab_cost": 340000000.0},
	"TPU": {"compute": 4.80, "mem": 3.40, "watts": 2.60, "tdp_base": 275.0, "fab_cost": 880000000.0},
}


static func evaluate(chip_class: String, grid_size: int, cells: Array, lab_bonuses: Dictionary = {}) -> Dictionary:
	var g_size := clampi(grid_size, 4, 10)
	var cls_key := chip_class if CLASS_MULTIPLIERS.has(chip_class) else "CPU"
	var cls_cfg: Dictionary = CLASS_MULTIPLIERS[cls_key]

	var core_eff_mult := 1.0 + 0.05 * float(int(lab_bonuses.get("core_eff_lvl", 0)))
	var cache_syn_extra := 0.03 * float(int(lab_bonuses.get("cache_syn_lvl", 0)))
	var undervolt_mult := maxf(0.50, 1.0 - 0.02 * float(int(lab_bonuses.get("undervolt_lvl", 0))))
	var package_tdp_mult := 1.0 + 0.03 * float(int(lab_bonuses.get("package_tdp_lvl", 0)))
	var bus_bw_mult := 1.0 + 0.04 * float(int(lab_bonuses.get("bus_bw_lvl", 0)))

	var grid_map: Dictionary = {}
	var has_bus_on_die := false
	var active_non_hs := 0
	for entry in cells:
		if typeof(entry) == TYPE_DICTIONARY:
			var cx := int(entry.get("x", -1))
			var cy := int(entry.get("y", -1))
			var mod := str(entry.get("module", ""))
			if cx >= 0 and cx < g_size and cy >= 0 and cy < g_size and MODULE_SPECS.has(mod):
				grid_map["%d:%d" % [cx, cy]] = mod

	for pos_key in grid_map.keys():
		var m := str(grid_map[pos_key])
		if m == "bus":
			has_bus_on_die = true
		if m != "heatsink":
			active_non_hs += 1

	var base_compute_sum := 0.0
	var adj_compute_sum := 0.0
	var raw_mem := 40.0
	var raw_watts := 12.0
	var isolated_blocks := 0
	var links: Array[Dictionary] = []

	var all_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var link_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]

	for y in range(g_size):
		for x in range(g_size):
			var pkey := "%d:%d" % [x, y]
			if not grid_map.has(pkey):
				continue
			var mod := str(grid_map[pkey])
			var spec: Dictionary = MODULE_SPECS[mod]

			var base_c := float(spec["compute"]) * (core_eff_mult if mod == "core" else 1.0)
			var cell_c := base_c
			var cell_m := float(spec["mem"]) * bus_bw_mult
			raw_watts += float(spec["watts"])
			base_compute_sum += base_c

			# Краевой бонус (+30%) и внутренний штраф (-15%) Контроллера памяти
			if mod == "mem_ctrl":
				var on_edge := (x == 0 or y == 0 or x == g_size - 1 or y == g_size - 1)
				cell_m *= 1.30 if on_edge else 0.85

			var non_hs_neighbors := 0
			var l1_contacts := 0
			var l2_contacts := 0
			var core_contacts := 0
			var bus_contacts := 0

			for d in all_dirs:
				var nkey := "%d:%d" % [x + d.x, y + d.y]
				if not grid_map.has(nkey):
					continue
				var nmod := str(grid_map[nkey])
				if nmod != "heatsink":
					non_hs_neighbors += 1
				if nmod == "cache_l1":
					l1_contacts += 1
				elif nmod == "cache_l2":
					l2_contacts += 1
				elif nmod == "core":
					core_contacts += 1
				elif nmod == "bus":
					bus_contacts += 1

			if mod == "core":
				var l1_bonus := float(mini(3, l1_contacts)) * (0.22 + cache_syn_extra)
				var l2_bonus := float(mini(3, l2_contacts)) * (0.14 + cache_syn_extra * 0.6666667)
				var cluster_bonus := float(mini(2, core_contacts)) * 0.05
				raw_watts += float(core_contacts) * 1.0
				cell_c *= (1.0 + l1_bonus + l2_bonus + cluster_bonus)

			if bus_contacts > 0 and mod != "heatsink":
				cell_c *= (1.0 + 0.08 * float(mini(2, bus_contacts)))
				cell_m += 20.0 * float(mini(2, bus_contacts)) * bus_bw_mult

			# Штраф изоляции для одиночного активного блока без соседей (-35%)
			if mod != "heatsink" and active_non_hs > 1 and non_hs_neighbors == 0:
				cell_c *= 0.65
				cell_m *= 0.65
				isolated_blocks += 1

			# Визуальные линии связей (вправо и вниз без дублей)
			for ld in link_dirs:
				var nx: int = x + ld.x
				var ny: int = y + ld.y
				var lkey := "%d:%d" % [nx, ny]
				if grid_map.has(lkey):
					var kind := _classify_link(mod, str(grid_map[lkey]))
					if not kind.is_empty():
						links.append({"ax": x, "ay": y, "bx": nx, "by": ny, "kind": kind})

			adj_compute_sum += cell_c
			raw_mem += cell_m

	# Штраф отсутствия шины данных на крупном кристалле (>= 4 активных блоков без BUS)
	var bus_factor := 0.88 if (active_non_hs >= 4 and not has_bus_on_die) else 1.0
	var mult_c := float(cls_cfg["compute"])
	var mult_m := float(cls_cfg["mem"])
	var mult_w := float(cls_cfg["watts"])

	var power_watts := _round1(maxf(10.0, raw_watts * mult_w * undervolt_mult))
	var thermal := ThermalSolverScript.solve_thermal(
		g_size,
		grid_map,
		MODULE_SPECS,
		mult_w,
		float(cls_cfg["tdp_base"]),
		undervolt_mult,
		package_tdp_mult
	)
	var throttle_pct := float(thermal["local_throttling_pct"])
	var pre_throttle_compute := adj_compute_sum * mult_c * bus_factor
	var final_compute := _round1(pre_throttle_compute * (1.0 - throttle_pct / 100.0))
	var final_mem := _round1(raw_mem * mult_m)

	var adj_bonus_pct := 0.0
	if base_compute_sum > 0.0:
		adj_bonus_pct = _round1(((adj_compute_sum * bus_factor - base_compute_sum) / base_compute_sum) * 100.0)

	var fab_cost := float(cls_cfg["fab_cost"]) + float(grid_map.size()) * 14000000.0

	return {
		"compute_score": final_compute,
		"memory_bw_gbps": final_mem,
		"power_watts": power_watts,
		"heat_output_watts": float(thermal["heat_output_watts"]),
		"tdp_limit_watts": float(thermal["tdp_limit_watts"]),
		"local_throttling_pct": throttle_pct,
		"adjacency_bonus_pct": adj_bonus_pct,
		"peak_cell_temp_c": float(thermal["peak_cell_temp_c"]),
		"isolated_blocks": isolated_blocks,
		"has_bus": has_bus_on_die,
		"fabrication_cost": fab_cost,
		"links": links,
		"thermal_map": thermal["thermal_map"],
	}


static func _classify_link(a: String, b: String) -> String:
	if (a == "core" and b.begins_with("cache")) or (b == "core" and a.begins_with("cache")):
		return "synergy"
	if a == "heatsink" or b == "heatsink":
		return "cooling"
	if a == "bus" or b == "bus":
		return "bus"
	if a == "core" and b == "core":
		return "cluster"
	return ""


static func _round1(val: float) -> float:
	return floor(val * 10.0 + 0.5) / 10.0
