class_name MarketService
extends RefCounted
## MarketService — экономика рынка (зеркало серверной логики LOCAL_MOCK).
## Отвечает за кривую устаревания, глобальный тренд, расчёт дохода/мин
## и накопленного пассивного дохода на основе market_config.json.

const CONFIG_PATH := "res://resources/market_config.json"
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")
const MarketListingScript = preload("res://scripts/models/market_listing.gd")

static var _config: Dictionary = {}


static func load_config() -> void:
	if not _config.is_empty():
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("MarketService: не удалось открыть market_config.json")
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data == null or typeof(data) != TYPE_DICTIONARY:
		push_error("MarketService: некорректный JSON в market_config.json")
		return
	_config = data


static func cfg(key: String, default: Variant = 0.0) -> Variant:
	load_config()
	return _config.get(key, default)


## Кривая устаревания: пик (1.0) в первые peak_hours, затем плавный спад
## до min_income_ratio за decay_hours.
static func aging_multiplier(age_hours: float) -> float:
	var peak := float(cfg("peak_hours", 24.0))
	var decay := float(cfg("decay_hours", 72.0))
	var min_ratio := float(cfg("min_income_ratio", 0.2))
	if age_hours <= peak:
		return 1.0
	var t := clampf((age_hours - peak) / decay, 0.0, 1.0)
	return lerpf(1.0, min_ratio, t)


## Глобальный тренд (заглушка: фиксированный множитель спроса).
static func trend_multiplier() -> float:
	var trend: Dictionary = cfg("global_trend", {})
	return float(trend.get("power_multiplier", 1.0))


## Доход конкретного опубликованного чертежа в минуту (деньги/мин).
static func income_per_min(blueprint: ChipBlueprint, published_at: float, now: float) -> float:
	load_config()
	var results := ChipValidatorScript.recalculate(blueprint)
	var power := float(results.get("effective_power", 0.0))
	var power_to_income := float(cfg("power_to_income", 0.5))
	var age_hours := maxf(0.0, (now - published_at) / 3600.0)
	return power * power_to_income * trend_multiplier() * aging_multiplier(age_hours)


## Суммарный доход/мин по всем занятым слотам рынка.
static func total_income_per_min(profile) -> float:
	var now := Time.get_unix_time_from_system()
	var total := 0.0
	for slot in profile.market_listings:
		var listing = profile.market_listings[slot]
		var bp = profile.saved_blueprints.get(listing.blueprint_id, null)
		if bp == null:
			continue
		total += income_per_min(bp, listing.published_at, now)
	return total


## Накопленный доход с момента последнего сбора, с учётом офлайн-лимита.
static func accumulated_income(profile, now: float) -> float:
	load_config()
	var total_per_min := total_income_per_min(profile)
	if total_per_min <= 0.0:
		return 0.0
	var elapsed_min := maxf(0.0, (now - profile.last_income_claim) / 60.0)
	var cap := float(cfg("offline_cap_minutes", 480.0))
	elapsed_min = minf(elapsed_min, cap)
	return total_per_min * elapsed_min
