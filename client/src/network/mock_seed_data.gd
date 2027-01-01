class_name MockSeedData
extends RefCounted
## Начальные мок-данные профиля, магазина, скинов, заданий и генератор 4 таблиц лидеров (Этапы 1–2).

const MockStage2SeedScript = preload("res://src/network/mock_stage2_seed.gd")


static func create_default_state(now_utc: int) -> Dictionary:
	var base := {
		"profile": {
			"player_id": "cxvErZf4qtQ33aAMbbjuVb6dcp8s",
			"nickname": "Asortini",
			"free_rename_available": true,
			"rename_cost_crystals": 50,
			"country_code": "RU",
			"country_name": "РОССИЯ",
			"clan_tag": "HESH",
			"clan_name": "RUSSIA",
			"tech_node_label": "7NM",
			"chip_slot_summary": "ЧИП 3 ИЗ 4",
			"datacenter_power": 14200.0,
			"best_chip_score": 9580.0,
			"hack_rating": 1484,
			"created_at_label": "дек. 2026 г.",
			"stats": {
				"best_chip_score": 9580.0,
				"datacenter_power": 14200.0,
				"total_money_earned": 890000000.0,
				"chips_released": 64,
				"max_tech_node": "7NM",
				"playtime_seconds": 19740,
				"researches_completed": 111,
				"started_at_label": "дек. 2026",
			},
			"world_ranks": {
				"hack_rank": 1185,
				"hack_top_pct": 2,
				"best_chip_rank": 15790,
				"best_chip_top_pct": 5,
				"dc_power_rank": 8420,
				"dc_power_top_pct": 4,
				"clan_rank": 42,
				"clan_top_pct": 1,
			},
		},
		"currencies": {
			"money": 9660000000.0,
			"crystals": 251,
			"tech_points": 35,
		},
		"economy": {
			"gross_income_per_min": 91500000.0,
			"electricity_cost_per_min": 8500000.0,
			"net_income_per_min": 83000000.0,
			"boost_multiplier": 2.0,
			"boost_seconds_left": 421,
			"power_used_kw": 4.7,
			"power_limit_kw": 6.7,
			"hall_temp_c": 77.0,
			"throttle_temp_c": 83.0,
			"power_saving_active": false,
			"allocation": {"farm_pct": 65, "firewall_pct": 20, "attack_pct": 15},
			"last_claim_utc": now_utc,
		},
		"settings": {
			"music_volume": 30,
			"sfx_volume": 30,
			"haptics_enabled": true,
			"battery_saver": false,
			"notifications_enabled": true,
			"notify_daily": true,
			"notify_timers": true,
			"notify_clan": true,
			"language": "RU",
			"cloud_linked": false,
			"community_reward_claimed": false,
			"update_channel": "dev",
		},
		"shop": {
			"equipped_chip_skin": "skin_chip_default",
			"equipped_rack_skin": "skin_rack_default",
			"offers": [
				{
					"id": "ad_boost_x2",
					"kind": "ad_boost",
					"title": "БУСТ ПРОФИТА ×2",
					"subtitle": "РЕКЛАМНЫЙ БОНУС · +15 МИН К ТАЙМЕРУ",
					"reward_text": "×2 ДОХОД ЦОД",
					"price_label": "▶ РЕКЛАМА (0 💎)",
					"cost_crystals": 0,
					"money_grant": 0.0,
					"crystals_grant": 0,
					"boost_sec_grant": 900,
				},
				{
					"id": "cash_pack_small",
					"kind": "currency_exchange",
					"title": "ТРАНШ ИНВЕСТОРА",
					"subtitle": "МГНОВЕННЫЙ ОБМЕН КРИСТАЛЛОВ НА ВАЛЮТУ",
					"reward_text": "+$1.50B",
					"price_label": "💎 40",
					"cost_crystals": 40,
					"money_grant": 1500000000.0,
					"crystals_grant": 0,
					"boost_sec_grant": 0,
				},
				{
					"id": "cash_pack_mega",
					"kind": "currency_exchange",
					"title": "ВЕНЧУРНЫЙ ФОНД ИИ",
					"subtitle": "КРУПНЫЙ КАПИТАЛ ДЛЯ АПГРЕЙДА ЦОД И ЛАБЫ",
					"reward_text": "+$6.50B",
					"price_label": "💎 150",
					"cost_crystals": 150,
					"money_grant": 6500000000.0,
					"crystals_grant": 0,
					"boost_sec_grant": 0,
				},
				{
					"id": "iap_crystals_200",
					"kind": "iap",
					"title": "КОНТЕЙНЕР КРИСТАЛЛОВ",
					"subtitle": "STORE BILLING · ВЕРИФИКАЦИЯ ЧЕКА S2S",
					"reward_text": "+200 💎",
					"price_label": "STORE +200 💎",
					"cost_crystals": 0,
					"money_grant": 0.0,
					"crystals_grant": 200,
					"boost_sec_grant": 0,
				},
				{
					"id": "iap_crystals_600",
					"kind": "iap",
					"title": "КРЕМНИЕВЫЙ РЕЗЕРВ",
					"subtitle": "STORE BILLING · ВЕРИФИКАЦИЯ ЧЕКА S2S",
					"reward_text": "+600 💎",
					"price_label": "STORE +600 💎",
					"cost_crystals": 0,
					"money_grant": 0.0,
					"crystals_grant": 600,
					"boost_sec_grant": 0,
				},
			],
			"cosmetics": [
				{
					"id": "skin_chip_default",
					"slot": "chip",
					"title": "КРЕМНИЙ STANDARD",
					"subtitle": "БАЗОВЫЙ ТЕХНИЧЕСКИЙ КОРПУС ЧИПА",
					"cost_crystals": 0,
					"owned": true,
				},
				{
					"id": "skin_chip_obsidian",
					"slot": "chip",
					"title": "OBSIDIAN CARBON",
					"subtitle": "КОРПУС ЧИПА · МАТОВЫЙ ГРАФИТ И ЦИАН",
					"cost_crystals": 80,
					"owned": false,
				},
				{
					"id": "skin_rack_default",
					"slot": "rack",
					"title": "СТОЙКА INDUSTRIAL",
					"subtitle": "СТАНДАРТНОЕ ШАССИ СЕРВЕРНОГО ЗАЛА",
					"cost_crystals": 0,
					"owned": true,
				},
				{
					"id": "skin_rack_cryo",
					"slot": "rack",
					"title": "CRYO NEON BLADE",
					"subtitle": "ОФОРМЛЕНИЕ СТОЕК ЦОД · КРИО-ПОДСВЕТКА",
					"cost_crystals": 120,
					"owned": false,
				},
			],
			"daily_quests": [
				{
					"id": "q_collect_income",
					"title": "СИНХРОНИЗАЦИЯ ПОТОКА ЦОД",
					"subtitle": "Получить пассивный доход от серверного зала",
					"progress": 1,
					"target": 1,
					"reward_crystals": 15,
					"reward_tech_points": 5,
					"claimed": false,
				},
				{
					"id": "q_check_leaderboards",
					"title": "АНАЛИЗ КОНКУРЕНТОВ",
					"subtitle": "Открыть глобальные таблицы лидеров",
					"progress": 0,
					"target": 1,
					"reward_crystals": 10,
					"reward_tech_points": 3,
					"claimed": false,
				},
				{
					"id": "q_release_chips",
					"title": "СЕРИЙНЫЙ ВЫПУСК КРИСТАЛЛОВ",
					"subtitle": "Спроектировать и выпустить 3 новых чипа",
					"progress": 1,
					"target": 3,
					"reward_crystals": 25,
					"reward_tech_points": 10,
					"claimed": false,
				},
				{
					"id": "q_pvp_hacks",
					"title": "АУДИТ FIREWALL (PVP)",
					"subtitle": "Провести 2 тактических взлома вражеских ЦОД",
					"progress": 0,
					"target": 2,
					"reward_crystals": 20,
					"reward_tech_points": 12,
					"claimed": false,
				},
				{
					"id": "q_watch_ads",
					"title": "ИНВЕСТИЦИОННЫЙ ПАРТНЁР",
					"subtitle": "Активировать любой бонус Rewarded Ad",
					"progress": 0,
					"target": 1,
					"reward_crystals": 15,
					"reward_tech_points": 5,
					"claimed": false,
				},
			],
		},
		"notifications": {
			"market": "emerald",
			"chip_designer": "cyan",
			"datacenter": "",
			"laboratory": "emerald",
			"pvp": "",
			"clans": "emerald",
		},
	}
	var stage2 := MockStage2SeedScript.create_sections(now_utc)
	for key in stage2.keys():
		base[key] = stage2[key]
	return base


static func build_leaderboard(board_type: String, profile: Dictionary) -> Dictionary:
	var nick := str(profile.get("nickname", "Asortini"))
	var clan_tag := str(profile.get("clan_tag", "HESH"))
	var clan_name := str(profile.get("clan_name", "RUSSIA"))
	var ranks: Dictionary = profile.get("world_ranks", {})

	var title := "ЛУЧШИЙ ЧИП МИРА"
	var seeds: Array[Dictionary] = []
	var player_rank := int(ranks.get("best_chip_rank", 15790))
	var player_score := float(profile.get("best_chip_score", 9580.0))
	var is_integer_board := false

	match board_type:
		"dc_power":
			title = "ОБЩАЯ МОЩНОСТЬ ЦОД"
			player_rank = int(ranks.get("dc_power_rank", 8420))
			player_score = float(profile.get("datacenter_power", 14200.0))
			seeds = [
				{"name": "SiliconGod", "tag": "NVDA", "score": 4820000.0},
				{"name": "TensorLord", "tag": "CORE", "score": 3950000.0},
				{"name": "CryoArchitect", "tag": "ZERO", "score": 3410000.0},
				{"name": "WaferKing", "tag": "TSMC", "score": 2890000.0},
				{"name": "VoltMaster", "tag": "GRID", "score": 2140000.0},
				{"name": "BusOverclock", "tag": "HESH", "score": 1750000.0},
				{"name": "Node2nm", "tag": "ASML", "score": 1420000.0},
				{"name": "RackCommander", "tag": "APEX", "score": 980000.0},
			]
		"hack_rating":
			title = "РЕЙТИНГ ВЗЛОМОВ ЦОД (ELO)"
			player_rank = int(ranks.get("hack_rank", 1185))
			player_score = float(profile.get("hack_rating", 1484))
			is_integer_board = true
			seeds = [
				{"name": "ZeroDayGhost", "tag": "ROOT", "score": 3140.0},
				{"name": "KernelPanic", "tag": "VOID", "score": 2985.0},
				{"name": "FirewallBreaker", "tag": "CORE", "score": 2890.0},
				{"name": "PacketStorm", "tag": "NVDA", "score": 2742.0},
				{"name": "ExploitCrafter", "tag": "HESH", "score": 2618.0},
				{"name": "CipheredBus", "tag": "ZERO", "score": 2504.0},
				{"name": "IceWall", "tag": "APEX", "score": 2390.0},
				{"name": "DeepProbe", "tag": "GRID", "score": 2275.0},
			]
		"clan_power":
			title = "СИЛА ДАТА-ЦЕНТРА КЛАНА"
			player_rank = int(ranks.get("clan_rank", 42))
			player_score = 412000.0
			seeds = [
				{"name": "APEX SILICON", "tag": "NVDA", "score": 68400000.0},
				{"name": "QUANTUM FOUNDRY", "tag": "ASML", "score": 59200000.0},
				{"name": "CRYO CLUSTER", "tag": "ZERO", "score": 51700000.0},
				{"name": "TENSOR SYNDICATE", "tag": "CORE", "score": 44300000.0},
				{"name": "DARK FIBER", "tag": "ROOT", "score": 38900000.0},
				{"name": "HIGH VOLTAGE", "tag": "GRID", "score": 31500000.0},
				{"name": "WAFER LABS", "tag": "TSMC", "score": 26800000.0},
				{"name": "OVERCLOCK UNION", "tag": "APEX", "score": 21400000.0},
			]
		_:
			title = "МАКСИМАЛЬНАЯ МОЩНОСТЬ ЧИПА"
			seeds = [
				{"name": "LithoMaster", "tag": "ASML", "score": 945000.0},
				{"name": "TensorLord", "tag": "CORE", "score": 882000.0},
				{"name": "SiliconGod", "tag": "NVDA", "score": 819000.0},
				{"name": "CacheArchitect", "tag": "TSMC", "score": 744000.0},
				{"name": "CryoDie", "tag": "ZERO", "score": 691000.0},
				{"name": "DieShrink2nm", "tag": "HESH", "score": 615000.0},
				{"name": "ClockMultiplier", "tag": "GRID", "score": 558000.0},
				{"name": "MatrixEngine", "tag": "APEX", "score": 497000.0},
			]

	var entries: Array[Dictionary] = []
	for i in range(seeds.size()):
		var row := seeds[i]
		entries.append({
			"rank": i + 1,
			"display_name": str(row["name"]),
			"clan_tag": str(row["tag"]),
			"score": float(row["score"]),
			"is_player": false,
		})

	var player_display := clan_name if board_type == "clan_power" else nick
	return {
		"board_type": board_type,
		"title": title,
		"is_integer_score": is_integer_board,
		"entries": entries,
		"player_entry": {
			"rank": player_rank,
			"display_name": player_display,
			"clan_tag": clan_tag,
			"score": player_score,
			"is_player": true,
		},
	}
