extends Node
## Сквозной тест Этапа 4 (Epic 4):
## 1) Паритет PvpCalculator <-> Python pvp_simulator.py (3 вектора, эксплойты, ELO, покупка эксплойтов);
## 2) Кланы: авто-пул Кланового ЦОД, пассивная доля дохода (<=100%), роли и анти-абьюз сундуков Топ-3 (защита от кика + лимит 1/нед.);
## 3) Все 5 точек Rewarded Ads через RewardedAdsService, визуальное применение косметических скинов и задания.


func _ready() -> void:
	UpdateService.auto_check_enabled = false
	var failures: Array[String] = []

	# 1. Parity-тест PvP 3 векторов, эксплойта THERMAL SPIKE и формулы ELO (US-401)
	_verify_pvp_parity(failures)

	# 2. Сквозной Runtime Wire-Up всех 5 точек Rewarded Ads, Кланов (анти-абьюз Топ-3), PvP и скинов (US-401..403)
	await _verify_runtime_stage4(failures)

	if failures.is_empty():
		print("STAGE4_SMOKE_TEST_PASSED: PvP ELO/exploits parity, Clan DC & Top-3 anti-abuse, skins, quests & all 5 Rewarded Ads verified!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE4_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _verify_pvp_parity(failures: Array[String]) -> void:
	var atk := {"compute": 4600.0, "network": 4200.0, "defense": 4100.0}
	var dfn := {"compute": 5100.0, "network": 4000.0, "defense": 4700.0}

	var r_no := PvpCalculator.resolve_hack(atk, dfn, 1480, 1520, "none", 350000000.0, 9)
	_expect_true(failures, not bool(r_no["victory"]), "parity no_exploit defeat")
	_expect_eq(failures, str(r_no["vectors_won"]), "1", "parity no_exploit vectors_won=1")
	_expect_eq(failures, str(r_no["breach_score_pct"]), "59", "parity no_exploit breach=59")
	_expect_eq(failures, str(r_no["elo_delta"]), "-14", "parity no_exploit elo=-14")

	var r_spike := PvpCalculator.resolve_hack(atk, dfn, 1480, 1520, "exp_thermal_spike", 350000000.0, 9)
	_expect_true(failures, bool(r_spike["victory"]), "parity thermal_spike flips to victory")
	_expect_eq(failures, str(r_spike["vectors_won"]), "2", "parity thermal_spike vectors_won=2")
	_expect_eq(failures, str(r_spike["breach_score_pct"]), "62", "parity thermal_spike breach=62")
	_expect_eq(failures, str(r_spike["elo_delta"]), "18", "parity thermal_spike elo=+18")
	_expect_eq(failures, str(int(r_spike["tech_points_delta"])), "9", "parity thermal_spike +9 TP")


func _verify_runtime_stage4(failures: Array[String]) -> void:
	# Подготовим сейв с 1ч оффлайна для проверки 1-й точки Rewarded Ad (AFK x2) и чистого старта
	var now_utc := int(Time.get_unix_time_from_system())
	var seeded := MockSeedData.create_default_state(now_utc)
	seeded["economy"]["last_claim_utc"] = now_utc - 3600
	var f := FileAccess.open(LocalMockGateway.SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(seeded))
		f = null

	RewardedAdsService.ads_watched_session = 0
	RewardedAdsService.spontaneous_bonus_ready = true
	BackendGateway.use_local_mock()
	GameState.bootstrap()
	await get_tree().process_frame

	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	# --- Все 5 точек Rewarded Ads через единый RewardedAdsService (US-403) ---
	# Точка 1: AFK_DOUBLE
	var ad1 := RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.AFK_DOUBLE)
	_expect_true(failures, bool(ad1.get("ok", false)), "Ad #1 AFK_DOUBLE ok")

	# Точка 2: PROFIT_BOOST_X2
	var ad2 := RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.PROFIT_BOOST_X2)
	_expect_true(failures, bool(ad2.get("ok", false)), "Ad #2 PROFIT_BOOST_X2 ok")
	_expect_eq(failures, str(int(GameState.economy.get("boost_multiplier", 1.0))), "2", "boost_multiplier is x2")

	# Точка 3: LAB_SKIP_15M
	var ad3 := RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.LAB_SKIP_15M, {"slot_index": 1})
	_expect_true(failures, bool(ad3.get("ok", false)), "Ad #3 LAB_SKIP_15M ok")

	# Точка 4: PVP_FREE_REROLL
	var ad4 := RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.PVP_FREE_REROLL)
	_expect_true(failures, bool(ad4.get("ok", false)), "Ad #4 PVP_FREE_REROLL ok")
	_expect_eq(failures, str(GameState.pvp.get("targets", []).size()), "4", "PvP generator created 4 bracketed targets")

	# Точка 5: DC_SPONTANEOUS_BONUS + проверка ухода на перезарядку
	var ad5 := RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.DC_SPONTANEOUS_BONUS)
	_expect_true(failures, bool(ad5.get("ok", false)), "Ad #5 DC_SPONTANEOUS_BONUS ok")
	_expect_true(failures, not RewardedAdsService.spontaneous_bonus_ready, "spontaneous beacon entered cooldown")
	_expect_eq(failures, str(RewardedAdsService.ads_watched_session), "5", "all 5 Rewarded Ads placements recorded")

	# Дейлик за просмотр рекламы выполнен и выдаёт награду
	var q_ad := GameState.claim_daily_quest("q_watch_ads")
	_expect_true(failures, bool(q_ad.get("ok", false)), "daily quest q_watch_ads claimed")

	# --- Покупка эксплойта и 2 взлома PvP -> выполнение дейлика q_pvp_hacks (US-401) ---
	EventBus.tab_requested.emit(EventBus.TabId.PVP)
	await get_tree().process_frame

	var buy_ex := GameState.buy_pvp_exploit("exp_thermal_spike")
	_expect_true(failures, bool(buy_ex.get("ok", false)), "buy_pvp_exploit ok")
	for step_i in range(2):
		var tid := str(GameState.pvp.get("targets", [{}])[0].get("target_id", ""))
		var hk := GameState.execute_pvp_hack(tid, "exp_thermal_spike")
		_expect_true(failures, bool(hk.get("ok", false)), "pvp hack #%d ok" % (step_i + 1))
	var q_pvp := GameState.claim_daily_quest("q_pvp_hacks")
	_expect_true(failures, bool(q_pvp.get("ok", false)), "daily quest q_pvp_hacks claimed after 2 hacks")

	# --- Косметические скины корпуса чипа и стоек ЦОД + отрисовка вкладок (US-403) ---
	GameState.purchase_shop_offer("skin_chip_obsidian")
	GameState.purchase_shop_offer("skin_rack_cryo")
	_expect_eq(failures, str(GameState.shop.get("equipped_chip_skin")), "skin_chip_obsidian", "obsidian chip skin equipped")
	_expect_eq(failures, str(GameState.shop.get("equipped_rack_skin")), "skin_rack_cryo", "cryo rack skin equipped")
	EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER)
	await get_tree().process_frame
	EventBus.tab_requested.emit(EventBus.TabId.DATACENTER)
	await get_tree().process_frame

	# --- Кланы: пассивная доля дохода, роли, монтаж пула и анти-абьюз сундуков Топ-3 (US-402) ---
	EventBus.tab_requested.emit(EventBus.TabId.CLANS)
	await get_tree().process_frame

	var clan_share := ClanCalculator.player_clan_income_per_min(GameState.clan, str(GameState.profile.get("player_id", "")))
	_expect_true(failures, clan_share > 0.0, "player receives passive clan income share")

	var role_r := GameState.mutate_clan("toggle_role", {"member_player_id": "plr_die_03"})
	_expect_true(failures, bool(role_r.get("ok", false)), "leader toggled member role to coleader")
	var mnt_off := GameState.mutate_clan("toggle_mount", {"owner_nickname": "ExploitCrafter"})
	_expect_true(failures, bool(mnt_off.get("ok", false)), "unmounted pool chip in Clan DC")
	_expect_eq(failures, str(GameState.clan.get("war_rank")), "4", "unmounting chip dropped war_rank to #4")
	var mnt_on := GameState.mutate_clan("toggle_mount", {"owner_nickname": "ExploitCrafter"})
	_expect_true(failures, bool(mnt_on.get("ok", false)), "re-mounted pool chip in Clan DC")
	_expect_eq(failures, str(GameState.clan.get("war_rank")), "3", "re-mounting chip restored war_rank to #3")

	# Игрок уже набрал >= 1000 очков вклада -> выходит/исключён из клана -> всё равно получает сундук Топ-3!
	GameState.mutate_clan("leave")
	_expect_true(failures, not bool(GameState.clan.get("in_clan", true)), "player left/kicked from clan")
	var gems_before := int(GameState.currencies.get("crystals", 0))
	var chest_ok := GameState.mutate_clan("claim_chest")
	_expect_true(failures, bool(chest_ok.get("ok", false)), "anti-abuse: kicked player with >=1000 pts still gets Top-3 chest")
	_expect_true(failures, int(GameState.currencies.get("crystals", 0)) > gems_before, "Top-3 chest granted crystals")

	# Вступает в другой клан на той же неделе -> повторное получение сундука заблокировано!
	GameState.mutate_clan("join", {"clan_id": "clan_nvda"})
	var chest_dup := GameState.mutate_clan("claim_chest")
	_expect_true(failures, not bool(chest_dup.get("ok", true)), "anti-abuse: 2nd weekly chest after hopping clan blocked")


func _expect_eq(failures: Array[String], actual: String, expected: String, label: String) -> void:
	if actual != expected:
		failures.append("%s -> expected '%s', got '%s'" % [label, expected, actual])


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
