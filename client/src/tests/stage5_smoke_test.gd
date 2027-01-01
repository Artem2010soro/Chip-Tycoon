extends Node
## Живой End-to-End smoke-тест Этапа 5 (Epic 5):
## Клиент Godot 4.8 (AppShell + TopHud + SettingsModal + HttpApiGateway) <-> живой процесс FastAPI / Uvicorn:
## 1) Гостевой JWT-вход, Gzip-сжатие трафика, синхронизация server_utc и индикатор латентности в TopHud;
## 2) 100% оффлайн-песочница Конструктора чипов (0 HTTP-запросов при редактировании сетки и тепловизора);
## 3) Симуляция потери пакета мобильной сети + авто-ретрай HttpJsonClient без смены request_id (идемпотентный выпуск чипа);
## 4) Лаборатория (открытие TPU по server_utc), монтаж чипа в ЦОД, PvP battle_id (TTL 15м в Redis), Кланы, Лидерборды и привязка Google Play.

const TEST_SESSION_PATH := "user://stage5_e2e_session.json"


func _ready() -> void:
	UpdateService.auto_check_enabled = false
	var failures: Array[String] = []
	await _run_stage5_e2e(failures)

	# Возвращаем чистый режим для корректного завершения дерева
	BackendGateway.use_local_mock()

	if failures.is_empty():
		print("STAGE5_SMOKE_TEST_PASSED: Live FastAPI + HttpApiGateway (JWT, Gzip, request_id retry, offline Chip sandbox, Redis PvP battle_id & ZSET leaderboards) verified!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE5_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _run_stage5_e2e(failures: Array[String]) -> void:
	if FileAccess.file_exists(TEST_SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SESSION_PATH))

	var api_url := OS.get_environment("CHIP_TYCOON_TEST_API_URL").strip_edges()
	if api_url.is_empty():
		api_url = "http://127.0.0.1:18080/api/v1"

	# 1. Переключаем BackendGateway на живой сервер FastAPI и проверяем /ping + JWT bootstrap + Gzip
	BackendGateway.use_http_api(api_url, TEST_SESSION_PATH)
	var http_gw: HttpApiGateway = BackendGateway.get_adapter() as HttpApiGateway
	_expect_true(failures, http_gw != null, "BackendGateway active adapter is HttpApiGateway")

	var ping := BackendGateway.check_health()
	_expect_true(failures, bool(ping.get("ok", false)), "FastAPI /api/v1/ping healthy")

	var boot := GameState.bootstrap()
	_expect_true(failures, bool(boot.get("ok", false)), "GameState.bootstrap over HTTP + Guest JWT ok")
	_expect_true(failures, not http_gw.auth_token.is_empty(), "HttpApiGateway stored signed JWT access_token")
	_expect_true(failures, http_gw.was_last_response_gzip(), "Bootstrap payload compressed with Gzip")
	_expect_eq(failures, BackendGateway.network_status, "online", "BackendGateway network_status is online")
	await get_tree().process_frame

	# Монтируем полный AppShell (TopHud + 6 экранов + ModalLayer)
	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	# 2. Проверяем локальную оффлайн-песочницу Конструктора чипов (0 сетевых вызовов до кнопки Выпустить!)
	var req_before_sandbox := http_gw.get_total_requests_sent()
	EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER)
	await get_tree().process_frame

	var preview_cells := [
		{"x": 0, "y": 0, "module": "mem_ctrl"},
		{"x": 1, "y": 0, "module": "bus"},
		{"x": 1, "y": 1, "module": "core"},
		{"x": 2, "y": 1, "module": "cache_l1"},
		{"x": 1, "y": 2, "module": "heatsink"},
	]
	var local_eval := ChipPreviewCalc.evaluate_blueprint("GPU", 4, preview_cells, LabProgressionCalc.extract_bonuses(GameState.laboratory))
	_expect_true(failures, float(local_eval.get("compute_score", 0.0)) > 1000.0, "Offline ChipPreviewCalc works locally")
	_expect_eq(failures, str(http_gw.get_total_requests_sent()), str(req_before_sandbox), "0 HTTP requests sent during Chip Designer editing")

	# 3. Симуляция обрыва мобильной сети (1 потерянный пакет) -> авто-ретрай с тем же request_id -> выпуск подписанного чипа
	var money_before_fab := float(GameState.currencies.get("money", 0.0))
	http_gw.simulate_next_network_drops(1)
	var req_before_fab := http_gw.get_total_requests_sent()
	var fab := GameState.fabricate_chip({
		"chip_class": "GPU",
		"model_name": "NET-GPU1",
		"grid_size": 4,
		"cells": preview_cells,
	}, "datacenter")
	_expect_true(failures, bool(fab.get("ok", false)), "fabricate_chip succeeded after automatic retry on simulated packet drop")
	_expect_eq(failures, str(http_gw.get_total_requests_sent() - req_before_fab), "2", "HttpJsonClient performed 1 drop + 1 successful retry")
	var chip_dto: Dictionary = fab.get("data", {}).get("chip", {})
	_expect_true(failures, str(chip_dto.get("signature", "")).begins_with("sig_v1_"), "Server Chip Validator signed blueprint (sig_v1_*)")
	var expected_money := money_before_fab - float(fab.get("data", {}).get("fabrication_cost", 0.0))
	_expect_true(failures, absf(float(GameState.currencies.get("money", 0.0)) - expected_money) < 2.0, "Wallet debited atomically once")

	# 4. Монтаж нового чипа в стойку ЦОД и апгрейд PSU через сервер
	var mnt := GameState.mount_dc_chip(str(chip_dto.get("chip_id", "")))
	_expect_true(failures, bool(mnt.get("ok", false)), "Mounted server-signed GPU into Datacenter rack")
	var upg := GameState.upgrade_dc_infra("upg_psu_grid")
	_expect_true(failures, bool(upg.get("ok", false)), "Upgraded Datacenter PSU via FastAPI")

	# 5. Лаборатория по server_utc: старт изучения TPU и мгновенное завершение за Кристаллы
	var st_lab := GameState.start_lab_research("tech_tpu_arch")
	_expect_true(failures, bool(st_lab.get("ok", false)), "Started tech_tpu_arch on FastAPI")
	var sp_lab := GameState.speedup_lab_research(2, "crystals")
	_expect_true(failures, bool(sp_lab.get("ok", false)), "Completed tech_tpu_arch via crystals")
	_expect_true(failures, GameState.chip_designer.get("unlocked_classes", []).has("TPU"), "TPU unlocked in client GameState from server")

	# 6. PvP сессия battle_id (TTL 15 мин в Redis): старт -> восстановление после реконнекта -> проведение взлома
	var target_id := str(GameState.pvp.get("targets", [{}])[0].get("target_id", ""))
	var started_s := BackendGateway.start_pvp_session(target_id, "exp_packet_flood")
	_expect_true(failures, bool(started_s.get("ok", false)), "Created Redis pvp:battle:{battle_id} session")
	var b_id := str(started_s.get("data", {}).get("battle_id", ""))
	var recovered_s := BackendGateway.recover_pvp_session(b_id)
	_expect_true(failures, bool(recovered_s.get("ok", false)), "Recovered active PvP battle_id from Redis")
	_expect_true(failures, int(recovered_s.get("data", {}).get("ttl_seconds_left", 0)) > 0, "Redis battle_id TTL > 0")

	var hack_r := GameState.execute_pvp_hack(target_id, "exp_packet_flood")
	_expect_true(failures, bool(hack_r.get("ok", false)), "Completed authoritative PvP hack using battle_id")
	_expect_eq(failures, str(GameState.pvp.get("last_battle", {}).get("battle_id", "")), b_id, "Battle report matches Redis battle_id")

	# 7. Лидерборды из Redis Sorted Sets, сундук Клана Топ-3 и привязка облачного аккаунта в Настройках
	var lb_r := GameState.fetch_leaderboard("best_chip")
	_expect_true(failures, bool(lb_r.get("ok", false)), "Fetched Redis Sorted Set leaderboard best_chip")
	_expect_true(failures, lb_r.get("data", {}).get("entries", []).size() >= 5, "Leaderboard returned ranked entries")

	var chest_r := GameState.mutate_clan("claim_chest")
	_expect_true(failures, bool(chest_r.get("ok", false)), "Claimed weekly Top-3 clan chest on server")

	EventBus.modal_requested.emit("settings", {})
	await get_tree().process_frame
	var bind_r := GameState.bind_cloud_account("google", "gp_stage5_smoke_oauth_token")
	_expect_true(failures, bool(bind_r.get("ok", false)), "Bound Google Play account via /auth/bind-platform")
	_expect_true(failures, bool(GameState.settings.get("cloud_linked", false)), "cloud_linked=true reflected in Settings")


func _expect_eq(failures: Array[String], actual: String, expected: String, label: String) -> void:
	if actual != expected:
		failures.append("%s -> expected '%s', got '%s'" % [label, expected, actual])


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
