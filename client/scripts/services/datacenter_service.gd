class_name DatacenterService
extends RefCounted
## DatacenterService — зеркало серверной логики дата-центра на клиенте.
## Пересчитывает суммарную мощность стоек, боттлнек GPU/TPU от CPU и
## контроллеров памяти, системный троттлинг по лимитам энергосети/охлаждения,
## распределение мощности (Фарм/Защита/Атака) и экономику (доход/электричество).

const CONFIG_PATH := "res://resources/datacenter_config.json"
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")

static var _config: Dictionary = {}


static func load_config() -> void:
	if not _config.is_empty():
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("DatacenterService: не удалось открыть datacenter_config.json")
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data == null or typeof(data) != TYPE_DICTIONARY:
		push_error("DatacenterService: некорректный JSON в datacenter_config.json")
		return
	_config = data


static func cfg(key: String, default: Variant = 0.0) -> Variant:
	load_config()
	return _config.get(key, default)


## Суммирует характеристики установленных чипов с учётом боттлнека ускорителей.
## Возвращает: cpu_power, memctrl_capacity, accel_raw_power, accel_power,
##             total_raw_power, total_watt, total_heat.
static func compute_summary(profile) -> Dictionary:
	ChipValidatorScript.load_module_db()

	var cpu_power := 0.0
	var memctrl_capacity := 0.0
	var accel_raw_power := 0.0
	var cpu_watt := 0.0
	var cpu_heat := 0.0
	var accel_watt := 0.0
	var accel_heat := 0.0

	for slot in profile.installed_chips:
		var chip_id = profile.installed_chips[slot]
		var bp = profile.saved_blueprints.get(chip_id, null)
		if bp == null:
			continue
		var results := ChipValidatorScript.recalculate(bp)
		var power := float(results.get("effective_power", 0.0))
		var watt := float(results.get("watt", 0.0))
		var heat := float(results.get("heat", 0.0))
		var chip_type := str(bp.chip_type)

		if chip_type == "CPU":
			cpu_power += power
			memctrl_capacity += _memctrl_power(bp)
			cpu_watt += watt
			cpu_heat += heat
		else:
			accel_raw_power += power
			accel_watt += watt
			accel_heat += heat

	# Боттлнек: GPU/TPU ограничены суммарной мощностью CPU и пропускной
	# способностью контроллеров памяти установленных CPU.
	var cpu_ratio := float(cfg("bottleneck_cpu_ratio", 1.0))
	var mem_ratio := float(cfg("bottleneck_memctrl_ratio", 2.0))
	var available := minf(cpu_power * cpu_ratio, memctrl_capacity * mem_ratio)
	var accel_power := minf(accel_raw_power, available)

	var accel_scale := 1.0
	if accel_raw_power > 0.0:
		accel_scale = accel_power / accel_raw_power

	var total_watt := cpu_watt + accel_watt * accel_scale
	var total_heat := cpu_heat + accel_heat * accel_scale
	var total_raw_power := cpu_power + accel_power

	return {
		"cpu_power": cpu_power,
		"memctrl_capacity": memctrl_capacity,
		"accel_raw_power": accel_raw_power,
		"accel_power": accel_power,
		"total_raw_power": total_raw_power,
		"total_watt": total_watt,
		"total_heat": total_heat,
	}


## Системный троттлинг: если потребление (Вт) или тепло превышают лимиты
## энергосети/охлаждения, мощность всех чипов пропорционально снижается.
static func system_throttle(profile) -> Dictionary:
	var s := compute_summary(profile)
	var power_limit := float(profile.power_limit)
	var cooling_limit := float(profile.cooling_limit)
	var total_watt := float(s["total_watt"])
	var total_heat := float(s["total_heat"])
	var min_ratio := float(cfg("throttle_min_ratio", 0.3))

	var power_over := total_watt > power_limit
	var cooling_over := total_heat > cooling_limit

	var ratio := 1.0
	if power_over and power_limit > 0.0:
		ratio = minf(ratio, power_limit / total_watt)
	if cooling_over and cooling_limit > 0.0:
		ratio = minf(ratio, cooling_limit / total_heat)
	ratio = clampf(ratio, min_ratio, 1.0)

	return {
		"summary": s,
		"throttle_ratio": ratio,
		"total_power": float(s["total_raw_power"]) * ratio,
		"final_watt": total_watt * ratio,
		"power_over": power_over,
		"cooling_over": cooling_over,
	}


## Нормированное распределение мощности Фарм/Защита/Атака (в процентах).
static func allocation(profile) -> Dictionary:
	var farm := int(profile.allocation_farm)
	var defense := int(profile.allocation_defense)
	var attack := int(profile.allocation_attack)
	var total := farm + defense + attack
	if total <= 0:
		return {"farm": 100.0, "defense": 0.0, "attack": 0.0}
	return {
		"farm": 100.0 * farm / float(total),
		"defense": 100.0 * defense / float(total),
		"attack": 100.0 * attack / float(total),
	}


## Экономика в минуту: валовый доход фарма, расход на электричество, чистая прибыль.
## Возвращает также мощности по направлениям и флаг энергосбережения.
static func economy_per_min(profile) -> Dictionary:
	var t := system_throttle(profile)
	var total_power := float(t["total_power"])
	var final_watt := float(t["final_watt"])
	var alloc := allocation(profile)

	var farm_power := total_power * float(alloc["farm"]) / 100.0
	var defense_power := total_power * float(alloc["defense"]) / 100.0
	var attack_power := total_power * float(alloc["attack"]) / 100.0

	var farm_income := farm_power * float(cfg("farm_income_per_power", 0.15))
	var electricity := final_watt * float(cfg("electricity_cost_per_watt", 0.02))
	var net := farm_income - electricity

	# Защита от банкротства: при нулевом балансе и отрицательной чистой прибыли
	# дата-центр переходит в режим энергосбережения (снижает частоту/потребление).
	var power_saving := false
	if profile.money <= 0 and net < 0.0:
		var ratio := float(cfg("power_saving_ratio", 0.3))
		farm_income *= ratio
		electricity *= ratio
		net = farm_income - electricity
		power_saving = true

	return {
		"farm_power": farm_power,
		"defense_power": defense_power,
		"attack_power": attack_power,
		"farm_income": farm_income,
		"electricity": electricity,
		"net": net,
		"power_saving": power_saving,
	}


## Накопленная чистая прибыль дата-центра (ленивый расчёт, может быть отрицательной).
static func accumulated_income(profile, now: float) -> float:
	load_config()
	var econ := economy_per_min(profile)
	var net := float(econ["net"])
	var elapsed_min := maxf(0.0, (now - profile.last_dc_claim) / 60.0)
	var cap := float(cfg("offline_cap_minutes", 480.0))
	elapsed_min = minf(elapsed_min, cap)
	return net * elapsed_min


## Стоимость следующего апгрейда энергосети/охлаждения.
static func power_upgrade_cost(profile) -> int:
	var base := int(cfg("power_upgrade_cost", 250))
	var growth := float(cfg("upgrade_cost_growth", 1.35))
	return int(round(base * pow(growth, profile.power_level)))


static func cooling_upgrade_cost(profile) -> int:
	var base := int(cfg("cooling_upgrade_cost", 200))
	var growth := float(cfg("upgrade_cost_growth", 1.35))
	return int(round(base * pow(growth, profile.cooling_level)))


static func _memctrl_power(bp) -> float:
	var total := 0.0
	for module_id in bp.grid:
		if str(module_id).is_empty():
			continue
		var def := ChipValidatorScript.get_module(module_id)
		if def != null and def.type == "mem_ctrl":
			total += def.power
	return total
