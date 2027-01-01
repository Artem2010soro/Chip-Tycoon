class_name ThermalSolver
extends RefCounted
## Тепловая модель сетки кристалла и расчёт локального троттлинга при превышении TDP корпуса (100% паритет с chip_validator.py).

const AMBIENT_TEMP_C := 34.0
const EMPTY_CELL_COOLING_W := 1.2
const CORE_HEATSINK_CONTACT_W := 3.0


static func solve_thermal(
	grid_size: int,
	grid_map: Dictionary,
	module_specs: Dictionary,
	class_watts_mult: float,
	tdp_base_watts: float,
	undervolt_mult: float,
	package_tdp_mult: float
) -> Dictionary:
	var total_cells := grid_size * grid_size
	var occupied_count := grid_map.size()
	var empty_cells := maxi(0, total_cells - occupied_count)

	var raw_heat := 10.0
	var ortho_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var diag_dirs: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

	for pos_key in grid_map.keys():
		var mod := str(grid_map[pos_key])
		var spec: Dictionary = module_specs[mod]
		raw_heat += float(spec["heat"])
		if mod == "core":
			var parts := str(pos_key).split(":")
			var cx := int(parts[0])
			var cy := int(parts[1])
			for d in ortho_dirs:
				var nkey := "%d:%d" % [cx + d.x, cy + d.y]
				if str(grid_map.get(nkey, "")) == "heatsink":
					raw_heat -= CORE_HEATSINK_CONTACT_W

	var passive_cooling := float(empty_cells) * EMPTY_CELL_COOLING_W
	var net_raw_heat := raw_heat - passive_cooling
	var heat_output_w := maxf(6.0, net_raw_heat * class_watts_mult * undervolt_mult)
	var tdp_limit_w := (tdp_base_watts + float(grid_size - 4) * 35.0 * class_watts_mult) * package_tdp_mult

	var throttle_pct := 0.0
	if heat_output_w > tdp_limit_w:
		throttle_pct = minf(85.0, ((heat_output_w - tdp_limit_w) / maxf(1.0, heat_output_w)) * 100.0)

	var sqrt_w := sqrt(class_watts_mult)
	var thermal_map: Dictionary = {}
	var peak_temp := 26.0

	for y in range(grid_size):
		for x in range(grid_size):
			var k := "%d:%d" % [x, y]
			var cell_temp := AMBIENT_TEMP_C
			if grid_map.has(k):
				var c_spec: Dictionary = module_specs[str(grid_map[k])]
				cell_temp += float(c_spec["heat"]) * 1.85 * sqrt_w * undervolt_mult
			else:
				cell_temp -= 1.5

			for d in ortho_dirs:
				var nk := "%d:%d" % [x + d.x, y + d.y]
				if grid_map.has(nk):
					var n_spec: Dictionary = module_specs[str(grid_map[nk])]
					cell_temp += float(n_spec["heat"]) * 0.40 * sqrt_w * undervolt_mult

			for dg in diag_dirs:
				var dk := "%d:%d" % [x + dg.x, y + dg.y]
				if grid_map.has(dk):
					var d_spec: Dictionary = module_specs[str(grid_map[dk])]
					cell_temp += float(d_spec["heat"]) * 0.18 * sqrt_w * undervolt_mult

			var clamped := _round1(clampf(cell_temp, 26.0, 118.0))
			thermal_map[k] = clamped
			if clamped > peak_temp:
				peak_temp = clamped

	return {
		"heat_output_watts": _round1(heat_output_w),
		"tdp_limit_watts": _round1(tdp_limit_w),
		"local_throttling_pct": _round1(throttle_pct),
		"peak_cell_temp_c": _round1(peak_temp),
		"thermal_map": thermal_map,
	}


static func _round1(val: float) -> float:
	return floor(val * 10.0 + 0.5) / 10.0
