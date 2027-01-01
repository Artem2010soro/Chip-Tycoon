class_name LocalMockStage2Ops
extends RefCounted
## Обработчики оборудования и рынка для LocalMockGateway (ЦОД, Конструктор чипов, Рынок — <= 400 строк).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const ChipPreviewCalcScript = preload("res://src/domain/calculators/chip_preview_calc.gd")


static func update_dc_allocation(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var now_utc := int(Time.get_unix_time_from_system())
	var dc: Dictionary = state["datacenter"]
	var cd_until := int(dc.get("allocation_cooldown_until_utc", 0))
	if now_utc < cd_until:
		return ApiEnvelopeScript.make_error(req_id, "ALLOCATION_COOLDOWN", "Смена режима ЦОД на перезарядке.")

	var farm := clampi(int(payload.get("farm_pct", 65)), 0, 100)
	var fw := clampi(int(payload.get("firewall_pct", 20)), 0, 100 - farm)
	var atk := 100 - farm - fw
	var alloc := {"farm_pct": farm, "firewall_pct": fw, "attack_pct": atk}

	state["economy"]["allocation"] = alloc
	dc["allocation_cooldown_until_utc"] = now_utc + 25
	var base_gross := 135000000.0 * (float(farm) / 100.0) + 8000000.0
	var elec := float(state["economy"].get("electricity_cost_per_min", 8500000.0))
	state["economy"]["gross_income_per_min"] = roundf(base_gross)
	state["economy"]["power_saving_active"] = (base_gross < elec and float(state["currencies"].get("money", 0.0)) < elec)
	state["economy"]["net_income_per_min"] = maxf(0.0, roundf(base_gross - elec))
	state["pvp"]["attack_power"] = roundf(8000.0 + 18000.0 * (float(atk) / 100.0))

	return ApiEnvelopeScript.make_success(req_id, {
		"datacenter": dc.duplicate(true),
		"economy": state["economy"].duplicate(true),
		"pvp": state["pvp"].duplicate(true),
	})


static func upgrade_dc_infra(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var upg_id := str(payload.get("upgrade_id", ""))
	var dc: Dictionary = state["datacenter"]
	var currencies: Dictionary = state["currencies"]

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
			var cat := str(upg.get("category", "rack"))
			if cat == "psu":
				state["economy"]["power_limit_kw"] = snappedf(float(state["economy"]["power_limit_kw"]) + 1.5, 0.1)
				upg["current_label"] = "%.1f kW" % float(state["economy"]["power_limit_kw"])
				upg["next_label"] = "%.1f kW" % (float(state["economy"]["power_limit_kw"]) + 1.5)
			elif cat == "cooling":
				dc["cooling_limit_kw"] = snappedf(float(dc["cooling_limit_kw"]) + 1.5, 0.1)
				state["economy"]["hall_temp_c"] = maxf(46.0, float(state["economy"]["hall_temp_c"]) - 2.0)
				upg["current_label"] = "%.1f kW / %d°C" % [float(dc["cooling_limit_kw"]), int(state["economy"]["hall_temp_c"])]
				upg["next_label"] = "%.1f kW" % (float(dc["cooling_limit_kw"]) + 1.5)
			else:
				_unlock_next_rack_slot(dc)
				dc["cpu_control_ghz"] = snappedf(float(dc.get("cpu_control_ghz", 3.07)) + 0.15, 0.01)
				upg["current_label"] = "%.2f GHz" % float(dc["cpu_control_ghz"])
				upg["next_label"] = "%.2f GHz" % (float(dc["cpu_control_ghz"]) + 0.15)
			state["economy"]["gross_income_per_min"] = float(state["economy"]["gross_income_per_min"]) + 6500000.0
			state["economy"]["net_income_per_min"] = maxf(0.0, float(state["economy"]["gross_income_per_min"]) - float(state["economy"]["electricity_cost_per_min"]))
			return ApiEnvelopeScript.make_success(req_id, {
				"datacenter": dc.duplicate(true),
				"economy": state["economy"].duplicate(true),
				"currencies": currencies.duplicate(true),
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
			var matches_slot := (slot_idx < 0 and str(slot.get("chip_id", "")).is_empty()) or int(slot.get("slot_index", -1)) == slot_idx
			if bool(slot.get("unlocked", false)) and matches_slot:
				slot["chip_id"] = str(chip["chip_id"])
				slot["chip_class"] = str(chip["chip_class"])
				slot["model_name"] = str(chip["model_name"])
				slot["compute_score"] = float(chip["compute_score"])
				slot["power_watts"] = float(chip["power_watts"])
				rack["load_pct"] = mini(100, int(rack.get("load_pct", 50)) + 18)
				inv.remove_at(chip_idx)
				state["profile"]["datacenter_power"] = float(state["profile"]["datacenter_power"]) + float(chip["compute_score"])
				state["economy"]["power_used_kw"] = snappedf(float(state["economy"]["power_used_kw"]) + float(chip["power_watts"]) / 1000.0, 0.1)
				state["economy"]["gross_income_per_min"] = float(state["economy"]["gross_income_per_min"]) + float(chip["compute_score"]) * 1200.0
				state["economy"]["net_income_per_min"] = maxf(0.0, float(state["economy"]["gross_income_per_min"]) - float(state["economy"]["electricity_cost_per_min"]))
				return ApiEnvelopeScript.make_success(req_id, {
					"datacenter": dc.duplicate(true),
					"chip_inventory": inv.duplicate(true),
					"profile": state["profile"].duplicate(true),
					"economy": state["economy"].duplicate(true),
				})
	return ApiEnvelopeScript.make_error(req_id, "NO_FREE_RACK_SLOT", "Нет свободного открытого слота в стойках ЦОД.")


static func fabricate_chip(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var bp: Dictionary = payload.get("blueprint", {})
	var target := str(payload.get("target", "datacenter"))
	var chip_class := str(bp.get("chip_class", "CPU"))
	var model_name := str(bp.get("model_name", "CHIP-X1")).strip_edges()
	if model_name.length() < 2:
		model_name = chip_class + "-X1"
	var grid_size := int(bp.get("grid_size", 4))
	var cells: Array = bp.get("cells", [])
	if cells.is_empty():
		return ApiEnvelopeScript.make_error(req_id, "EMPTY_BLUEPRINT", "Разместите хотя бы один модуль на подложке.")

	var eval := ChipPreviewCalcScript.evaluate_blueprint(chip_class, grid_size, cells)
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
				fill_market_slot(mslot, new_chip, state["market"]["trend"], now_utc)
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
	recalc_market_economy(state)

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

	for mslot in state["market"].get("slots", []):
		if int(mslot.get("slot_index", 0)) == slot_idx and bool(mslot.get("unlocked", false)):
			if not str(mslot.get("chip_id", "")).is_empty():
				return ApiEnvelopeScript.make_error(req_id, "SLOT_BUSY", "Сначала снимите текущий чип с продажи.")
			var chip: Dictionary = inv[c_idx]
			inv.remove_at(c_idx)
			fill_market_slot(mslot, chip, state["market"]["trend"], int(Time.get_unix_time_from_system()))
			recalc_market_economy(state)
			return ApiEnvelopeScript.make_success(req_id, {
				"market": state["market"].duplicate(true),
				"chip_inventory": inv.duplicate(true),
				"economy": state["economy"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_LOCKED", "Слот Рынка закрыт.")


static func unlist_market_slot(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var slot_idx := int(payload.get("slot_index", 1))
	for mslot in state["market"].get("slots", []):
		if int(mslot.get("slot_index", 0)) == slot_idx and not str(mslot.get("chip_id", "")).is_empty():
			mslot["chip_id"] = ""
			mslot["chip_class"] = ""
			mslot["model_name"] = ""
			mslot["compute_score"] = 0.0
			mslot["income_per_min"] = 0.0
			recalc_market_economy(state)
			return ApiEnvelopeScript.make_success(req_id, {
				"market": state["market"].duplicate(true),
				"economy": state["economy"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_EMPTY", "Слот уже свободен.")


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


static func fill_market_slot(mslot: Dictionary, chip: Dictionary, trend: Dictionary, now_utc: int) -> void:
	var matched := str(chip.get("chip_class", "")) == str(trend.get("target_class", ""))
	var mult := 1.0 + (float(trend.get("bonus_pct", 0)) / 100.0 if matched else 0.0)
	mslot["chip_id"] = str(chip["chip_id"])
	mslot["chip_class"] = str(chip["chip_class"])
	mslot["model_name"] = str(chip["model_name"])
	mslot["compute_score"] = float(chip["compute_score"])
	mslot["power_watts"] = float(chip["power_watts"])
	mslot["listed_at_utc"] = now_utc
	mslot["age_hours"] = 0.1
	mslot["retention_pct"] = 100
	mslot["trend_matched"] = matched
	mslot["income_per_min"] = roundf(float(chip["compute_score"]) * 2600.0 * mult)


static func recalc_market_economy(state: Dictionary) -> void:
	var market_sum := 0.0
	for mslot in state["market"].get("slots", []):
		market_sum += float(mslot.get("income_per_min", 0.0))
	var gross := 56000000.0 + market_sum
	state["economy"]["gross_income_per_min"] = roundf(gross)
	state["economy"]["net_income_per_min"] = maxf(0.0, roundf(gross - float(state["economy"]["electricity_cost_per_min"])))
