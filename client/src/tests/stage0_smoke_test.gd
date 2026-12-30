extends Node
## Автоматическая проверка Этапа 0: NumberFormatter, BackendGateway (идемпотентность), AppShell, 6 вкладок и модалки.


func _ready() -> void:
	await get_tree().process_frame
	var failures: Array[String] = []

	# 1. Проверка NumberFormatter по эталонам из development_plan.md
	_expect_eq(failures, NumberFormatter.format_money(9660000000.0), "$9.66B", "format_money($9.66B)")
	_expect_eq(failures, NumberFormatter.format_money(22400000.0), "$22.4M", "format_money($22.4M)")
	_expect_eq(failures, NumberFormatter.format_money(1520.0), "$1.52K", "format_money($1.52K)")
	_expect_eq(failures, NumberFormatter.format_power_kw(4.7), "4.7 kW", "format_power_kw(4.7 kW)")
	_expect_eq(failures, NumberFormatter.format_frequency_ghz(3.07), "3.07 GHz", "format_frequency_ghz(3.07 GHz)")
	_expect_eq(failures, NumberFormatter.format_compact(9580.0), "9.58K", "format_compact(9.58K)")
	_expect_eq(failures, NumberFormatter.format_temperature(77.0), "77°C", "format_temperature(77°C)")
	_expect_eq(failures, NumberFormatter.format_duration(21 * 60 + 42), "21м 42с", "format_duration(21м 42с)")

	# 2. Проверка идемпотентности LocalMockGateway по request_id
	var mock := LocalMockGateway.new()
	var fixed_req := ApiEnvelope.make_request({}, "550e8400-e29b-41d4-a716-446655440000")
	var first_resp := mock.claim_idle_income(fixed_req)
	var second_resp := mock.claim_idle_income(fixed_req)
	_expect_eq(failures, str(first_resp.get("ok")), "true", "mock response ok")
	_expect_eq(failures, str(first_resp.get("request_id")), "550e8400-e29b-41d4-a716-446655440000", "request_id preserved")
	_expect_eq(failures, JSON.stringify(first_resp), JSON.stringify(second_resp), "idempotent duplicate response")

	# 3. Проверка AppShell, переключения всех 6 вкладок и открытия модального окна
	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	_expect_eq(failures, str(GameState.active_tab), str(EventBus.TabId.DATACENTER), "default tab is DATACENTER")

	for tab_id in [
		EventBus.TabId.MARKET,
		EventBus.TabId.CHIP_DESIGNER,
		EventBus.TabId.LABORATORY,
		EventBus.TabId.PVP,
		EventBus.TabId.CLANS,
		EventBus.TabId.DATACENTER,
	]:
		EventBus.tab_requested.emit(tab_id)
		_expect_eq(failures, str(GameState.active_tab), str(tab_id), "switched to tab %d" % tab_id)

	EventBus.modal_requested.emit("profile", {})
	await get_tree().process_frame

	GameState.set_battery_saver(true)
	_expect_eq(failures, str(Engine.max_fps), "30", "battery saver caps FPS to 30")
	GameState.set_battery_saver(false)
	_expect_eq(failures, str(Engine.max_fps), "60", "normal mode restores FPS to 60")

	if failures.is_empty():
		print("STAGE0_SMOKE_TEST_PASSED: All checks succeeded!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE0_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _expect_eq(failures: Array[String], actual: String, expected: String, label: String) -> void:
	if actual != expected:
		failures.append("%s -> expected '%s', got '%s'" % [label, expected, actual])
