class_name SemVer
extends RefCounted
## Парсер и компаратор версий строго по спецификации Semantic Versioning 2.0.0 (пункт 11).


## Парсит строку версии (с опциональным префиксом 'v') в словарь компонентов.
static func parse(version_string: String) -> Dictionary:
	var clean := version_string.strip_edges()
	if clean.begins_with("v") or clean.begins_with("V"):
		clean = clean.substr(1)

	# Отделяем сборочные метаданные (+...), они не влияют на старшинство версий (п. 10)
	var build_meta := ""
	var plus_idx := clean.find("+")
	if plus_idx >= 0:
		build_meta = clean.substr(plus_idx + 1)
		clean = clean.substr(0, plus_idx)

	var prerelease_raw := ""
	var dash_idx := clean.find("-")
	if dash_idx >= 0:
		prerelease_raw = clean.substr(dash_idx + 1)
		clean = clean.substr(0, dash_idx)

	var core_parts := clean.split(".")
	if core_parts.size() != 3:
		return {"valid": false}

	if not (core_parts[0].is_valid_int() and core_parts[1].is_valid_int() and core_parts[2].is_valid_int()):
		return {"valid": false}

	var major := int(core_parts[0])
	var minor := int(core_parts[1])
	var patch := int(core_parts[2])
	if major < 0 or minor < 0 or patch < 0:
		return {"valid": false}

	var pre_segments: Array[String] = []
	if not prerelease_raw.is_empty():
		for seg in prerelease_raw.split("."):
			if seg.is_empty():
				return {"valid": false}
			pre_segments.append(seg)

	return {
		"valid": true,
		"major": major,
		"minor": minor,
		"patch": patch,
		"prerelease": pre_segments,
		"build": build_meta,
		"normalized": "%d.%d.%d%s" % [
			major,
			minor,
			patch,
			("-" + prerelease_raw) if not prerelease_raw.is_empty() else ""
		],
	}


## Возвращает -1 если a < b, 0 если a == b, 1 если a > b по правилам SemVer 2.0.0.
static func compare(ver_a: String, ver_b: String) -> int:
	var a := parse(ver_a)
	var b := parse(ver_b)
	if not bool(a.get("valid", false)) or not bool(b.get("valid", false)):
		if ver_a == ver_b:
			return 0
		return 1 if ver_a > ver_b else -1

	for field in ["major", "minor", "patch"]:
		var va := int(a[field])
		var vb := int(b[field])
		if va != vb:
			return 1 if va > vb else -1

	var pre_a: Array = a["prerelease"]
	var pre_b: Array = b["prerelease"]

	# Нормальная версия имеет более высокий приоритет, чем предрелизная (1.0.0 > 1.0.0-rc.1)
	if pre_a.is_empty() and pre_b.is_empty():
		return 0
	if pre_a.is_empty():
		return 1
	if pre_b.is_empty():
		return -1

	var count := mini(pre_a.size(), pre_b.size())
	for i in range(count):
		var seg_a := str(pre_a[i])
		var seg_b := str(pre_b[i])
		if seg_a == seg_b:
			continue
		var num_a := _is_digits_only(seg_a)
		var num_b := _is_digits_only(seg_b)
		if num_a and num_b:
			var ia := int(seg_a)
			var ib := int(seg_b)
			if ia != ib:
				return 1 if ia > ib else -1
		elif num_a != num_b:
			# Числовые идентификаторы всегда имеют меньший приоритет, чем буквенные
			return -1 if num_a else 1
		else:
			return 1 if seg_a > seg_b else -1

	if pre_a.size() == pre_b.size():
		return 0
	return 1 if pre_a.size() > pre_b.size() else -1


## Проверяет, является ли candidate строго новее current.
static func is_newer(candidate: String, current: String) -> bool:
	return compare(candidate, current) > 0


## Определяет релизный канал по строке версии ("dev" для предрелизов, "stable" для чистых X.Y.Z).
static func detect_channel(version_string: String) -> String:
	var parsed := parse(version_string)
	if not bool(parsed.get("valid", false)):
		return "dev"
	var pre: Array = parsed["prerelease"]
	return "stable" if pre.is_empty() else "dev"


static func _is_digits_only(s: String) -> bool:
	if s.is_empty():
		return false
	for i in range(s.length()):
		var code := s.unicode_at(i)
		if code < 48 or code > 57:
			return false
	return true
