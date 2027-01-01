class_name LabProgressionCalc
extends RefCounted
## Прогрессия Лаборатории (US-304, US-601): извлечение бонусов изученных технологий, продвижение техпроцесса 14NM..2NM и формулы масштабирования бесконечных исследований.

const ProgressionBalanceScript = preload("res://src/domain/calculators/progression_balance_calc.gd")


static func extract_bonuses(laboratory: Dictionary) -> Dictionary:
	var bonuses := {
		"core_eff_lvl": 0,
		"cache_syn_lvl": 0,
		"undervolt_lvl": 0,
		"package_tdp_lvl": 0,
		"bus_bw_lvl": 0,
		"cooling_bonus_kw": 0.0,
		"psu_bonus_kw": 0.0,
	}
	for tech in laboratory.get("technologies", []):
		var tid := str(tech.get("tech_id", ""))
		var lvl := int(tech.get("level", 0))
		match tid:
			"tech_inf_cores":
				bonuses["core_eff_lvl"] = lvl
			"tech_cache_l3":
				bonuses["cache_syn_lvl"] = lvl
			"tech_inf_undervolt":
				bonuses["undervolt_lvl"] = lvl
			"tech_inf_tdp":
				bonuses["package_tdp_lvl"] = lvl
			"tech_immersion_cool":
				bonuses["cooling_bonus_kw"] = float(lvl) * 1.2
			"tech_hv_substation":
				bonuses["psu_bonus_kw"] = float(lvl) * 1.4
	return bonuses


## Применяет завершение исследования к узлу технологии и связанным подсистемам игры.
static func apply_completed_research(state: Dictionary, tech: Dictionary) -> void:
	var tid := str(tech.get("tech_id", ""))
	var new_lvl := int(tech.get("level", 0)) + 1
	var max_l := int(tech.get("max_level", 0))
	tech["level"] = new_lvl
	tech["in_progress"] = false

	# Масштабирование стоимости и длительности для бесконечных и многоуровневых технологий
	if max_l == 0 or new_lvl < max_l:
		tech["cost_money"] = roundf(float(tech.get("cost_money", 100000000.0)) * 1.26)
		tech["duration_sec"] = int(roundf(float(tech.get("duration_sec", 600)) * 1.12))

	match tid:
		"tech_tpu_arch":
			var u_cls: Array = state["chip_designer"].get("unlocked_classes", ["CPU", "GPU"])
			if not u_cls.has("TPU"):
				u_cls.append("TPU")
			tech["current_effect"] = "TPU ОТКРЫТ"
			tech["next_effect"] = ""
			_sync_profile_tech_node(state)
		"tech_cache_l3":
			tech["current_effect"] = "+%d%% СОСЕДСТВО" % (12 + new_lvl * 6)
			tech["next_effect"] = "+%d%% СОСЕДСТВО" % (12 + (new_lvl + 1) * 6)
		"tech_die_6x6":
			var next_grid := clampi(4 + new_lvl, 4, 7)
			state["chip_designer"]["max_unlocked_grid"] = maxi(int(state["chip_designer"].get("max_unlocked_grid", 5)), next_grid)
			tech["current_effect"] = "СЕТКА %d×%d" % [next_grid, next_grid]
			tech["next_effect"] = ("СЕТКА %d×%d" % [next_grid + 1, next_grid + 1]) if next_grid < 7 else "МАКС 7×7"
			_sync_profile_tech_node(state)
		"tech_market_slot":
			_unlock_or_add_market_slot(state["market"])
			var open_cnt := _count_open_market_slots(state["market"])
			tech["current_effect"] = "%d СЛОТА РЫНКА" % open_cnt
			tech["next_effect"] = "%d СЛОТА РЫНКА" % (open_cnt + 1)
		"tech_immersion_cool":
			state["datacenter"]["cooling_limit_kw"] = snappedf(float(state["datacenter"].get("cooling_limit_kw", 6.4)) + 1.4, 0.1)
			tech["current_effect"] = "+%d%% ОТВОД" % (new_lvl * 15 + 10)
			tech["next_effect"] = "+%d%% ОТВОД" % ((new_lvl + 1) * 15 + 10)
		"tech_hv_substation":
			state["economy"]["power_limit_kw"] = snappedf(float(state["economy"].get("power_limit_kw", 6.7)) + 1.6, 0.1)
			tech["current_effect"] = "+%d%% ЛИМИТ PSU" % (new_lvl * 15)
			tech["next_effect"] = "+%d%% ЛИМИТ PSU" % ((new_lvl + 1) * 15)
		"tech_inf_cores":
			tech["current_effect"] = "+%d%%" % (new_lvl * 5)
			tech["next_effect"] = "+%d%%" % ((new_lvl + 1) * 5)
		"tech_inf_undervolt":
			tech["current_effect"] = "-%d%% Вт" % mini(50, new_lvl * 2)
			tech["next_effect"] = "-%d%% Вт" % mini(50, (new_lvl + 1) * 2)
		"tech_inf_tdp":
			tech["current_effect"] = "+%d%% TDP" % (new_lvl * 3)
			tech["next_effect"] = "+%d%% TDP" % ((new_lvl + 1) * 3)


static func _unlock_or_add_market_slot(market: Dictionary) -> void:
	var slots: Array = market.get("slots", [])
	for mslot in slots:
		if not bool(mslot.get("unlocked", false)):
			mslot["unlocked"] = true
			mslot["required_tech_label"] = ""
			return
	var next_idx := slots.size() + 1
	slots.append({
		"slot_index": next_idx,
		"unlocked": true,
		"required_tech_label": "",
		"chip_id": "",
		"chip_class": "",
		"model_name": "",
		"compute_score": 0.0,
		"power_watts": 0.0,
		"listed_at_utc": 0,
		"age_hours": 0.0,
		"retention_pct": 100,
		"trend_matched": false,
		"income_per_min": 0.0,
	})


static func _count_open_market_slots(market: Dictionary) -> int:
	var c := 0
	for s in market.get("slots", []):
		if bool(s.get("unlocked", false)):
			c += 1
	return c


static func _sync_profile_tech_node(state: Dictionary) -> void:
	var cd: Dictionary = state.get("chip_designer", {})
	var node_lbl := ProgressionBalanceScript.resolve_tech_node_label(
		int(cd.get("max_unlocked_grid", 5)),
		cd.get("unlocked_classes", ["CPU", "GPU"])
	)
	if state.has("profile"):
		state["profile"]["tech_node_label"] = node_lbl
		if typeof(state["profile"].get("stats")) == TYPE_DICTIONARY:
			state["profile"]["stats"]["max_tech_node"] = node_lbl
