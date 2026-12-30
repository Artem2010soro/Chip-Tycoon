extends Node
## Сервис самообновления игры с GitHub Releases (Autoload: UpdateService).
## Загружает новый APK потоково в системную папку user://updates/, проверяет SHA-256,
## запускает системный установщик Android и автоматически удаляет установочный APK после обновления.

const SemVerScript = preload("res://src/domain/calculators/semver.gd")
const GithubReleaseParserScript = preload("res://src/network/github_release_parser.gd")
const AndroidApkInstallerScript = preload("res://src/network/android_apk_installer.gd")
const UpdateCacheStoreScript = preload("res://src/network/update_cache_store.gd")

const UPDATES_DIR := UpdateCacheStoreScript.UPDATES_DIR
const PENDING_META_PATH := UpdateCacheStoreScript.PENDING_META_PATH

const MANIFEST_URLS := {
	"dev": "https://github.com/Artem2010soro/Chip-Tycoon/releases/download/channel-dev/update-manifest.json",
	"stable": "https://github.com/Artem2010soro/Chip-Tycoon/releases/download/channel-stable/update-manifest.json",
}
const RELEASES_API_URL := "https://api.github.com/repos/Artem2010soro/Chip-Tycoon/releases?per_page=10"

enum Status {
	IDLE,
	CHECKING,
	UP_TO_DATE,
	UPDATE_AVAILABLE,
	DOWNLOADING,
	VERIFYING,
	NEED_PERMISSION,
	READY_TO_INSTALL,
	INSTALLING,
	ERROR,
}

var status: Status = Status.IDLE
var channel: String = "dev"
var remote_release: Dictionary = {}
var downloaded_apk_path: String = ""
var downloaded_bytes: int = 0
var total_bytes: int = 0
var status_message: String = "Готов к проверке обновлений"
var last_cleanup_count: int = 0
var auto_check_enabled: bool = true

var _meta_http: HTTPRequest
var _download_http: HTTPRequest
var _part_file_path: String = ""
var _using_fallback_api: bool = false
var _waiting_for_permission: bool = false


func _ready() -> void:
	set_process(false)
	UpdateCacheStoreScript.ensure_dir()
	channel = SemVerScript.detect_channel(get_current_version())
	if GameState.settings.has("update_channel"):
		channel = str(GameState.settings["update_channel"])

	# Автоматическое удаление уже установленных или устаревших APK-установщиков при старте игры
	cleanup_installer_files(false)
	_setup_http_nodes()

	if auto_check_enabled and DisplayServer.get_name() != "headless":
		get_tree().create_timer(1.8).timeout.connect(_on_startup_auto_check)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		cleanup_installer_files(false)
		if _waiting_for_permission and not downloaded_apk_path.is_empty() and FileAccess.file_exists(downloaded_apk_path):
			if AndroidApkInstallerScript.can_request_package_installs():
				_waiting_for_permission = false
				install_downloaded_update()


func _process(_delta: float) -> void:
	if status != Status.DOWNLOADING or _download_http == null:
		set_process(false)
		return
	downloaded_bytes = _download_http.get_downloaded_bytes()
	var body_total := _download_http.get_body_size()
	if body_total > 0:
		total_bytes = body_total
	var pct := (float(downloaded_bytes) * 100.0 / float(total_bytes)) if total_bytes > 0 else 0.0
	EventBus.update_download_progress.emit(downloaded_bytes, total_bytes, clampf(pct, 0.0, 100.0))


func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.1.0-dev.3"))


func set_channel(new_channel: String) -> void:
	var normalized := "stable" if new_channel == "stable" else "dev"
	if channel == normalized:
		return
	channel = normalized
	GameState.update_settings({"update_channel": channel})
	check_for_updates()


func get_state_snapshot() -> Dictionary:
	return {
		"status": status,
		"current_version": get_current_version(),
		"channel": channel,
		"remote_release": remote_release.duplicate(true),
		"downloaded_apk_path": downloaded_apk_path,
		"downloaded_bytes": downloaded_bytes,
		"total_bytes": total_bytes,
		"status_message": status_message,
		"last_cleanup_count": last_cleanup_count,
		"cached_installer_bytes": get_cached_installer_size_bytes(),
	}


func get_cached_installer_size_bytes() -> int:
	return UpdateCacheStoreScript.get_cached_size_bytes()


## Удаляет установочные APK и временные файлы из системной папки user://updates/.
func cleanup_installer_files(force_all: bool = false) -> int:
	var res := UpdateCacheStoreScript.cleanup_files(get_current_version(), status == Status.DOWNLOADING, force_all)
	downloaded_apk_path = str(res.get("remaining_apk", ""))
	var removed := int(res.get("removed", 0))
	if removed > 0:
		last_cleanup_count += removed
		status_message = "Очищено установочных файлов APK: %d" % removed
		_emit_state()
	return removed


func check_for_updates() -> void:
	if status == Status.CHECKING or status == Status.DOWNLOADING:
		return
	_using_fallback_api = false
	_set_status(Status.CHECKING, "Проверка новой версии на GitHub (%s)..." % channel.to_upper())
	var url: String = MANIFEST_URLS.get(channel, MANIFEST_URLS["dev"])
	var headers := PackedStringArray(["Accept: application/json", "User-Agent: ChipTycoon-Updater"])
	if _meta_http.request(url, headers, HTTPClient.METHOD_GET) != OK:
		_request_fallback_releases_api()


func start_download_and_install() -> void:
	if remote_release.is_empty() or status == Status.DOWNLOADING:
		return
	var apk_url := str(remote_release.get("apk_url", ""))
	var apk_name := str(remote_release.get("apk_name", "ChipTycoon-update.apk"))
	if apk_url.is_empty():
		_set_status(Status.ERROR, "Ссылка на APK отсутствует в релизе GitHub.")
		return

	var target_apk_path := UPDATES_DIR + "/" + apk_name
	if FileAccess.file_exists(target_apk_path) and UpdateCacheStoreScript.verify_apk_file(target_apk_path, remote_release):
		downloaded_apk_path = target_apk_path
		install_downloaded_update()
		return

	cleanup_installer_files(true)
	_part_file_path = target_apk_path + ".part"
	downloaded_bytes = 0
	total_bytes = int(remote_release.get("apk_size_bytes", 0))

	_download_http.download_file = _part_file_path
	var headers := PackedStringArray(["User-Agent: ChipTycoon-Updater"])
	var err := _download_http.request(apk_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_download_http.download_file = ""
		_set_status(Status.ERROR, "Не удалось начать загрузку APK (код %d)." % err)
		return

	_set_status(Status.DOWNLOADING, "Загрузка %s в системные файлы..." % apk_name)
	set_process(true)


func cancel_download() -> void:
	if status == Status.DOWNLOADING and _download_http != null:
		_download_http.cancel_request()
		_download_http.download_file = ""
	set_process(false)
	cleanup_installer_files(true)
	if not remote_release.is_empty() and SemVerScript.is_newer(str(remote_release.get("version", "")), get_current_version()):
		_set_status(Status.UPDATE_AVAILABLE, "Загрузка отменена, временный файл удалён.")
	else:
		_set_status(Status.IDLE, "Загрузка отменена.")


func install_downloaded_update() -> void:
	if downloaded_apk_path.is_empty() or not FileAccess.file_exists(downloaded_apk_path):
		_set_status(Status.ERROR, "Установочный файл APK не найден.")
		return

	UpdateCacheStoreScript.write_pending_meta(str(remote_release.get("version", "")), downloaded_apk_path)
	var res := AndroidApkInstallerScript.launch_apk_installer(downloaded_apk_path)
	if bool(res.get("ok", false)):
		_waiting_for_permission = false
		_set_status(Status.INSTALLING, str(res.get("message", "Запущена установка обновления.")))
	elif str(res.get("code", "")) == "PERMISSION_REQUIRED":
		_waiting_for_permission = true
		_set_status(Status.NEED_PERMISSION, str(res.get("message", "Требуется разрешение на установку APK.")))
	else:
		_set_status(Status.ERROR, str(res.get("message", "Ошибка запуска установщика.")))


func open_android_install_permission() -> void:
	_waiting_for_permission = true
	AndroidApkInstallerScript.open_unknown_sources_settings()


func apply_release_candidate(candidate: Dictionary) -> void:
	if candidate.is_empty():
		_set_status(Status.UP_TO_DATE, "Актуальная версия v%s уже установлена." % get_current_version())
		return

	remote_release = candidate
	var remote_ver := str(candidate.get("version", ""))
	if SemVerScript.is_newer(remote_ver, get_current_version()):
		_set_status(Status.UPDATE_AVAILABLE, "Доступна новая версия v%s на GitHub!" % remote_ver)
		EventBus.update_available.emit(remote_release.duplicate(true))
	else:
		_set_status(Status.UP_TO_DATE, "Установлена актуальная версия (v%s)." % get_current_version())


func _setup_http_nodes() -> void:
	_meta_http = HTTPRequest.new()
	_meta_http.timeout = 12.0
	_meta_http.request_completed.connect(_on_meta_request_completed)
	add_child(_meta_http)

	_download_http = HTTPRequest.new()
	_download_http.use_threads = true
	_download_http.request_completed.connect(_on_download_completed)
	add_child(_download_http)


func _on_startup_auto_check() -> void:
	if status == Status.IDLE:
		check_for_updates()


func _request_fallback_releases_api() -> void:
	_using_fallback_api = true
	var headers := PackedStringArray(["Accept: application/vnd.github+json", "User-Agent: ChipTycoon-Updater"])
	if _meta_http.request(RELEASES_API_URL, headers, HTTPClient.METHOD_GET) != OK:
		_set_status(Status.ERROR, "Ошибка сетевого подключения к GitHub.")


func _on_meta_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var text := body.get_string_from_utf8()
		var candidate := (
			GithubReleaseParserScript.select_best_from_releases_api(text, channel)
			if _using_fallback_api
			else GithubReleaseParserScript.parse_cdn_manifest(text)
		)
		if not candidate.is_empty() or _using_fallback_api:
			apply_release_candidate(candidate)
			return

	if not _using_fallback_api:
		_request_fallback_releases_api()
		return

	if response_code == 403:
		_set_status(Status.ERROR, "Лимит запросов GitHub API (повторите позже).")
	elif response_code == 404:
		_set_status(Status.UP_TO_DATE, "Опубликованных APK-релизов пока нет.")
	else:
		_set_status(Status.ERROR, "Не удалось получить список релизов GitHub (HTTP %d)." % response_code)


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	set_process(false)
	_download_http.download_file = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or not FileAccess.file_exists(_part_file_path):
		cleanup_installer_files(true)
		_set_status(Status.ERROR, "Ошибка скачивания APK с GitHub (HTTP %d)." % response_code)
		return

	_set_status(Status.VERIFYING, "Проверка целостности файла SHA-256...")
	if not UpdateCacheStoreScript.verify_apk_file(_part_file_path, remote_release):
		cleanup_installer_files(true)
		_set_status(Status.ERROR, "Контрольная сумма APK не совпала — повреждённый файл удалён.")
		return

	var final_path := UPDATES_DIR + "/" + str(remote_release.get("apk_name", "ChipTycoon-update.apk"))
	if not UpdateCacheStoreScript.promote_part_to_final(_part_file_path, final_path):
		cleanup_installer_files(true)
		_set_status(Status.ERROR, "Ошибка сохранения APK в системную папку.")
		return

	downloaded_apk_path = final_path
	_set_status(Status.READY_TO_INSTALL, "APK загружен и проверен — запуск установки...")
	install_downloaded_update()


func _set_status(new_status: Status, msg: String) -> void:
	status = new_status
	status_message = msg
	_emit_state()


func _emit_state() -> void:
	EventBus.update_state_changed.emit(get_state_snapshot())
