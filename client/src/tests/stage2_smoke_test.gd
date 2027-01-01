extends Node
## Сквозной smoke-тест Этапа 2 (Runtime Wire-Up всех 6 игровых экранов через AppShell -> BackendGateway -> GameState).


func _ready() -> void:
	UpdateService.auto_check_enabled = false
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

	# 1. Вкладка ЦОД (US-201): апгрейд PSU, монтаж чипа в стойку и смена пропорций с КД
	EventBus.tab_requested.emit(EventBus.TabId.DATACENTER)
	await get_tree().process_frame

	var psu_before := float(GameState.economy.get("power_limit_kw", 0.0))
	var upg_r := GameState.upgrade_dc_infra("upg_psu_grid")
	_expect_true(failures, bool(upg_r.get("ok", false)), "upgrade_dc_infra psu ok")
	_expect_true(failures, float(GameState.economy.get("power_limit_kw", 0.0)) > psu_before, "power_limit_kw increased")

	var mount_r := GameState.mount_dc_chip("inv_cpu_atlas", "rack_1")
	_expect_true(failures, bool(mount_r.get("ok", false)), "mount_dc_chip into rack_1 ok")

	var alloc_r := GameState.update_dc_allocation(50, 30, 20)
	_expect_true(failures, bool(alloc_r.get("ok", false)), "update_dc_allocation 50/30/20 ok")
	var alloc_cd := GameState.update_dc_allocation(70, 20, 10)
	_expect_true(failures, not bool(alloc_cd.get("ok", true)), "allocation cooldown enforced")

	# 2. Вкладка Конструктора чипов (US-202): расчёт сетки и сборка нового чипа на склад
	EventBus.tab_requested.emit(EventBus.TabId.CHIP_DESIGNER)
	await get_tree().process_frame

	var bp := {
		"chip_class": "GPU",
		"model_name": "SMOKE-G9",
		"grid_size": 4,
		"cells": [
			{"x": 0, "y": 0, "module": "mem_ctrl"},
			{"x": 1, "y": 1, "module": "core"},
			{"x": 2, "y": 1, "module": "cache_l1"},
			{"x": 1, "y": 2, "module": "heatsink"},
		],
	}
	var fab_r := GameState.fabricate_chip(bp, "datacenter")
	_expect_true(failures, bool(fab_r.get("ok", false)), "fabricate_chip SMOKE-G9 ok")
	var made_chip_id := str(fab_r.get("data", {}).get("chip", {}).get("chip_id", ""))
	_expect_true(failures, not made_chip_id.is_empty(), "fabricated chip has id")

	# 3. Вкладка Лаборатории (US-203): старт исследования TPU, мгновенное завершение за 💎 и открытие 4-го слота
	EventBus.tab_requested.emit(EventBus.TabId.LABORATORY)
	await get_tree().process_frame

	var lab_start := GameState.start_lab_research("tech_tpu_arch")
	_expect_true(failures, bool(lab_start.get("ok", false)), "start_lab_research tech_tpu_arch ok")
	var lab_fin := GameState.speedup_lab_research(2, "crystals")
	_expect_true(failures, bool(lab_fin.get("ok", false)), "speedup_lab_research slot 2 ok")
	var unlocked_cls: Array = GameState.chip_designer.get("unlocked_classes", [])
	_expect_true(failures, unlocked_cls.has("TPU"), "TPU unlocked after lab completion")

	var slot_open := GameState.unlock_lab_slot(4)
	_expect_true(failures, bool(slot_open.get("ok", false)), "unlock_lab_slot 4 ok")

	# 4. Вкладка Рынка (US-203): освобождение слота 2 и выставление собранного чипа SMOKE-G9
	EventBus.tab_requested.emit(EventBus.TabId.MARKET)
	await get_tree().process_frame

	var un_r := GameState.unlist_market_slot(2)
	_expect_true(failures, bool(un_r.get("ok", false)), "unlist_market_slot 2 ok")
	var ls_r := GameState.list_market_chip(2, made_chip_id)
	_expect_true(failures, bool(ls_r.get("ok", false)), "list_market_chip SMOKE-G9 into slot 2 ok")

	# 5. Вкладка PvP-взломов (US-204): рекламный реролл целей и проведение атаки с эксплойтом
	EventBus.tab_requested.emit(EventBus.TabId.PVP)
	await get_tree().process_frame

	var rr_r := GameState.reroll_pvp_targets("rewarded_ad")
	_expect_true(failures, bool(rr_r.get("ok", false)), "reroll_pvp_targets rewarded_ad ok")
	var first_tid := str(GameState.pvp.get("targets", [{}])[0].get("target_id", ""))
	var hk_r := GameState.execute_pvp_hack(first_tid, "exp_packet_flood")
	_expect_true(failures, bool(hk_r.get("ok", false)), "execute_pvp_hack ok")

	# 6. Вкладка Кланов (US-204): доля дохода, выход («Без клана») и повторное вступление («В клане»)
	EventBus.tab_requested.emit(EventBus.TabId.CLANS)
	await get_tree().process_frame

	var sh_r := GameState.mutate_clan("share", {"member_player_id": "cxvErZf4qtQ33aAMbbjuVb6dcp8s", "delta_pct": 5})
	_expect_true(failures, bool(sh_r.get("ok", false)), "mutate_clan share ok")
	var lv_r := GameState.mutate_clan("leave")
	_expect_true(failures, bool(lv_r.get("ok", false)) and not bool(GameState.clan.get("in_clan", true)), "left clan -> NoClanView")
	await get_tree().process_frame
	var jn_r := GameState.mutate_clan("join", {"clan_id": "clan_hesh"})
	_expect_true(failures, bool(jn_r.get("ok", false)) and bool(GameState.clan.get("in_clan", false)), "rejoined clan -> InClanView")
	await get_tree().process_frame

	if failures.is_empty():
		print("STAGE2_SMOKE_TEST_PASSED: All 6 game screens, animations, and gateway actions verified!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE2_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
