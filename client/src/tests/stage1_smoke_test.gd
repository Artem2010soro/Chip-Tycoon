extends Node
## Сквозной smoke-тест Этапа 1 (Runtime Wire-Up): UI-Kit + Профиль, Лидерборды, Настройки, Магазин и Задания.


func _ready() -> void:
	# Сбросим локальный сейв в чистый дефолтный стейт для детерминированной проверки всех сценариев
	if FileAccess.file_exists(LocalMockGateway.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LocalMockGateway.SAVE_PATH))
	BackendGateway.use_local_mock()
	GameState.bootstrap()

	await get_tree().process_frame
	var failures: Array[String] = []

	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	# 1. Профиль и логика смены имени (1-я бесплатно, 2-я за 50 кристаллов)
	EventBus.modal_requested.emit("profile", {})
	await get_tree().process_frame

	var start_crystals := int(GameState.currencies.get("crystals", 0))
	var r1 := GameState.rename_player("ChipMaster")
	_expect_eq(failures, str(r1.get("ok")), "true", "first rename ok")
	_expect_eq(failures, str(GameState.profile.get("nickname")), "ChipMaster", "nickname changed to ChipMaster")
	_expect_eq(failures, str(GameState.currencies.get("crystals")), str(start_crystals), "first rename is free")

	var r2 := GameState.rename_player("Asortini")
	_expect_eq(failures, str(r2.get("ok")), "true", "second rename ok")
	_expect_eq(failures, str(GameState.currencies.get("crystals")), str(start_crystals - 50), "second rename costs 50 crystals")

	# 2. Переход в Таблицы лидеров и проверка всех 4 мировых рейтингов
	EventBus.modal_requested.emit("leaderboards", {"return_to": "profile"})
	await get_tree().process_frame

	for board_key in ["best_chip", "dc_power", "hack_rating", "clan_power"]:
		var lb_resp := GameState.fetch_leaderboard(board_key)
		_expect_eq(failures, str(lb_resp.get("ok")), "true", "leaderboard %s ok" % board_key)
		var entries: Array = lb_resp.get("data", {}).get("entries", [])
		_expect_true(failures, entries.size() >= 5, "leaderboard %s has entries" % board_key)

	# 3. Окно Настроек: слайдеры, экономия заряда 30 FPS и бонус сообщества +10 кристаллов
	EventBus.modal_requested.emit("settings", {"return_to": "profile"})
	await get_tree().process_frame

	GameState.update_settings({"music_volume": 65, "notify_timers": false})
	_expect_eq(failures, str(GameState.settings.get("music_volume")), "65", "music volume persisted")
	_expect_eq(failures, str(GameState.settings.get("notify_timers")), "false", "notify_timers toggled")

	var before_comm := int(GameState.currencies.get("crystals", 0))
	var comm_resp := GameState.claim_community_reward()
	_expect_eq(failures, str(comm_resp.get("ok")), "true", "community reward claimed")
	_expect_eq(failures, str(GameState.currencies.get("crystals")), str(before_comm + 10), "+10 crystals granted")

	# 4. Окно Магазина, покупка и применение скина, получение награды за ежедневное задание
	EventBus.modal_requested.emit("shop", {"tab": "cosmetics"})
	await get_tree().process_frame

	var skin_buy := GameState.purchase_shop_offer("skin_chip_obsidian")
	_expect_eq(failures, str(skin_buy.get("ok")), "true", "bought skin_chip_obsidian")
	_expect_eq(failures, str(GameState.shop.get("equipped_chip_skin")), "skin_chip_obsidian", "skin auto-equipped")

	var skin_equip := GameState.equip_cosmetic("skin_chip_default")
	_expect_eq(failures, str(skin_equip.get("ok")), "true", "re-equipped default skin")
	_expect_eq(failures, str(GameState.shop.get("equipped_chip_skin")), "skin_chip_default", "default skin active")

	EventBus.modal_requested.emit("quests", {})
	await get_tree().process_frame

	var before_tp := int(GameState.currencies.get("tech_points", 0))
	var q_claim := GameState.claim_daily_quest("q_check_leaderboards")
	_expect_eq(failures, str(q_claim.get("ok")), "true", "daily quest q_check_leaderboards claimed")
	_expect_true(failures, int(GameState.currencies.get("tech_points", 0)) > before_tp, "tech points increased from quest")

	if failures.is_empty():
		print("STAGE1_SMOKE_TEST_PASSED: All UI-Kit, Modals, and Gateway checks succeeded!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE1_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _expect_eq(failures: Array[String], actual: String, expected: String, label: String) -> void:
	if actual != expected:
		failures.append("%s -> expected '%s', got '%s'" % [label, expected, actual])


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
