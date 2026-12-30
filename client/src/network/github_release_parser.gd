class_name GithubReleaseParser
extends RefCounted
## Парсер манифеста обновлений CDN (update-manifest.json) и резервного списка GitHub Releases API.

const SemVerScript = preload("res://src/domain/calculators/semver.gd")


## Парсит JSON из update-manifest.json (канал channel-dev / channel-stable без лимитов GitHub API).
static func parse_cdn_manifest(json_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	var ver := str(d.get("version", "")).strip_edges()
	var apk_url := str(d.get("apk_url", "")).strip_edges()
	if ver.is_empty() or apk_url.is_empty():
		return {}
	if not bool(SemVerScript.parse(ver).get("valid", false)):
		return {}

	var apk_name := str(d.get("apk_name", "ChipTycoon-v%s.apk" % ver)).strip_edges()
	return {
		"version": SemVerScript.parse(ver)["normalized"],
		"tag": str(d.get("tag", "v" + ver)),
		"channel": str(d.get("channel", SemVerScript.detect_channel(ver))),
		"apk_name": _sanitize_apk_filename(apk_name, ver),
		"apk_url": apk_url,
		"apk_sha256": str(d.get("apk_sha256", "")).strip_edges().to_lower(),
		"apk_size_bytes": int(d.get("apk_size_bytes", 0)),
		"published_utc": int(d.get("published_utc", 0)),
		"release_notes": str(d.get("release_notes", "")).strip_edges(),
		"source": "cdn_manifest",
	}


## Выбирает самый свежий подходящий релиз с .apk-ассетом из массива GitHub REST API /releases.
static func select_best_from_releases_api(json_text: String, channel: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_ARRAY:
		return {}

	var best: Dictionary = {}
	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var rel: Dictionary = item
		if bool(rel.get("draft", false)):
			continue
		var is_prerelease := bool(rel.get("prerelease", false))
		if channel == "stable" and is_prerelease:
			continue

		var raw_tag := str(rel.get("tag_name", "")).strip_edges()
		var ver_info := SemVerScript.parse(raw_tag)
		if not bool(ver_info.get("valid", false)):
			continue
		var norm_ver := str(ver_info["normalized"])
		if channel == "stable" and SemVerScript.detect_channel(norm_ver) != "stable":
			continue

		var apk_asset := _find_apk_asset(rel.get("assets", []))
		if apk_asset.is_empty():
			continue

		if best.is_empty() or SemVerScript.is_newer(norm_ver, str(best["version"])):
			best = {
				"version": norm_ver,
				"tag": raw_tag,
				"channel": "dev" if is_prerelease else "stable",
				"apk_name": _sanitize_apk_filename(str(apk_asset.get("name", "")), norm_ver),
				"apk_url": str(apk_asset.get("browser_download_url", "")),
				"apk_sha256": _extract_sha256_digest(str(apk_asset.get("digest", ""))),
				"apk_size_bytes": int(apk_asset.get("size", 0)),
				"published_utc": 0,
				"release_notes": str(rel.get("body", "")).strip_edges(),
				"source": "github_releases_api",
			}

	return best


static func extract_version_from_apk_filename(file_name: String) -> String:
	var clean := file_name.strip_edges()
	if not clean.ends_with(".apk"):
		return ""
	clean = clean.substr(0, clean.length() - 4)
	var idx := clean.find("-v")
	if idx >= 0:
		clean = clean.substr(idx + 2)
	var info := SemVerScript.parse(clean)
	return str(info.get("normalized", "")) if bool(info.get("valid", false)) else ""


static func _find_apk_asset(assets: Variant) -> Dictionary:
	if typeof(assets) != TYPE_ARRAY:
		return {}
	for raw in assets:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var a: Dictionary = raw
		var asset_name := str(a.get("name", ""))
		var dl_url := str(a.get("browser_download_url", ""))
		if asset_name.to_lower().ends_with(".apk") and not dl_url.is_empty():
			return a
	return {}


static func _extract_sha256_digest(digest_field: String) -> String:
	var clean := digest_field.strip_edges().to_lower()
	if clean.begins_with("sha256:"):
		var hex := clean.substr(7)
		return hex if hex.length() == 64 else ""
	return ""


static func _sanitize_apk_filename(raw_name: String, fallback_ver: String) -> String:
	var base := raw_name.get_file().strip_edges()
	if base.is_empty() or not base.to_lower().ends_with(".apk"):
		return "ChipTycoon-v%s.apk" % fallback_ver
	return base
