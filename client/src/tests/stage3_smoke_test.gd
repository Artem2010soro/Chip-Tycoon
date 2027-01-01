extends Node
## Сквозной тест Этапа 3 (Epic 3): 100% паритет ChipCalculator+ThermalSolver <-> Python chip_validator.py,
## MarketCurve 24ч, DatacenterCalculator (боттлнеки, троттлинг, банкротство), LabProgressionCalc и AfkIncomeModal (×2).


func _ready() -> void:
	UpdateService.auto_check_enabled = false
	var failures: Array[String] = []

	# 1. Parity-тесты GDScript <-> Python chip_validator.py (4 эталонных чертежа)
	_verify_chip_parity(failures)

	# 2. Кривая устаревания Рынка 24ч и глобальный тренд 14 дней (US-302)
	_verify_market_curve(failures)

	# 3. Симуляция ЦОД: боттлнек CPU -> GPU, системный троттлинг и защита от банкротства (US-303)
	_verify_datacenter_math(failures)

	# 4. Runtime Wire-Up: окно AFK-прибыли (×2 за рекламу), блокировка/разблокировка TPU и масштабирование Лабы (US-303, US-304)
	await _verify_runtime_afk_and_lab(failures)

	if failures.is_empty():
		print("STAGE3_SMOKE_TEST_PASSED: GDScript<->Python parity, Market 24h curve, DC bottlenecks/bankruptcy, Lab tree & AFK x2 verified!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE3_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _verify_chip_parity(failures: Array[String]) -> void:
	var r1 := ChipCalculator.evaluate("CPU", 4, [
		{"x": 0, "y": 0, "module": "mem_ctrl"},
		{"x": 1, "y": 0, "module": "bus"},
		{"x": 1, "y": 1, "module": "core"},
		{"x": 2, "y": 1, "module": "cache_l1"},
		{"x": 1, "y": 2, "module": "heatsink"},
	], {})
	_expect_num(failures, float(r1["compute_score"]), 2251.4, "parity cpu_balanced compute")
	_expect_num(failures, float(r1["memory_bw_gbps"]), 398.0, "parity cpu_balanced mem")
	_expect_num(failures, float(r1["power_watts"]), 49.0, "parity cpu_balanced watts")
	_expect_num(failures, float(r1["heat_output_watts"]), 17.0, "parity cpu_balanced heat")
	_expect_num(failures, float(r1["adjacency_bonus_pct"]), 22.4, "parity cpu_balanced adj")
	_expect_num(failures, float(r1["thermal_map"]["1:1"]), 69.0, "parity cpu_balanced cell 1:1")

	var gpu_cells: Array = []
	for y in range(3):
		for x in range(4):
			gpu_cells.append({"x": x, "y": y, "module": "core"})
	var r2 := ChipCalculator.evaluate("GPU", 4, gpu_cells, {})
	_expect_num(failures, float(r2["compute_score"]), 14638.3, "parity gpu_throttled compute")
	_expect_num(failures, float(r2["power_watts"]), 484.7, "parity gpu_throttled watts")
	_expect_num(failures, float(r2["heat_output_watts"]), 431.4, "parity gpu_throttled heat")
	_expect_num(failures, float(r2["local_throttling_pct"]), 57.1, "parity gpu_throttled pct")

	var r3 := ChipCalculator.evaluate("TPU", 6, [
		{"x": 0, "y": 0, "module": "mem_ctrl"},
		{"x": 5, "y": 5, "module": "mem_ctrl"},
		{"x": 1, "y": 1, "module": "bus"},
		{"x": 2, "y": 1, "module": "core"},
		{"x": 3, "y": 1, "module": "cache_l1"},
		{"x": 2, "y": 2, "module": "cache_l2"},
		{"x": 3, "y": 2, "module": "heatsink"},
	], {"core_eff_lvl": 10, "cache_syn_lvl": 3, "undervolt_lvl": 5, "package_tdp_lvl": 4, "bus_bw_lvl": 2})
	_expect_num(failures, float(r3["compute_score"]), 20072.4, "parity tpu_lab compute")
	_expect_num(failures, float(r3["memory_bw_gbps"]), 1918.4, "parity tpu_lab mem")
	_expect_num(failures, float(r3["power_watts"]), 155.6, "parity tpu_lab watts")
	_expect_num(failures, float(r3["heat_output_watts"]), 33.7, "parity tpu_lab heat")
	_expect_num(failures, float(r3["tdp_limit_watts"]), 511.8, "parity tpu_lab tdp")
	_expect_num(failures, float(r3["thermal_map"]["1:1"]), 55.1, "parity tpu_lab cell 1:1")

	var r4 := ChipCalculator.evaluate("CPU", 5, [
		{"x": 0, "y": 0, "module": "core"},
		{"x": 4, "y": 0, "module": "core"},
		{"x": 0, "y": 4, "module": "core"},
		{"x": 2, "y": 2, "module": "mem_ctrl"},
	], {})
	_expect_num(failures, float(r4["compute_score"]), 2248.0, "parity isolated compute")
	_expect_num(failures, float(r4["adjacency_bonus_pct"]), -42.8, "parity isolated adj")
	_expect_true(failures, int(r4["isolated_blocks"]) == 4, "parity isolated_blocks == 4")


func _verify_market_curve(failures: Array[String]) -> void:
	_expect_num(failures, MarketCurve.retention_ratio(0.0), 1.0, "market 0h = 100%")
	_expect_num(failures, MarketCurve.retention_ratio(24.0), 1.0, "market 24h = 100%")
	var r48 := MarketCurve.retention_ratio(48.0)
	_expect_true(failures, r48 < 0.85 and r48 > 0.50, "market 48h decayed smoothly")
	_expect_true(failures, MarketCurve.retention_ratio(400.0) >= 0.30, "market baseline >= 30%")

	var trend := {"trend_id": "trend_ai_efficiency", "bonus_pct": 35, "target_class": "GPU"}
	var slot_fresh := {"unlocked": true, "chip_id": "c1", "chip_class": "GPU", "compute_score": 5000.0, "power_watts": 150.0, "listed_at_utc": 1000000}
	var slot_old := slot_fresh.duplicate(true)
	MarketCurve.evaluate_slot_listing(slot_fresh, trend, 1000000 + 6 * 3600)
	MarketCurve.evaluate_slot_listing(slot_old, trend, 1000000 + 60 * 3600)
	_expect_true(failures, float(slot_fresh["income_per_min"]) > float(slot_old["income_per_min"]), "fresh GPU earns more than 60h old GPU")


func _verify_datacenter_math(failures: Array[String]) -> void:
	# GPU без CPU -> сильный боттлнек CPU (85%)
	var gpu_only_dc := {
		"cpu_control_ghz": 3.0,
		"cooling_limit_kw": 10.0,
		"racks": [{
			"unlocked": true,
			"slots": [{"unlocked": true, "chip_id": "g1", "chip_class": "GPU", "compute_score": 10000.0, "power_watts": 250.0}],
		}],
	}
	var h_bneck := DatacenterCalculator.evaluate_hall(gpu_only_dc, {"farm_pct": 100, "firewall_pct": 0, "attack_pct": 0}, 10.0, 83.0, 0.0, 1000000.0)
	_expect_num(failures, float(h_bneck["cpu_bottleneck_pct"]), 85.0, "GPU without CPU triggers 85% bottleneck")

	# Перегрузка PSU -> системный троттлинг + защита от банкротства при 0% Фарма и $0 баланса
	var overloaded_dc := {
		"cpu_control_ghz": 3.0,
		"cooling_limit_kw": 2.0,
		"racks": [{
			"unlocked": true,
			"slots": [{"unlocked": true, "chip_id": "c1", "chip_class": "CPU", "compute_score": 8000.0, "power_watts": 3500.0}],
		}],
	}
	var h_bankrupt := DatacenterCalculator.evaluate_hall(overloaded_dc, {"farm_pct": 0, "firewall_pct": 100, "attack_pct": 0}, 2.0, 83.0, 0.0, 0.0)
	_expect_true(failures, float(h_bankrupt["system_throttling_pct"]) > 30.0, "PSU/cooling overload triggers systemic throttling")
	_expect_true(failures, bool(h_bankrupt["power_saving_active"]), "0% farm + $0 money activates bankruptcy power saving")
	_expect_true(failures, float(h_bankrupt["net_income_per_min"]) >= 0.0, "bankruptcy protection prevents negative net balance")


func _verify_runtime_afk_and_lab(failures: Array[String]) -> void:
	# Запишем сейв с last_claim_utc = now - 3600 (1 час оффлайн) для проверки реального всплытия AfkIncomeModal
	var now_utc := int(Time.get_unix_time_from_system())
	var seeded := MockSeedData.create_default_state(now_utc)
	seeded["economy"]["last_claim_utc"] = now_utc - 3600
	var f := FileAccess.open(LocalMockGateway.SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(seeded))
		f = null

	BackendGateway.use_local_mock()
	GameState.bootstrap()
	await get_tree().process_frame

	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	var afk_net := float(GameState.pending_afk_report.get("net_earned", 0.0))
	_expect_true(failures, afk_net > 0.0, "pending_afk_report populated after 1h offline")

	var money_before_afk := float(GameState.currencies.get("money", 0.0))
	var afk_claim := GameState.claim_afk_income(true)
	_expect_true(failures, bool(afk_claim.get("ok", false)), "claim_afk_income x2 ok")
	_expect_true(failures, float(GameState.currencies.get("money", 0.0)) >= money_before_afk + afk_net * 1.99, "AFK x2 doubled payout")
	_expect_true(failures, GameState.pending_afk_report.is_empty(), "pending_afk_report cleared after claim")

	# Проверка блокировки неизученного TPU до завершения Лаборатории
	var tpu_bp := {"chip_class": "TPU", "model_name": "LOCKED-T1", "grid_size": 4, "cells": [{"x": 1, "y": 1, "module": "core"}]}
	var locked_try := GameState.fabricate_chip(tpu_bp, "datacenter")
	_expect_true(failures, not bool(locked_try.get("ok", true)), "TPU fabrication blocked before Lab research")

	# Завершаем активное бесконечное исследование в Слоте 1 -> проверяем рост цены и времени
	var inf_cost_before := 0.0
	for t in GameState.laboratory.get("technologies", []):
		if str(t.get("tech_id", "")) == "tech_inf_cores":
			inf_cost_before = float(t.get("cost_money", 0.0))
	var fin_inf := GameState.speedup_lab_research(1, "crystals")
	_expect_true(failures, bool(fin_inf.get("ok", false)), "completed infinite core research")
	for t in GameState.laboratory.get("technologies", []):
		if str(t.get("tech_id", "")) == "tech_inf_cores":
			_expect_true(failures, float(t.get("cost_money", 0.0)) > inf_cost_before, "infinite research cost scaled up")

	# Изучаем и завершаем TPU -> теперь выпуск TPU разрешён!
	GameState.start_lab_research("tech_tpu_arch")
	GameState.speedup_lab_research(1, "crystals")
	var unlocked_try := GameState.fabricate_chip(tpu_bp, "datacenter")
	_expect_true(failures, bool(unlocked_try.get("ok", false)), "TPU fabrication succeeds after Lab unlock")


func _expect_num(failures: Array[String], actual: float, expected: float, label: String) -> void:
	if absf(actual - expected) > 0.11:
		failures.append("%s -> expected %.1f, got %.1f" % [label, expected, actual])


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
