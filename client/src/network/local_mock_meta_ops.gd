class_name LocalMockMetaOps
extends RefCounted
## Обработчики Лаборатории, PvP-взломов и Кланов для LocalMockGateway (<= 400 строк).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")


static func start_lab_research(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var tech_id := str(payload.get("tech_id", ""))
	var lab: Dictionary = state["laboratory"]
	var currencies: Dictionary = state["currencies"]
	var free_slot: Dictionary = {}
	for s in lab.get("slots", []):
		if bool(s.get("unlocked", false)) and str(s.get("active_tech_id", "")).is_empty():
			free_slot = s
			break
	if free_slot.is_empty():
		return ApiEnvelopeScript.make_error(req_id, "NO_FREE_LAB_SLOT", "Все открытые слоты исследований заняты.")

	for tech in lab.get("technologies", []):
		if str(tech.get("tech_id", "")) == tech_id:
			if bool(tech.get("in_progress", false)):
				return ApiEnvelopeScript.make_error(req_id, "ALREADY_RUNNING", "Исследование уже изучается.")
			var max_l := int(tech.get("max_level", 0))
			if max_l > 0 and int(tech.get("level", 0)) >= max_l:
				return ApiEnvelopeScript.make_error(req_id, "TECH_MAXED", "Технология полностью изучена.")
			var c_money := float(tech.get("cost_money", 0.0))
			var c_tp := int(tech.get("cost_tech_points", 0))
			if float(currencies["money"]) < c_money or int(currencies["tech_points"]) < c_tp:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_RESOURCES", "Недостаточно денег или очков технологий.")

			currencies["money"] = float(currencies["money"]) - c_money
			currencies["tech_points"] = int(currencies["tech_points"]) - c_tp
			var now_utc := int(Time.get_unix_time_from_system())
			var dur := int(tech.get("duration_sec", 600))
			tech["in_progress"] = true
			free_slot["active_tech_id"] = tech_id
			free_slot["active_title"] = str(tech.get("title", ""))
			free_slot["started_utc"] = now_utc
			free_slot["ends_utc"] = now_utc + dur
			free_slot["instant_finish_crystals"] = maxi(5, int(ceil(float(dur) / 90.0)))
			return ApiEnvelopeScript.make_success(req_id, {
				"laboratory": lab.duplicate(true),
				"currencies": currencies.duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "TECH_NOT_FOUND", "Исследование не найдено.")


static func speedup_lab_research(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var slot_idx := int(payload.get("slot_index", 1))
	var mode := str(payload.get("mode", "crystals"))
	var lab: Dictionary = state["laboratory"]
	var currencies: Dictionary = state["currencies"]
	var now_utc := int(Time.get_unix_time_from_system())

	for s in lab.get("slots", []):
		if int(s.get("slot_index", 0)) == slot_idx and not str(s.get("active_tech_id", "")).is_empty():
			if mode == "rewarded_ad":
				s["ends_utc"] = int(s.get("ends_utc", now_utc)) - 900
				if int(s["ends_utc"]) <= now_utc:
					complete_lab_slot(state, s)
			else:
				var gem_cost := int(s.get("instant_finish_crystals", 10))
				if int(currencies["crystals"]) < gem_cost:
					return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов.")
				currencies["crystals"] = int(currencies["crystals"]) - gem_cost
				complete_lab_slot(state, s)
			return ApiEnvelopeScript.make_success(req_id, {
				"laboratory": lab.duplicate(true),
				"chip_designer": state["chip_designer"].duplicate(true),
				"market": state["market"].duplicate(true),
				"currencies": currencies.duplicate(true),
				"profile": state["profile"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_IDLE", "Слот исследования пуст.")


static func unlock_lab_slot(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var slot_idx := int(payload.get("slot_index", 4))
	var lab: Dictionary = state["laboratory"]
	var currencies: Dictionary = state["currencies"]
	for s in lab.get("slots", []):
		if int(s.get("slot_index", 0)) == slot_idx and not bool(s.get("unlocked", false)):
			var cost := int(s.get("unlock_cost_crystals", 120))
			if int(currencies["crystals"]) < cost:
				return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_CRYSTALS", "Недостаточно кристаллов.")
			currencies["crystals"] = int(currencies["crystals"]) - cost
			s["unlocked"] = true
			return ApiEnvelopeScript.make_success(req_id, {
				"laboratory": lab.duplicate(true),
				"currencies": currencies.duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "SLOT_ALREADY_OPEN", "Слот уже открыт.")


static func complete_lab_slot(state: Dictionary, slot: Dictionary) -> void:
	var tid := str(slot.get("active_tech_id", ""))
	for tech in state["laboratory"].get("technologies", []):
		if str(tech.get("tech_id", "")) == tid:
			tech["in_progress"] = false
			tech["level"] = int(tech.get("level", 0)) + 1
			if tid == "tech_tpu_arch" and not state["chip_designer"]["unlocked_classes"].has("TPU"):
				state["chip_designer"]["unlocked_classes"].append("TPU")
			elif tid == "tech_die_6x6":
				state["chip_designer"]["max_unlocked_grid"] = 6
			elif tid == "tech_market_slot":
				for mslot in state["market"].get("slots", []):
					if not bool(mslot.get("unlocked", false)):
						mslot["unlocked"] = true
						break
	slot["active_tech_id"] = ""
	slot["active_title"] = ""
	slot["started_utc"] = 0
	slot["ends_utc"] = 0
	slot["instant_finish_crystals"] = 0
	state["profile"]["stats"]["researches_completed"] = int(state["profile"]["stats"]["researches_completed"]) + 1


static func reroll_pvp_targets(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var mode := str(payload.get("mode", "money"))
	var pvp: Dictionary = state["pvp"]
	var currencies: Dictionary = state["currencies"]
	if mode == "money":
		var cost := float(pvp.get("reroll_cost_money", 50000000.0))
		if float(currencies["money"]) < cost:
			return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Недостаточно денег для поиска целей.")
		currencies["money"] = float(currencies["money"]) - cost

	var base_elo := int(pvp.get("hack_rating", 1484))
	var pool_names := ["CryoArchitect", "WaferKing", "DeepProbe", "IceWall", "ClockMultiplier", "MatrixEngine"]
	var pool_tags := ["ZERO", "TSMC", "GRID", "APEX", "CORE", "NVDA"]
	var new_targets: Array[Dictionary] = []
	for i in range(3):
		var idx := (absi(req_id.hash()) + i * 2) % pool_names.size()
		var pwr := roundf(11500.0 + float((idx + i) * 1450))
		new_targets.append({
			"target_id": "tgt_%d_%d" % [i, absi(req_id.hash()) % 999],
			"nickname": pool_names[idx],
			"clan_tag": pool_tags[idx],
			"hack_rating": base_elo - 25 + i * 28,
			"estimated_dc_power": pwr,
			"vectors": {"compute": roundf(pwr * 0.36), "network": roundf(pwr * 0.33), "defense": roundf(pwr * 0.31)},
			"reward_money": roundf(210000000.0 + pwr * 14000.0),
			"reward_tech_points": 5 + i * 3,
			"reward_elo": 13 + i * 5,
		})
	pvp["targets"] = new_targets
	return ApiEnvelopeScript.make_success(req_id, {"pvp": pvp.duplicate(true), "currencies": currencies.duplicate(true)})


static func execute_pvp_hack(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var target_id := str(payload.get("target_id", ""))
	var exploit_id := str(payload.get("exploit_id", "none"))
	var pvp: Dictionary = state["pvp"]
	var atk: Dictionary = pvp.get("attacker_vectors", {}).duplicate()
	var exploit_title := "БЕЗ СКРИПТА"

	for ex in pvp.get("exploits", []):
		if str(ex.get("exploit_id", "")) == exploit_id and exploit_id != "none" and int(ex.get("stock", 0)) > 0:
			ex["stock"] = int(ex["stock"]) - 1
			exploit_title = str(ex.get("title", ""))
			if exploit_id == "exp_packet_flood":
				atk["network"] = float(atk["network"]) * 1.30
				atk["defense"] = float(atk["defense"]) * 0.85
			elif exploit_id == "exp_thermal_spike":
				atk["compute"] = float(atk["compute"]) * 1.30
				atk["network"] = float(atk["network"]) * 0.85
			elif exploit_id == "exp_ice_shield":
				atk["defense"] = float(atk["defense"]) * 1.30
				atk["compute"] = float(atk["compute"]) * 0.85

	for tgt in pvp.get("targets", []):
		if str(tgt.get("target_id", "")) == target_id:
			var def_v: Dictionary = tgt.get("vectors", {})
			var wins := 0
			if float(atk.get("compute", 0.0)) >= float(def_v.get("defense", 0.0)):
				wins += 1
			if float(atk.get("network", 0.0)) >= float(def_v.get("compute", 0.0)):
				wins += 1
			if float(atk.get("defense", 0.0)) >= float(def_v.get("network", 0.0)):
				wins += 1
			var victory := wins >= 2
			var elo_delta := int(tgt.get("reward_elo", 15)) if victory else -10
			var m_gain := float(tgt.get("reward_money", 0.0)) if victory else 0.0
			var tp_gain := int(tgt.get("reward_tech_points", 0)) if victory else 0

			state["currencies"]["money"] = float(state["currencies"]["money"]) + m_gain
			state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + tp_gain
			pvp["hack_rating"] = maxi(800, int(pvp["hack_rating"]) + elo_delta)
			pvp["selected_exploit_id"] = exploit_id
			state["profile"]["hack_rating"] = pvp["hack_rating"]
			pvp["last_battle"] = {
				"battle_id": "btl_%s" % req_id.substr(0, 8),
				"opponent_name": "%s [%s]" % [str(tgt["nickname"]), str(tgt["clan_tag"])],
				"victory": victory,
				"breach_score_pct": clampi(32 + wins * 24, 15, 98),
				"vectors_won": wins,
				"exploit_used": exploit_title,
				"money_delta": m_gain,
				"tech_points_delta": tp_gain,
				"elo_delta": elo_delta,
				"occurred_utc": int(Time.get_unix_time_from_system()),
			}
			return ApiEnvelopeScript.make_success(req_id, {
				"pvp": pvp.duplicate(true),
				"currencies": state["currencies"].duplicate(true),
				"profile": state["profile"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "TARGET_NOT_FOUND", "Цель взлома не найдена.")


static func mutate_clan(req_id: String, state: Dictionary, action: String, payload: Dictionary) -> Dictionary:
	var clan: Dictionary = state["clan"]
	var currencies: Dictionary = state["currencies"]
	if action == "leave":
		clan["in_clan"] = false
		state["profile"]["clan_tag"] = ""
		state["profile"]["clan_name"] = ""
	elif action == "join":
		var cid := str(payload.get("clan_id", ""))
		for rec in clan.get("recommended", []):
			if str(rec.get("clan_id", "")) == cid:
				if float(state["profile"].get("best_chip_score", 0.0)) < float(rec.get("min_chip_score", 0.0)):
					return ApiEnvelopeScript.make_error(req_id, "LOW_CHIP_SCORE", "Мощность лучшего чипа ниже порога входа в клан.")
				clan["in_clan"] = true
				clan["clan_id"] = cid
				clan["clan_tag"] = str(rec["clan_tag"])
				clan["clan_name"] = str(rec["clan_name"])
				clan["clan_dc_power"] = float(rec["clan_dc_power"])
				state["profile"]["clan_tag"] = clan["clan_tag"]
				state["profile"]["clan_name"] = clan["clan_name"]
				break
	elif action == "create":
		var tag := str(payload.get("clan_tag", "")).strip_edges().to_upper()
		var cname := str(payload.get("clan_name", "")).strip_edges()
		if tag.length() < 2 or tag.length() > 5 or cname.length() < 3:
			return ApiEnvelopeScript.make_error(req_id, "INVALID_CLAN_NAME", "Тег 2–5 символов, название от 3 символов.")
		if float(currencies["money"]) < 500000000.0:
			return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Создание клана стоит $500M.")
		currencies["money"] = float(currencies["money"]) - 500000000.0
		clan["in_clan"] = true
		clan["clan_tag"] = tag
		clan["clan_name"] = cname
		clan["player_role"] = "leader"
		state["profile"]["clan_tag"] = tag
		state["profile"]["clan_name"] = cname
	elif action == "share":
		var pid := str(payload.get("member_player_id", ""))
		var delta := int(payload.get("delta_pct", 0))
		var sum_other := 0
		var target_member: Dictionary = {}
		for m in clan.get("members", []):
			if str(m.get("player_id", "")) == pid:
				target_member = m
			else:
				sum_other += int(m.get("income_share_pct", 0))
		if not target_member.is_empty():
			target_member["income_share_pct"] = clampi(int(target_member.get("income_share_pct", 0)) + delta, 0, 100 - sum_other)
	elif action == "sync_pool":
		clan["clan_dc_power"] = float(clan.get("clan_dc_power", 412000.0)) + 4500.0
		clan["personal_weekly_pts"] = int(clan.get("personal_weekly_pts", 1000)) + 120

	return ApiEnvelopeScript.make_success(req_id, {
		"clan": clan.duplicate(true),
		"profile": state["profile"].duplicate(true),
		"currencies": currencies.duplicate(true),
	})
