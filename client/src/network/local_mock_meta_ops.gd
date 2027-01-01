class_name LocalMockMetaOps
extends RefCounted
## Обработчики Лаборатории, тактического PvP (ELO + эксплойты), Кланов (Топ-3 анти-абьюз) и спонтанных бонусов (Этап 4, <= 400 строк).

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const LabProgressionScript = preload("res://src/domain/calculators/lab_progression_calc.gd")
const Stage2OpsScript = preload("res://src/network/local_mock_stage2_ops.gd")
const PvpCalculatorScript = preload("res://src/domain/calculators/pvp_calculator.gd")
const ClanCalculatorScript = preload("res://src/domain/calculators/clan_calculator.gd")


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
				"datacenter": state["datacenter"].duplicate(true),
				"economy": state["economy"].duplicate(true),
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
			LabProgressionScript.apply_completed_research(state, tech)
			break
	slot["active_tech_id"] = ""
	slot["active_title"] = ""
	slot["started_utc"] = 0
	slot["ends_utc"] = 0
	slot["instant_finish_crystals"] = 0
	state["profile"]["stats"]["researches_completed"] = int(state["profile"]["stats"]["researches_completed"]) + 1
	Stage2OpsScript.recompute_full_simulation(state, int(Time.get_unix_time_from_system()))


static func reroll_pvp_targets(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var mode := str(payload.get("mode", "money"))
	var pvp: Dictionary = state["pvp"]
	var currencies: Dictionary = state["currencies"]
	if mode == "money":
		var cost := float(pvp.get("reroll_cost_money", 50000000.0))
		if float(currencies["money"]) < cost:
			return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Недостаточно денег для поиска целей.")
		currencies["money"] = float(currencies["money"]) - cost

	var dc_pwr := float(state["profile"].get("datacenter_power", 14200.0))
	pvp["targets"] = PvpCalculatorScript.generate_target_pool(int(pvp.get("hack_rating", 1484)), dc_pwr, absi(req_id.hash()))
	return ApiEnvelopeScript.make_success(req_id, {"pvp": pvp.duplicate(true), "currencies": currencies.duplicate(true)})


static func buy_pvp_exploit(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var exploit_id := str(payload.get("exploit_id", ""))
	if exploit_id == "none":
		return ApiEnvelopeScript.make_error(req_id, "INVALID_EXPLOIT", "Базовый режим не требует покупки.")
	var currencies: Dictionary = state["currencies"]
	if float(currencies["money"]) < PvpCalculatorScript.EXPLOIT_UNIT_COST_MONEY:
		return ApiEnvelopeScript.make_error(req_id, "INSUFFICIENT_FUNDS", "Недостаточно средств на компиляцию эксплойта.")

	for ex in state["pvp"].get("exploits", []):
		if str(ex.get("exploit_id", "")) == exploit_id:
			currencies["money"] = float(currencies["money"]) - PvpCalculatorScript.EXPLOIT_UNIT_COST_MONEY
			ex["stock"] = int(ex.get("stock", 0)) + 2
			state["pvp"]["selected_exploit_id"] = exploit_id
			return ApiEnvelopeScript.make_success(req_id, {
				"pvp": state["pvp"].duplicate(true),
				"currencies": currencies.duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "EXPLOIT_NOT_FOUND", "Эксплойт не найден.")


static func execute_pvp_hack(req_id: String, state: Dictionary, payload: Dictionary) -> Dictionary:
	var target_id := str(payload.get("target_id", ""))
	var exploit_id := str(payload.get("exploit_id", "none"))
	var pvp: Dictionary = state["pvp"]
	var active_exp := "none"

	for ex in pvp.get("exploits", []):
		if str(ex.get("exploit_id", "")) == exploit_id:
			if exploit_id == "none":
				active_exp = "none"
			elif int(ex.get("stock", 0)) > 0:
				ex["stock"] = int(ex["stock"]) - 1
				active_exp = exploit_id

	for tgt in pvp.get("targets", []):
		if str(tgt.get("target_id", "")) == target_id:
			var outcome := PvpCalculatorScript.resolve_hack(
				pvp.get("attacker_vectors", {}),
				tgt.get("vectors", {}),
				int(pvp.get("hack_rating", 1484)),
				int(tgt.get("hack_rating", 1480)),
				active_exp,
				float(tgt.get("reward_money", 0.0)),
				int(tgt.get("reward_tech_points", 0))
			)
			var m_gain := float(outcome["money_delta"])
			var tp_gain := int(outcome["tech_points_delta"])
			var elo_delta := int(outcome["elo_delta"])

			state["currencies"]["money"] = float(state["currencies"]["money"]) + m_gain
			state["currencies"]["tech_points"] = int(state["currencies"]["tech_points"]) + tp_gain
			pvp["hack_rating"] = maxi(800, int(pvp["hack_rating"]) + elo_delta)
			pvp["selected_exploit_id"] = active_exp
			state["profile"]["hack_rating"] = pvp["hack_rating"]
			if bool(outcome["victory"]) and bool(state["clan"].get("in_clan", false)):
				state["clan"]["personal_weekly_pts"] = int(state["clan"].get("personal_weekly_pts", 0)) + 150
				if int(state["clan"]["personal_weekly_pts"]) >= int(state["clan"].get("min_weekly_pts_for_chest", 1000)):
					state["clan"]["qualified_chest_despite_kick"] = true
					state["clan"]["qualified_war_rank"] = int(state["clan"].get("war_rank", 3))

			pvp["last_battle"] = {
				"battle_id": "btl_%s" % req_id.substr(0, 8),
				"opponent_name": "%s [%s]" % [str(tgt["nickname"]), str(tgt["clan_tag"])],
				"victory": bool(outcome["victory"]),
				"breach_score_pct": int(outcome["breach_score_pct"]),
				"vectors_won": int(outcome["vectors_won"]),
				"exploit_used": str(outcome["exploit_used"]),
				"money_delta": m_gain,
				"tech_points_delta": tp_gain,
				"elo_delta": elo_delta,
				"occurred_utc": int(Time.get_unix_time_from_system()),
			}
			var dc_pwr := float(state["profile"].get("datacenter_power", 14200.0))
			pvp["targets"] = PvpCalculatorScript.generate_target_pool(int(pvp["hack_rating"]), dc_pwr, absi(req_id.hash()) + 7)
			return ApiEnvelopeScript.make_success(req_id, {
				"pvp": pvp.duplicate(true),
				"clan": state["clan"].duplicate(true),
				"currencies": state["currencies"].duplicate(true),
				"profile": state["profile"].duplicate(true),
			})
	return ApiEnvelopeScript.make_error(req_id, "TARGET_NOT_FOUND", "Цель взлома не найдена.")


static func mutate_clan(req_id: String, state: Dictionary, action: String, payload: Dictionary) -> Dictionary:
	var clan: Dictionary = state["clan"]
	var currencies: Dictionary = state["currencies"]
	var now_utc := int(Time.get_unix_time_from_system())

	match action:
		"leave":
			if int(clan.get("personal_weekly_pts", 0)) >= int(clan.get("min_weekly_pts_for_chest", 1000)):
				clan["qualified_chest_despite_kick"] = true
				clan["qualified_war_rank"] = int(clan.get("war_rank", 3))
			clan["in_clan"] = false
			state["profile"]["clan_tag"] = ""
			state["profile"]["clan_name"] = ""
		"join":
			var cid := str(payload.get("clan_id", ""))
			for rec in clan.get("recommended", []):
				if str(rec.get("clan_id", "")) == cid:
					if float(state["profile"].get("best_chip_score", 0.0)) < float(rec.get("min_chip_score", 0.0)):
						return ApiEnvelopeScript.make_error(req_id, "LOW_CHIP_SCORE", "Мощность лучшего чипа ниже порога входа в клан.")
					clan["in_clan"] = true
					clan["clan_id"] = cid
					clan["clan_tag"] = str(rec["clan_tag"])
					clan["clan_name"] = str(rec["clan_name"])
					state["profile"]["clan_tag"] = clan["clan_tag"]
					state["profile"]["clan_name"] = clan["clan_name"]
					ClanCalculatorScript.sync_player_best_chip(clan, str(state["profile"]["nickname"]), "GPU", "NOVA-G1", float(state["profile"]["best_chip_score"]))
					break
		"create":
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
			ClanCalculatorScript.recalculate_clan_dc(clan)
		"share":
			if not ClanCalculatorScript.can_manage_clan(str(clan.get("player_role", "member"))):
				return ApiEnvelopeScript.make_error(req_id, "ROLE_FORBIDDEN", "Доли дохода меняют только Глава и Заместители.")
			var pid := str(payload.get("member_player_id", ""))
			var delta := int(payload.get("delta_pct", 0))
			var sum_other := 0
			var target_m: Dictionary = {}
			for m in clan.get("members", []):
				if str(m.get("player_id", "")) == pid:
					target_m = m
				else:
					sum_other += int(m.get("income_share_pct", 0))
			if not target_m.is_empty():
				target_m["income_share_pct"] = clampi(int(target_m.get("income_share_pct", 0)) + delta, 0, 100 - sum_other)
		"toggle_role":
			if str(clan.get("player_role", "")) != "leader":
				return ApiEnvelopeScript.make_error(req_id, "LEADER_ONLY", "Назначать Заместителей может только Глава.")
			var r_pid := str(payload.get("member_player_id", ""))
			for m in clan.get("members", []):
				if str(m.get("player_id", "")) == r_pid and str(m.get("role", "")) != "leader":
					m["role"] = "member" if str(m.get("role", "")) == "coleader" else "coleader"
		"toggle_mount":
			if not ClanCalculatorScript.can_manage_clan(str(clan.get("player_role", "member"))):
				return ApiEnvelopeScript.make_error(req_id, "ROLE_FORBIDDEN", "Сборку Кланового ЦОД меняет Глава или Зам.")
			var owner := str(payload.get("owner_nickname", ""))
			for pchip in clan.get("pool_chips", []):
				if str(pchip.get("owner_nickname", "")) == owner:
					pchip["mounted_in_clan_dc"] = not bool(pchip.get("mounted_in_clan_dc", true))
			ClanCalculatorScript.recalculate_clan_dc(clan)
		"sync_pool":
			ClanCalculatorScript.sync_player_best_chip(clan, str(state["profile"]["nickname"]), "GPU", "NOVA-G1", float(state["profile"]["best_chip_score"]))
			clan["personal_weekly_pts"] = int(clan.get("personal_weekly_pts", 1000)) + 140
			if int(clan["personal_weekly_pts"]) >= int(clan.get("min_weekly_pts_for_chest", 1000)):
				clan["qualified_chest_despite_kick"] = true
				clan["qualified_war_rank"] = int(clan.get("war_rank", 3))
		"claim_chest":
			var check := ClanCalculatorScript.evaluate_weekly_chest_claim(clan)
			if not bool(check.get("ok", false)):
				return ApiEnvelopeScript.make_error(req_id, str(check.get("code", "CHEST_DENIED")), str(check.get("message", "Сундук недоступен.")))
			var rew: Dictionary = check["reward"]
			currencies["money"] = float(currencies["money"]) + float(rew["money"])
			currencies["crystals"] = int(currencies["crystals"]) + int(rew["crystals"])
			currencies["tech_points"] = int(currencies["tech_points"]) + int(rew["tech_points"])
			clan["anti_abuse_chest_locked_this_week"] = true

	Stage2OpsScript.recompute_full_simulation(state, now_utc)
	return ApiEnvelopeScript.make_success(req_id, {
		"clan": clan.duplicate(true),
		"profile": state["profile"].duplicate(true),
		"economy": state["economy"].duplicate(true),
		"currencies": currencies.duplicate(true),
	})


static func claim_spontaneous_ad_bonus(req_id: String, state: Dictionary) -> Dictionary:
	var gross_per_min := maxf(15000000.0, float(state["economy"].get("gross_income_per_min", 50000000.0)))
	var grant := roundf(gross_per_min * 3.0)
	state["currencies"]["money"] = float(state["currencies"]["money"]) + grant
	state["profile"]["stats"]["total_money_earned"] = float(state["profile"]["stats"].get("total_money_earned", 0.0)) + grant
	return ApiEnvelopeScript.make_success(req_id, {
		"granted_money": grant,
		"currencies": state["currencies"].duplicate(true),
		"profile": state["profile"].duplicate(true),
	})
