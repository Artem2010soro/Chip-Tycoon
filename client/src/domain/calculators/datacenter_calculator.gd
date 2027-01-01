class_name DatacenterCalculator
extends RefCounted
## Симуляция Дата-центра (US-303): боттлнек CPU -> GPU/TPU, системный троттлинг PSU/охлаждения, счета за свет и защита от банкротства.

const BASE_HALL_OVERHEAD_KW := 0.85
const ELECTRICITY_RATE_PER_KW_MIN := 1750000.0
const FARM_DOLLARS_PER_POWER_MIN := 4900.0
const CPU_ACCEL_DRIVE_RATIO := 2.4


static func evaluate_hall(
	dc: Dictionary,
	allocation: Dictionary,
	power_limit_kw: float,
	throttle_temp_c: float,
	market_income_per_min: float,
	current_money: float,
	tariff_discount_mult: float = 1.0
) -> Dictionary:
	var cpu_compute := 0.0
	var accel_compute := 0.0
	var chips_watts := 0.0
	var cpu_count := 0

	for rack in dc.get("racks", []):
		if not bool(rack.get("unlocked", false)):
			rack["load_pct"] = 0
			continue
		var rack_used := 0
		var rack_open := 0
		for slot in rack.get("slots", []):
			if not bool(slot.get("unlocked", false)):
				continue
			rack_open += 1
			var cid := str(slot.get("chip_id", ""))
			if cid.is_empty():
				continue
			rack_used += 1
			var cls := str(slot.get("chip_class", "CPU"))
			var sc := float(slot.get("compute_score", 0.0))
			var wt := float(slot.get("power_watts", 85.0))
			chips_watts += wt
			if cls == "CPU":
				cpu_compute += sc
				cpu_count += 1
			else:
				accel_compute += sc
		rack["load_pct"] = int(roundf(float(rack_used) * 100.0 / float(maxi(1, rack_open))))

	# 1. Боттлнек CPU -> GPU/TPU (ускорители не работают в полную силу без управляющих CPU и памяти)
	var bus_ghz := maxf(2.0, float(dc.get("cpu_control_ghz", 3.07)))
	var mem_bw := roundf(140.0 + float(cpu_count) * 95.0 * (bus_ghz / 3.0))
	var max_supported_accel := cpu_compute * CPU_ACCEL_DRIVE_RATIO * (bus_ghz / 3.0)
	var accel_eff := 1.0
	if accel_compute > 0.0:
		if cpu_compute <= 0.0:
			accel_eff = 0.15
		elif accel_compute > max_supported_accel:
			accel_eff = clampf(max_supported_accel / accel_compute, 0.15, 1.0)
	var cpu_bottleneck_pct := snappedf((1.0 - accel_eff) * 100.0, 0.1)
	var post_bottleneck_power := cpu_compute + accel_compute * accel_eff

	# 2. Нагрузка энергосети PSU (кВт), теплоотвода и системный троттлинг зала
	var power_used_kw := snappedf(BASE_HALL_OVERHEAD_KW + chips_watts / 1000.0, 0.1)
	var cooling_used_kw := snappedf(power_used_kw * 0.93, 0.1)
	var safe_p_lim := maxf(0.5, power_limit_kw)
	var safe_c_lim := maxf(0.5, float(dc.get("cooling_limit_kw", 6.4)))

	var p_ratio := safe_p_lim / maxf(0.1, power_used_kw)
	var c_ratio := safe_c_lim / maxf(0.1, cooling_used_kw)
	var infra_eff := clampf(minf(1.0, minf(p_ratio, c_ratio)), 0.15, 1.0)
	var system_throttling_pct := snappedf((1.0 - infra_eff) * 100.0, 0.1)

	var hall_temp_c := clampf(44.0 + (cooling_used_kw / safe_c_lim) * (throttle_temp_c - 44.0), 36.0, 108.0)
	var effective_dc_power := roundf(post_bottleneck_power * infra_eff)

	# 3. Процентное распределение мощностей (Фарм $ / Firewall / Атака) и защита от банкротства
	var farm_pct := clampi(int(allocation.get("farm_pct", 65)), 0, 100)
	var fw_pct := clampi(int(allocation.get("firewall_pct", 20)), 0, 100 - farm_pct)
	var atk_pct := 100 - farm_pct - fw_pct

	var dc_farm_income := effective_dc_power * (float(farm_pct) / 100.0) * FARM_DOLLARS_PER_POWER_MIN
	var total_gross := roundf(dc_farm_income + market_income_per_min)
	var elec_bill := roundf(power_used_kw * ELECTRICITY_RATE_PER_KW_MIN * clampf(tariff_discount_mult, 0.4, 1.0))

	var power_saving := false
	var net_income := total_gross - elec_bill
	# Если доход ниже счетов за свет и накоплений игрока не хватает даже на 1 минуту света — включается эко-защита от банкротства
	if net_income < 0.0 and current_money < absf(net_income):
		power_saving = true
		power_used_kw = snappedf(power_used_kw * 0.25, 0.1)
		cooling_used_kw = snappedf(cooling_used_kw * 0.25, 0.1)
		hall_temp_c = maxf(38.0, hall_temp_c - 18.0)
		elec_bill = roundf(elec_bill * 0.25)
		total_gross = roundf(dc_farm_income * 0.25 + market_income_per_min)
		net_income = maxf(0.0, total_gross - elec_bill)

	# 4. Боевые векторы ЦОД для асинхронного PvP
	var atk_scale := 0.35 + 0.65 * (float(atk_pct) / 100.0)
	var fw_scale := 0.35 + 0.65 * (float(fw_pct) / 100.0)
	var vec_compute := roundf(maxf(800.0, effective_dc_power * 0.42 * atk_scale))
	var vec_network := roundf(maxf(700.0, (effective_dc_power * 0.28 + mem_bw * 4.5) * atk_scale))
	var vec_defense := roundf(maxf(750.0, (effective_dc_power * 0.36 + safe_c_lim * 260.0) * fw_scale))

	return {
		"effective_dc_power": effective_dc_power,
		"memory_bw_gbps": mem_bw,
		"cpu_bottleneck_pct": cpu_bottleneck_pct,
		"system_throttling_pct": system_throttling_pct,
		"power_used_kw": power_used_kw,
		"cooling_used_kw": cooling_used_kw,
		"hall_temp_c": snappedf(hall_temp_c, 0.1),
		"gross_income_per_min": total_gross,
		"electricity_cost_per_min": elec_bill,
		"net_income_per_min": net_income,
		"power_saving_active": power_saving,
		"attack_power": roundf(vec_compute + vec_network),
		"combat_vectors": {
			"compute": vec_compute,
			"network": vec_network,
			"defense": vec_defense,
		},
	}
