extends Node
## Интеграционный smoke-тест Этапа 6 (US-601, US-602):
## 1) Паритет ProgressionBalanceCalc (14NM..2NM, ROI, советник фаз), подложка 7x7 и GPU-шейдер thermal_vision.gdshader;
## 2) Процедурный аудио-синтезатор AudioHaptics + SynthSoundBank и режим 30 FPS Battery Saver;
## 3) Открытые шрифты SIL OFL 1.1 (TechMono + TechUI) и MobileSdkBridge (Ads, Billing verify-iap, Push-таймеры Лабы);
## 4) client-perf-audit: отключение _process скрытых вкладок AppShell и пул из 15 строк LeaderboardsModal для Топ-100.

const ProgressionBalanceScript = preload("res://src/domain/calculators/progression_balance_calc.gd")
const AppShellScene = preload("res://src/ui/shell/app_shell.tscn")
const LeaderboardsModalScript = preload("res://src/ui/modals/leaderboards_modal.gd")
const ChipGridCanvasScript = preload("res://src/ui/screens/chip_designer/chip_grid_canvas.gd")

var _failures: Array[String] = []


func _ready() -> void:
	DirAccess.remove_absolute("user://local_mock_state_v1.json")
	BackendGateway.use_local_mock()
	GameState.bootstrap()

	_test_progression_balance_parity()
	_test_ofl_fonts_and_audio_synth()
	_test_7x7_thermal_shader_and_app_shell_perf()
	_test_mobile_sdk_bridge_local_and_online()

	if not _failures.is_empty():
		for msg in _failures:
			push_error("STAGE6_SMOKE_FAIL: " + msg)
		get_tree().quit(1)
		return

	print("STAGE6_SMOKE_OK: progression 14NM->2NM, 7x7 thermal shader, SIL OFL fonts, SynthSoundBank, MobileSdkBridge & perf audit verified.")
	get_tree().quit(0)


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _test_progression_balance_parity() -> void:
	_assert_true(ProgressionBalanceScript.resolve_tech_node_label(4, ["CPU"]) == "14NM", "4x4 CPU -> 14NM")
	_assert_true(ProgressionBalanceScript.resolve_tech_node_label(5, ["CPU", "GPU"]) == "7NM", "5x5 GPU -> 7NM")
	_assert_true(ProgressionBalanceScript.resolve_tech_node_label(6, ["CPU", "GPU"]) == "5NM", "6x6 GPU -> 5NM")
	_assert_true(ProgressionBalanceScript.resolve_tech_node_label(7, ["CPU", "GPU"]) == "3NM", "7x7 GPU -> 3NM")
	_assert_true(ProgressionBalanceScript.resolve_tech_node_label(7, ["CPU", "GPU", "TPU"]) == "2NM", "7x7 TPU -> 2NM")

	var mkt_roi := ProgressionBalanceScript.estimate_chip_payback_minutes(340000000.0, 14000.0, "market", 65, 35)
	var dc_roi := ProgressionBalanceScript.estimate_chip_payback_minutes(340000000.0, 14000.0, "datacenter", 65, 0)
	_assert_true(is_equal_approx(mkt_roi, 6.8), "Exact market ROI parity (6.8 min)")
	_assert_true(is_equal_approx(dc_roi, 7.6), "Exact datacenter ROI parity (7.6 min)")

	var st_bn := ProgressionBalanceScript.evaluate_progression_stage(["CPU", "GPU"], 5, 16500.0, 18.4, 0.0, 12)
	_assert_true(str(st_bn.get("phase_id")) == "mid_gpu", "Midgame GPU phase detected")
	_assert_true(str(st_bn.get("advisor_code")) == "CPU_BOTTLENECK", "CPU bottleneck advisor code")


func _test_ofl_fonts_and_audio_synth() -> void:
	_assert_true(FileAccess.file_exists("res://assets/fonts/OFL.txt"), "SIL OFL.txt license file bundled")
	_assert_true(FontRegistry.get_regular() != null and FontRegistry.get_bold() != null, "TechMono SIL OFL loaded")
	_assert_true(FontRegistry.get_ui_regular() != null and FontRegistry.get_ui_bold() != null, "TechUI SIL OFL loaded")

	var before_sfx := AudioHaptics.total_sfx_played
	AudioHaptics.apply_settings({"music_volume": 25, "sfx_volume": 45, "haptics_enabled": true, "battery_saver": false})
	AudioHaptics.play_sfx("fabricate", 0)
	AudioHaptics.play_sfx("victory", 0)
	_assert_true(AudioHaptics.total_sfx_played >= before_sfx + 2, "SynthSoundBank played procedural WAV SFX")
	_assert_true(AudioHaptics.last_played_cue == "victory", "Last SFX cue tracked")

	GameState.set_battery_saver(true)
	_assert_true(Engine.max_fps == 30 and AudioHaptics.battery_saver_enabled, "Battery Saver locks 30 FPS")
	GameState.set_battery_saver(false)
	_assert_true(Engine.max_fps == 60 and not AudioHaptics.battery_saver_enabled, "Standard mode restores 60 FPS")


func _test_7x7_thermal_shader_and_app_shell_perf() -> void:
	var canvas := ChipGridCanvasScript.new()
	add_child(canvas)
	canvas.load_cells(7, [
		{"x": 0, "y": 0, "module": "mem_ctrl"},
		{"x": 6, "y": 6, "module": "core"},
		{"x": 5, "y": 6, "module": "heatsink"},
	])
	canvas.set_overlays([], {"6:6": 89.5, "5:6": 48.0})
	canvas.set_thermal_mode(true)
	_assert_true(canvas.grid_size == 7, "ChipGridCanvas supports 7x7 endgame die")
	_assert_true(canvas.has_active_thermal_shader(), "GPU thermal_vision.gdshader active in thermal mode")
	_assert_true(canvas.get_thermal_texture_size() == Vector2i(7, 7), "Precomputed 7x7 ImageTexture bound to shader")
	canvas.queue_free()

	var shell: AppShell = AppShellScene.instantiate()
	add_child(shell)
	shell.switch_to_tab(EventBus.TabId.DATACENTER)
	var active_count := 0
	var disabled_count := 0
	for id in shell._screens.keys():
		var scr: Control = shell._screens[id]
		if scr.process_mode == Node.PROCESS_MODE_DISABLED:
			disabled_count += 1
		else:
			active_count += 1
	_assert_true(active_count == 1 and disabled_count == 5, "AppShell suspends _process on all 5 hidden screens")
	shell.queue_free()

	# Проверка оконного пула Топ-100 в LeaderboardsModal (не более 15 строк в дереве сцены)
	var lb := LeaderboardsModalScript.new()
	add_child(lb)
	var top100: Array = []
	for i in range(100):
		top100.append({"rank": i + 1, "display_name": "Engineer_%d" % (i + 1), "clan_tag": "CORE", "score": float(100000 - i * 500)})
	lb.set_entries_for_window_audit(top100, false)
	_assert_true(lb.get_active_pooled_row_count() == 15, "LeaderboardsModal caps Top-100 DOM to 15 pooled rows")
	lb.queue_free()


func _test_mobile_sdk_bridge_local_and_online() -> void:
	# 1. Планировщик локальных push-уведомлений Лаборатории (в начальном стейте слот #1 активен)
	MobileSdkBridge.sync_lab_timer_notifications()
	_assert_true(MobileSdkBridge.get_scheduled_notifications().size() >= 1, "Active lab research scheduled local notification")
	GameState.update_settings({"notify_timers": false})
	_assert_true(MobileSdkBridge.get_scheduled_notifications().is_empty(), "Disabling notify_timers cancels scheduled notifications")
	GameState.update_settings({"notify_timers": true})
	_assert_true(MobileSdkBridge.get_scheduled_notifications().size() >= 1, "Re-enabling notify_timers restores scheduled notification")

	# 2. Покупка IAP через MobileSdkBridge + защита от повторного начисления токена (LocalMockGateway)
	var start_crystals := int(GameState.currencies.get("crystals", 0))
	var iap_ok := MobileSdkBridge.purchase_iap("iap_crystals_200", "sbx_tok_unique_stage6_local")
	_assert_true(iap_ok.get("ok", false), "MobileSdkBridge IAP verified in LocalMockGateway")
	_assert_true(int(GameState.currencies.get("crystals", 0)) == start_crystals + 200, "200 crystals granted via IAP bridge")
	var replay := MobileSdkBridge.purchase_iap("iap_crystals_200", "sbx_tok_unique_stage6_local")
	_assert_true(not replay.get("ok", false), "Duplicate purchase_token rejected by anti-replay guard")

	# 3. Если передан CHIP_TYCOON_TEST_API_URL — проверяем тот же MobileSdkBridge против живого FastAPI сервера
	var live_url := OS.get_environment("CHIP_TYCOON_TEST_API_URL").strip_edges()
	if not live_url.is_empty():
		DirAccess.remove_absolute("user://http_session_stage6_test.json")
		BackendGateway.use_http_api(live_url, "user://http_session_stage6_test.json")
		var boot := GameState.bootstrap()
		_assert_true(boot.get("ok", false), "Online bootstrap OK in stage6_smoke_test")
		var online_crystals_before := int(GameState.currencies.get("crystals", 0))
		var live_tok := "sbx_live_tok_%d" % (Time.get_ticks_usec() % 1000000)
		var live_iap := MobileSdkBridge.purchase_iap("iap_crystals_600", live_tok)
		_assert_true(live_iap.get("ok", false), "MobileSdkBridge IAP verified by live FastAPI /monetization/verify-iap")
		_assert_true(int(GameState.currencies.get("crystals", 0)) == online_crystals_before + 600, "Live FastAPI granted +600 crystals")
		var live_replay := MobileSdkBridge.purchase_iap("iap_crystals_600", live_tok)
		_assert_true(not live_replay.get("ok", false), "Live FastAPI rejected replayed IAP token (409)")
