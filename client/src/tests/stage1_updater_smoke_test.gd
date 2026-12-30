extends Node
## Сквозной smoke-тест US-104: SemVer 2.0.0, парсер релизов GitHub, загрузка в user://updates, SHA-256, установка и автоудаление APK.


func _ready() -> void:
	UpdateService.auto_check_enabled = false
	await get_tree().process_frame
	var failures: Array[String] = []

	# 1. Сравнение версий SemVer 2.0.0 (включая предрелизы -dev.N и -rc.N)
	_expect_true(failures, SemVer.is_newer("0.1.0-dev.3", "0.1.0-dev.2"), "dev.3 > dev.2")
	_expect_true(failures, SemVer.is_newer("0.1.0-dev.10", "0.1.0-dev.2"), "dev.10 > dev.2 numeric")
	_expect_true(failures, SemVer.is_newer("0.1.0-rc.1", "0.1.0-dev.10"), "rc.1 > dev.10")
	_expect_true(failures, SemVer.is_newer("0.1.0", "0.1.0-rc.1"), "0.1.0 > 0.1.0-rc.1")
	_expect_eq(failures, str(SemVer.compare("v0.1.0-dev.2+sha.abc", "0.1.0-dev.2")), "0", "build metadata ignored")
	_expect_eq(failures, SemVer.detect_channel("0.1.0-dev.2"), "dev", "detect_channel dev")
	_expect_eq(failures, SemVer.detect_channel("1.0.0"), "stable", "detect_channel stable")

	# 2. Парсинг update-manifest.json и GitHub Releases API
	var manifest_json := JSON.stringify({
		"version": "0.1.0-dev.9",
		"tag": "v0.1.0-dev.9",
		"channel": "dev",
		"apk_name": "ChipTycoon-v0.1.0-dev.9.apk",
		"apk_url": "https://github.com/Artem2010soro/Chip-Tycoon/releases/download/v0.1.0-dev.9/ChipTycoon-v0.1.0-dev.9.apk",
		"apk_size_bytes": 4096,
	})
	var parsed_manifest := GithubReleaseParser.parse_cdn_manifest(manifest_json)
	_expect_eq(failures, str(parsed_manifest.get("version")), "0.1.0-dev.9", "CDN manifest parsed")

	var api_json := JSON.stringify([
		{
			"tag_name": "v0.1.0-dev.5",
			"draft": false,
			"prerelease": true,
			"body": "Dev 5 build",
			"assets": [{"name": "ChipTycoon-v0.1.0-dev.5.apk", "browser_download_url": "https://example.com/dev5.apk", "size": 2048}],
		},
		{
			"tag_name": "v0.1.0",
			"draft": false,
			"prerelease": false,
			"body": "Stable 0.1.0",
			"assets": [{"name": "ChipTycoon-v0.1.0.apk", "browser_download_url": "https://example.com/stable.apk", "size": 2048}],
		},
	])
	var best_dev := GithubReleaseParser.select_best_from_releases_api(api_json, "dev")
	_expect_eq(failures, str(best_dev.get("version")), "0.1.0", "0.1.0 > 0.1.0-dev.5 on dev channel")
	var best_stable := GithubReleaseParser.select_best_from_releases_api(api_json, "stable")
	_expect_eq(failures, str(best_stable.get("version")), "0.1.0", "stable ignores prerelease")

	# 3. Автоматическое удаление уже установленного APK и битых .part файлов при старте
	var old_apk := "user://updates/ChipTycoon-v0.1.0-dev.1.apk"
	var stale_part := "user://updates/interrupted.apk.part"
	_write_dummy_bytes(old_apk, 2048)
	_write_dummy_bytes(stale_part, 512)
	_expect_true(failures, FileAccess.file_exists(old_apk), "old installer created in user://updates")

	var deleted_on_boot := UpdateService.cleanup_installer_files(false)
	_expect_true(failures, deleted_on_boot >= 2, "old installer & .part automatically deleted")
	_expect_true(failures, not FileAccess.file_exists(old_apk), "old APK gone from user://updates")
	_expect_true(failures, not FileAccess.file_exists(stale_part), "stale .part gone from user://updates")

	# 4. Проверка UI (TopHud + UpdateModal), проверки SHA-256, запуска установки и очистки установщика
	var shell_packed: PackedScene = load("res://src/ui/shell/app_shell.tscn")
	var shell: AppShell = shell_packed.instantiate()
	add_child(shell)
	await get_tree().process_frame

	var future_apk := "user://updates/ChipTycoon-v9.9.9-dev.1.apk"
	_write_dummy_bytes(future_apk, 4096)
	var sha := FileAccess.get_sha256(future_apk)

	UpdateService.apply_release_candidate({
		"version": "9.9.9-dev.1",
		"tag": "v9.9.9-dev.1",
		"channel": "dev",
		"apk_name": "ChipTycoon-v9.9.9-dev.1.apk",
		"apk_url": "https://github.com/Artem2010soro/Chip-Tycoon/releases/download/v9.9.9-dev.1/ChipTycoon-v9.9.9-dev.1.apk",
		"apk_sha256": sha,
		"apk_size_bytes": 4096,
		"release_notes": "Smoke test future release",
	})
	_expect_eq(failures, str(UpdateService.status), str(UpdateService.Status.UPDATE_AVAILABLE), "status is UPDATE_AVAILABLE")

	EventBus.modal_requested.emit("update", {})
	await get_tree().process_frame

	UpdateService.start_download_and_install()
	_expect_eq(failures, str(UpdateService.status), str(UpdateService.Status.INSTALLING), "verified SHA-256 and launched installer")
	_expect_true(failures, FileAccess.file_exists(UpdateService.PENDING_META_PATH), "pending_install.json recorded")

	# Финальная очистка установщика (0 байт в user://updates)
	UpdateService.cleanup_installer_files(true)
	_expect_eq(failures, str(UpdateService.get_cached_installer_size_bytes()), "0", "0 bytes left in user://updates after cleanup")
	_expect_true(failures, not FileAccess.file_exists(future_apk), "future APK deleted after cleanup")

	if failures.is_empty():
		print("STAGE1_UPDATER_SMOKE_TEST_PASSED: GitHub self-updater, SHA-256, and APK cleanup verified!")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("STAGE1_UPDATER_SMOKE_TEST_FAIL: " + f)
		get_tree().quit(1)


func _write_dummy_bytes(path: String, byte_count: int) -> void:
	var buf := PackedByteArray()
	buf.resize(byte_count)
	for i in range(byte_count):
		buf[i] = i % 251
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(buf)


func _expect_eq(failures: Array[String], actual: String, expected: String, label: String) -> void:
	if actual != expected:
		failures.append("%s -> expected '%s', got '%s'" % [label, expected, actual])


func _expect_true(failures: Array[String], cond: bool, label: String) -> void:
	if not cond:
		failures.append("%s -> expected true, got false" % label)
