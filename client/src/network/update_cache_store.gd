class_name UpdateCacheStore
extends RefCounted
## Файловое хранилище обновлений в системной папке user://updates/ (проверка SHA-256, учёт pending_install и автоочистка APK).

const SemVerScript = preload("res://src/domain/calculators/semver.gd")
const GithubReleaseParserScript = preload("res://src/network/github_release_parser.gd")

const UPDATES_DIR := "user://updates"
const PENDING_META_PATH := "user://updates/pending_install.json"
const STALE_APK_MAX_AGE_SEC := 86400


static func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UPDATES_DIR))


static func get_cached_size_bytes() -> int:
	ensure_dir()
	var dir := DirAccess.open(UPDATES_DIR)
	if dir == null:
		return 0
	var sum_bytes := 0
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and (fname.ends_with(".apk") or fname.ends_with(".part")):
			var f := FileAccess.open(UPDATES_DIR + "/" + fname, FileAccess.READ)
			if f != null:
				sum_bytes += int(f.get_length())
		fname = dir.get_next()
	dir.list_dir_end()
	return sum_bytes


## Удаляет установочные APK и временные .part файлы из user://updates/.
## Возвращает {"removed": int, "remaining_apk": String}.
static func cleanup_files(current_ver: String, is_downloading: bool, force_all: bool = false) -> Dictionary:
	ensure_dir()
	var dir := DirAccess.open(UPDATES_DIR)
	if dir == null:
		return {"removed": 0, "remaining_apk": ""}

	var now_utc := int(Time.get_unix_time_from_system())
	var pending := read_pending_meta()
	var pending_started := int(pending.get("started_utc", 0))
	var files_to_delete: Array[String] = []
	var remaining_ready_apk := ""

	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir():
			var rel_path := UPDATES_DIR + "/" + fname
			if fname.ends_with(".part") and not is_downloading:
				files_to_delete.append(rel_path)
			elif fname.ends_with(".apk"):
				var apk_ver := GithubReleaseParserScript.extract_version_from_apk_filename(fname)
				if apk_ver.is_empty() and str(pending.get("apk_path", "")) == rel_path:
					apk_ver = str(pending.get("target_version", ""))
				var is_installed := (not apk_ver.is_empty() and not SemVerScript.is_newer(apk_ver, current_ver))
				var is_stale := (pending_started > 0 and (now_utc - pending_started) > STALE_APK_MAX_AGE_SEC)
				if force_all or is_installed or is_stale or apk_ver.is_empty():
					files_to_delete.append(rel_path)
				else:
					remaining_ready_apk = rel_path
		fname = dir.get_next()
	dir.list_dir_end()

	var removed := 0
	for path in files_to_delete:
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK:
			removed += 1

	if force_all or remaining_ready_apk.is_empty():
		if FileAccess.file_exists(PENDING_META_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PENDING_META_PATH))
		remaining_ready_apk = ""

	return {"removed": removed, "remaining_apk": remaining_ready_apk}


static func verify_apk_file(file_path: String, release_meta: Dictionary) -> bool:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return false
	var actual_len := int(f.get_length())
	f = null
	if actual_len < 1024:
		return false

	var expected_len := int(release_meta.get("apk_size_bytes", 0))
	if expected_len > 0 and actual_len != expected_len:
		return false

	var expected_sha := str(release_meta.get("apk_sha256", "")).strip_edges().to_lower()
	if expected_sha.length() == 64:
		if FileAccess.get_sha256(file_path).to_lower() != expected_sha:
			return false
	return true


static func promote_part_to_final(part_path: String, final_path: String) -> bool:
	var abs_part := ProjectSettings.globalize_path(part_path)
	var abs_final := ProjectSettings.globalize_path(final_path)
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(abs_final)
	return DirAccess.rename_absolute(abs_part, abs_final) == OK


static func write_pending_meta(target_ver: String, apk_path: String) -> void:
	var file := FileAccess.open(PENDING_META_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({
			"target_version": target_ver,
			"apk_path": apk_path,
			"started_utc": int(Time.get_unix_time_from_system()),
		}, "\t"))


static func read_pending_meta() -> Dictionary:
	if not FileAccess.file_exists(PENDING_META_PATH):
		return {}
	var file := FileAccess.open(PENDING_META_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
