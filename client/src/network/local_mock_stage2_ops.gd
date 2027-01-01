class_name LocalMockStage2Ops
extends RefCounted
## Обработчики оборудования, Рынка, симуляции ЦОД и AFK-дохода для LocalMockGateway (Этап 3, <= 400 строк).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const ChipCalculatorScript = preload("res://src/domain/calculators/chip_calculator.gd")
const MarketCurveScript = preload("res://src/domain/calculators/market_curve.gd")
const DatacenterCalcScript = preload("res://src/domain/calculators/datacenter_calculator.gd")
const LabProgressionScript = preload("res://src/domain/calculators/lab_progression_calc.gd")
const ClanCalculatorScript = preload("res://src/domain/calculators/clan_calculator.gd")

const AFK_MODAL_THRESHOLD_SEC := 120


## Полный пересчёт Рынка (24ч устаревание + тренд 14д) и Дата-центра (боттлнек CPU, системный троттлинг, свет и банкротство).
static func recompute_full_simulation(state: Dictionary, now_utc: int) -> void:
	var market: Dictionary = state["market"]
	var trend: Dictionary = market.get("trend", {})
	if trend.is_empty() or now_utc >= int(trend.get("rotates_at_utc", 0)):
		trend = MarketCurveScript.current_trend_for_utc(now_utc)
		market["trend"] = trend

	var market_sum := 0.0
	for mslot in market.get("slots", []):
		MarketCurveScript.evaluate_slot_listing(mslot, trend, now_utc)
		market_sum += float(mslot.get("income_per_min", 0.0))
	var clan_share := ClanCalculatorScript.player_clan_income_per_min(state.get("clan", {}), str(state["profile"].get("player_id", "")))
	market_sum += clan_share

	var dc: Dictionary = state["datacenter"]
	var eco: Dictionary = state["economy"]
	var tariff_lvl := 0
	for upg in dc.get("upgrades", []):
		if str(upg.get("upgrade_id", "")) == "upg_psu_tariff":
			tariff_lvl = int(upg.get("level", 0))
	var tariff_mult := maxf(0.45, 1.0 - float(tariff_lvl) * 0.025)

	var hall := DatacenterCalcScript.evaluate_hall(
		dc,
		eco.get("allocation", {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15}),
		float(eco.get("power_limit_kw", 6.7)),
		float(eco.get("throttle_temp_c", 83.0)),
		market_sum,
		float(state["currencies"].get("money", 0.0)),
		tariff_mult
	)

	dc["memory_bw_gbps"] = float(hall["memory_bw_gbps"])
	dc["cpu_bottleneck_pct"] = float(hall["cpu_bottleneck_pct"])
	dc["system_throttling_pct"] = float(hall["system_throttling_pct"])
	dc["cooling_used_kw"] = float(hall["cooling_used_kw"])

	eco["power_used_kw"] = float(hall["power_used_kw"])
	eco["hall_temp_c"] = float(hall["hall_temp_c"])
	eco["gross_income_per_min"] = float(hall["gross_income_per_min"])
	eco["electricity_cost_per_min"] = float(hall["electricity_cost_per_min"])
	eco["net_income_per_min"] = float(hall["net_income_per_min"])
	eco["power_saving_active"] = bool(hall["power_saving_active"])

	state["profile"]["datacenter_power"] = float(hall["effective_dc_power"])
	state["profile"]["stats"]["datacenter_power"] = float(hall["effective_dc_power"])
	state["pvp"]["attack_power"] = float(hall["attack_power"])
	state["pvp"]["attacker_vectors"] = hall["combat_vectors"]


static func tick_idle_and_afk(state: Dictionary, now_utc: int, is_bootstrap: bool) -> float:
	recompute_full_simulation(state, now_utc)
	var eco: Dictionary = state["economy"]
	var last_claim := int(eco.get("last_claim_utc", now_utc))
	var elapsed := clampi(now_utc - last_claim, 0, 86400)
	eco["last_claim_utc"] = now_utc
	if elapsed <= 0:
		return 0.0

	var boost_left := maxi(0, int(eco.get("boost_seconds_left", 0)) - elapsed)
	eco["boost_seconds_left"] = boost_left
	if boost_left == 0:
		eco["boost_multiplier"] = 1.0

	var mult := float(eco.get("boost_multiplier", 1.0))
	var minutes := float(elapsed) / 60.0
	var gross_total := float(eco.get("gross_income_per_min", 0.0)) * mult * minutes
	var elec_total := float(eco.get("electricity_cost_per_min", 0.0)) * minutes
	var net_delta := gross_total - elec_total

	# При возвращении после паузы >= 2 мин формируем окно AFK-отчёта (с опцией ×2 за рекламу)
	if is_bootstrap and elapsed >= AFK_MODAL_THRESHOLD_SEC and net_delta > 0.0:
		state["pending_afk_report"] = {
			"elapsed_sec": elapsed,
			"gross_earned": roundf(gross_total),
			"electricity_paid": roundf(elec_total),
			"net_earned": roundf(net_delta),
			"power_saving_triggered": bool(eco.get("power_saving_active", false)),
		}
		return 0.0

	var cur_money := float(state["currencies"].get("money", 0.0))
	var new_money := cur_money + net_delta
	if new_money < 0.0:
		new_money = 0.0
		eco["power_saving_active"] = true
	state["currencies"]["money"] = new_money

	if net_delta > 0.0:
		var stats: Dictionary = state["profile"].get("stats", {})
		stats["total_money_earned"] = float(stats.get("total_money_earned", 0.0)) + net_delta
	state["profile"]["stats"]["playtime_seconds"] = int(state["profile"]["stats"].get("playtime_seconds", 0)) + mini(elapsed, 60)
	recompute_full_simulation(state, now_utc)
	return maxf(0.0, net_delta)


static func claim_afk_income(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var report: Dictionary = state.get("pending_afk_report", {})
	var base_net := float(report.get("net_earned", 0.0))
	if base_net <= 0.0:
		return ApiEnvelopeScript.make_error(req_id, "NO_AFK_PENDING", "Нет неполученной оффлайн-прибыли.")

	var double_ad := bool(payload.get("double_via_ad", false))
	var payout := base_net * (2.0 if double_ad else 1.0)
	state["currencies"]["money"] = float(state["currencies"]["money"]) + payout
	state["profile"]["stats"]["total_money_earned"] = float(state["profile"]["stats"].get("total_money_earned", 0.0)) + payout
	state["pending_afk_report"] = {}

	return ApiEnvelopeScript.make_success(req_id, {
		"claimed_money": payout,
		"pending_afk_report": {},
		"currencies": state["currencies"].duplicate(true),
		"profile": state["profile"].duplicate(true),
	})


static func update_dc_allocation(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var now_utc := int(Time.get_unix_time_from_system())
	var dc: Dictionary = state["datacenter"]
	if now_utc < int(dc.get("allocation_cooldown_until_utc", 0)):
		return ApiEnvelopeScript.make_error(req_id, "ALLOCATION_COOLDOWN", "Смена режима ЦОД на перезарядке.")

	var farm := clampi(int(payload.get("farm_pct", 65)), 0, 100)
	var fw := clampi(int(payload.get("firewall_pct", 20)), 0, 100 - farm)
	var atk := 100 - farm - fw
	state["economy"]["allocation"] = {"farm_pct": farm, "firewall_pct": fw, "attack_pct": atk}
	dc["allocation_cooldown_until_utc"] = now_utc + 25
	recompute_full_simulation(state, now_utc)

	return ApiEnvelopeScript.make_success(req_id, {
		"datacenter": dc.duplicate(true),
		"economy": state["economy"].duplicate(true),
		"profile": state["profile"].duplicate(true),
		"pvp": state["pvp"].duplicate(true),
	})


static func upgrade_dc_infra(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var upg_id := str(payload.get("upgrade_id", ""))
	var dc: Dictionary = state["datacenter"]
	var currencies: Dictionary = state["currencies"]
	var now_utc := int(Time.get_unix_time_from_system())

	for upg in dc.get("upgrades", []):
		if str(upg.get("upgrade_id", "")) == upg_id:
			var lvl := int(upg.get("level", 0))
			var max_lvl := int(upg.get("max_level", 1))
			if lvl >= max_lvl:
				return ApiEnvelopeScript.make_error(req_id, "MAX_LEVEL", "Достигнут максимальный уровень.")
			var cost := float(upg.get("cost_money", 0.0))
			if float(currencies["money"]) < cost:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Недостаточно средств.")

			currencies["money"] = float(currencies["money"]) - cost
			upg["level"] = lvl + 1
			upg["cost_money"] = roundf(cost * 1.32)
			match upg_id:
				"upg_psu_grid":
					state["economy"]["power_limit_kw"] = snappedf(float(state["economy"]["power_limit_kw"]) + 1.5, 0.1)
					upg["current_label"] = "%.1f kW" % float(state["economy"]["power_limit_kw"])
					upg["next_label"] = "%.1f kW" % (float(state["economy"]["power_limit_kw"]) + 1.5)
				"upg_psu_tariff":
					var disc := mini(55, (lvl + 1) * 3)
					upg["current_label"] = "-%d%% СВЕТ" % disc
					upg["next_label"] = "-%d%% СВЕТ" % mini(55, (lvl + 2) * 3)
				"upg_cool_chiller":
					dc["cooling_limit_kw"] = snappedf(float(dc["cooling_limit_kw"]) + 1.5, 0.1)
					upg["current_label"] = "%.1f kW" % float(dc["cooling_limit_kw"])
					upg["next_label"] = "%.1f kW" % (float(dc["cooling_limit_kw"]) + 1.5)
				"upg_cool_airflow":
					state["economy"]["throttle_temp_c"] = float(state["economy"]["throttle_temp_c"]) + 2.0
					upg["current_label"] = "ПОРОГ %d°C" % int(state["economy"]["throttle_temp_c"])
					upg["next_label"] = "ПОРОГ %d°C" % int(float(state["economy"]["throttle_temp_c"]) + 2.0)
				"upg_rack_expand":
					_unlock_next_rack_slot(dc)
				"upg_bus_clock":
					dc["cpu_control_ghz"] = snappedf(float(dc.get("cpu_control_ghz", 3.07)) + 0.15, 0.01)
					upg["current_label"] = "%.2f GHz" % float(dc["cpu_control_ghz"])
					upg["next_label"] = "%.2f GHz" % (float(dc["cpu_control_ghz"]) + 0.15)

			recompute_full_simulation(state, now_utc)
			return ApiEnvelopeScript.make_success(req_id, {
				"datacenter": dc.duplicate(true),
				"economy": state["economy"].duplicate(true),
				"currencies": currencies.duplicate(true),
				"profile": state["profile"].duplicate(true),
				"pvp": state["pvp"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "UPGRADE_NOT_FOUND", "Улучшение не найдено.")


static func mount_dc_chip(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var chip_id := str(payload.get("chip_id", ""))
	var rack_id := str(payload.get("rack_id", ""))
	var slot_idx := int(payload.get("slot_index", -1))
	var inv: Array = state["chip_inventory"]
	var chip_idx := -1
	for i in range(inv.size()):
		if str(inv[i].get("chip_id", "")) == chip_id:
			chip_idx = i
			break
	if chip_idx < 0:
		return ApiEnvelopeScript.make_error(req_id, "CHIP_NOT_FOUND", "Чип не найден на складе.")

	var chip: Dictionary = inv[chip_idx]
	var dc: Dictionary = state["datacenter"]
	for rack in dc.get("racks", []):
		if not bool(rack.get("unlocked", false)):
			continue
		if not rack_id.is_empty() and str(rack.get("rack_id", "")) != rack_id:
			continue
		for slot in rack.get("slots", []):
			var matches := (slot_idx < 0 and str(slot.get("chip_id", "")).is_empty()) or int(slot.get("slot_index", -1)) == slot_idx
			if bool(slot.get("unlocked", false)) and matches:
				slot["chip_id"] = str(chip["chip_id"])
				slot["chip_class"] = str(chip["chip_class"])
				slot["model_name"] = str(chip["model_name"])
				slot["compute_score"] = float(chip["compute_score"])
				slot["power_watts"] = float(chip["power_watts"])
				inv.remove_at(chip_idx)
				recompute_full_simulation(state, int(Time.get_unix_time_from_system()))
				return ApiEnvelopeScript.make_success(req_id, {
					"datacenter": dc.duplicate(true),
					"chip_inventory": inv.duplicate(true),
					"profile": state["profile"].duplicate(true),
					"economy": state["economy"].duplicate(true),
					"pvp": state["pvp"].duplicate(true),
				})
	return ApiEnvelopeScript.make_error(req_id, "NO_FREE_RACK_SLOT", "Нет свободного открытого слота в стойках ЦОД.")


static func fabricate_chip(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var bp: Dictionary = payload.get("blueprint", {})
	var target := str(payload.get("target", "datacenter"))
	var chip_class := str(bp.get("chip_class", "CPU"))
	var unlocked_cls: Array = state["chip_designer"].get("unlocked_classes", ["CPU"])
	if not unlocked_cls.has(chip_class):
		return ApiEnvelopeScript.make_error(req_id, "CLASS_LOCKED", "Сначала изучите архитектуру %s в Лаборатории." % chip_class)

	var max_g := int(state["chip_designer"].get("max_unlocked_grid", 5))
	var grid_size := mini(max_g, maxi(4, int(bp.get("grid_size", 4))))
	var cells: Array = bp.get("cells", [])
	if cells.is_empty():
		return ApiEnvelopeScript.make_error(req_id, "EMPTY_BLUEPRINT", "Разместите хотя бы один модуль на подложке.")

	var model_name := str(bp.get("model_name", "CHIP-X1")).strip_edges()
	if model_name.length() < 2:
		model_name = chip_class + "-X1"

	var bonuses := LabProgressionScript.extract_bonuses(state["laboratory"])
	var eval := ChipCalculatorScript.evaluate(chip_class, grid_size, cells, bonuses)
	var cost := float(eval["fabrication_cost"])
	var currencies: Dictionary = state["currencies"]
	if float(currencies["money"]) < cost:
		return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Недостаточно средств на выпуск партии.")

	var now_utc := int(Time.get_unix_time_from_system())
	var new_chip := {
		"chip_id": "chip_%s_%d" % [chip_class.to_lower(), now_utc % 100000 + randi() % 900],
		"signature": "sig_%s" % req_id.substr(0, 8),
		"chip_class": chip_class,
		"model_name": model_name,
		"tech_node": str(state["profile"].get("tech_node_label", "7NM")),
		"grid_size": grid_size,
		"compute_score": float(eval["compute_score"]),
		"memory_bw_gbps": float(eval["memory_bw_gbps"]),
		"power_watts": float(eval["power_watts"]),
		"heat_output_watts": float(eval["heat_output_watts"]),
		"tdp_limit_watts": float(eval["tdp_limit_watts"]),
		"local_throttling_pct": float(eval["local_throttling_pct"]),
		"created_utc": now_utc,
	}

	if target == "market":
		var placed := false
		for mslot in state["market"].get("slots", []):
			if bool(mslot.get("unlocked", false)) and str(mslot.get("chip_id", "")).is_empty():
				_place_in_market_slot(mslot, new_chip, now_utc)
				placed = true
				break
		if not placed:
			return ApiEnvelopeScript.make_error(req_id, "NO_MARKET_SLOTS", "Все слоты Рынка заняты — снимите старый чип или соберите на склад ЦОД.")
	else:
		state["chip_inventory"].append(new_chip)

	currencies["money"] = float(currencies["money"]) - cost
	state["chip_designer"]["draft_name"] = model_name
	state["chip_designer"]["draft_cells"] = cells.duplicate(true)
	state["chip_designer"]["selected_class"] = chip_class
	state["profile"]["best_chip_score"] = maxf(float(state["profile"]["best_chip_score"]), float(new_chip["compute_score"]))
	state["profile"]["stats"]["best_chip_score"] = state["profile"]["best_chip_score"]
	state["profile"]["stats"]["chips_released"] = int(state["profile"]["stats"]["chips_released"]) + 1
	if bool(state.get("clan", {}).get("in_clan", false)):
		ClanCalculatorScript.sync_player_best_chip(state["clan"], str(state["profile"].get("nickname", "Asortini")), chip_class, model_name, float(new_chip["compute_score"]))
	recompute_full_simulation(state, now_utc)

	return ApiEnvelopeScript.make_success(req_id, {
		"chip": new_chip,
		"chip_inventory": state["chip_inventory"].duplicate(true),
		"chip_designer": state["chip_designer"].duplicate(true),
		"market": state["market"].duplicate(true),
		"currencies": currencies.duplicate(true),
		"profile": state["profile"].duplicate(true),
		"economy": state["economy"].duplicate(true),
	})


static func list_market_chip(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var slot_idx := int(payload.get("slot_index", 1))
	var chip_id := str(payload.get("chip_id", ""))
	var inv: Array = state["chip_inventory"]
	var c_idx := -1
	for i in range(inv.size()):
		if str(inv[i].get("chip_id", "")) == chip_id:
			c_idx = i
			break
	if c_idx < 0:
		return ApiEnvelopeScript.make_error(req_id, "CHIP_NOT_FOUND", "Выберите чип со склада.")

	var now_utc := int(Time.get_unix_time_from_system())
	for mslot in state["market"].get("slots", []):
		if int(mslot.get("slot_index", 0)) == slot_idx and bool(mslot.get("unlocked", false)):
			if not str(mslot.get("chip_id", "")).is_empty():
				return ApiEnvelopeScript.make_error(req_id, "SLOT_BUSY", "Сначала снимите текущий чип с продажи.")
			var chip: Dictionary = inv[c_idx]
			inv.remove_at(c_idx)
			_place_in_market_slot(mslot, chip, now_utc)
			recompute_full_simulation(state, now_utc)
			return ApiEnvelopeScript.make_success(req_id, {
				"market": state["market"].duplicate(true),
				"chip_inventory": inv.duplicate(true),
				"economy": state["economy"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_LOCKED", "Слот Рынка закрыт.")


static func unlist_market_slot(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var slot_idx := int(payload.get("slot_index", 1))
	var now_utc := int(Time.get_unix_time_from_system())
	for mslot in state["market"].get("slots", []):
		if int(mslot.get("slot_index", 0)) == slot_idx and not str(mslot.get("chip_id", "")).is_empty():
			mslot["chip_id"] = ""
			mslot["chip_class"] = ""
			mslot["model_name"] = ""
			mslot["compute_score"] = 0.0
			mslot["income_per_min"] = 0.0
			recompute_full_simulation(state, now_utc)
			return ApiEnvelopeScript.make_success(req_id, {
				"market": state["market"].duplicate(true),
				"economy": state["economy"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_EMPTY", "Слот уже свободен.")


static func _place_in_market_slot(mslot: Dictionary, chip: Dictionary, now_utc: int) -> void:
	mslot["chip_id"] = str(chip["chip_id"])
	mslot["chip_class"] = str(chip["chip_class"])
	mslot["model_name"] = str(chip["model_name"])
	mslot["compute_score"] = float(chip["compute_score"])
	mslot["power_watts"] = float(chip["power_watts"])
	mslot["listed_at_utc"] = now_utc


static func _unlock_next_rack_slot(dc: Dictionary) -> void:
	for rack in dc.get("racks", []):
		if not bool(rack.get("unlocked", false)):
			rack["unlocked"] = true
			for slot in rack.get("slots", []):
				if int(slot.get("slot_index", 0)) <= 1:
					slot["unlocked"] = true
			return
		for slot in rack.get("slots", []):
			if not bool(slot.get("unlocked", false)):
				slot["unlocked"] = true
				return
