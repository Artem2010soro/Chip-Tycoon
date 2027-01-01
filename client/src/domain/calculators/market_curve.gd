class_name MarketCurve
extends RefCounted
## Экономика Рынка чипов: ротация 2-недельного Глобального тренда и 24-часовая кривая устаревания моделей (US-302).

const PEAK_DURATION_HOURS := 24.0
const BASELINE_RETENTION := 0.30
const DECAY_TAU_HOURS := 28.0
const TREND_PERIOD_SEC := 14 * 86400

const TREND_CYCLE := [
	{
		"trend_id": "trend_ai_efficiency",
		"title": "СПРОС НА ЭНЕРГОЭФФЕКТИВНОСТЬ ИИ",
		"focus_label": "БОНУС +35% ДЛЯ GPU ИЛИ ЭНЕРГОЭФФЕКТИВНЫХ ЧИПОВ (>=48 МОЩЬ/ВТ)",
		"bonus_pct": 35,
		"target_class": "GPU",
	},
	{
		"trend_id": "trend_server_cpu",
		"title": "ДЕФИЦИТ СЕРВЕРНЫХ CPU ДЛЯ VPS",
		"focus_label": "БОНУС +30% НА ВСЕ ПРОЦЕССОРЫ КЛАССА CPU",
		"bonus_pct": 30,
		"target_class": "CPU",
	},
	{
		"trend_id": "trend_tensor_boom",
		"title": "БУМ ОБУЧЕНИЯ БОЛЬШИХ МОДЕЛЕЙ (TPU)",
		"focus_label": "БОНУС +45% ДЛЯ ТЕНЗОРНЫХ УСКОРИТЕЛЕЙ TPU И ЧИПОВ >12K МОЩИ",
		"bonus_pct": 45,
		"target_class": "TPU",
	},
]


## Коэффициент удержания спроса (1.0 в первые 24 часа, далее плавный спад к базовым 0.30).
static func retention_ratio(age_hours: float) -> float:
	var h := maxf(0.0, age_hours)
	if h <= PEAK_DURATION_HOURS:
		return 1.0
	var over := h - PEAK_DURATION_HOURS
	return clampf(BASELINE_RETENTION + (1.0 - BASELINE_RETENTION) * exp(-over / DECAY_TAU_HOURS), BASELINE_RETENTION, 1.0)


static func retention_percent(age_hours: float) -> int:
	return int(roundf(retention_ratio(age_hours) * 100.0))


static func current_trend_for_utc(now_utc: int) -> Dictionary:
	var ts := maxi(1, now_utc)
	var bucket := int(floor(float(ts) / float(TREND_PERIOD_SEC)))
	var idx := posmod(bucket, TREND_CYCLE.size())
	var cfg: Dictionary = TREND_CYCLE[idx].duplicate(true)
	cfg["rotates_at_utc"] = (bucket + 1) * TREND_PERIOD_SEC
	return cfg


static func is_trend_matched(chip_class: String, compute_score: float, power_watts: float, trend: Dictionary) -> bool:
	var t_cls := str(trend.get("target_class", ""))
	if not t_cls.is_empty() and chip_class == t_cls:
		return true
	var tid := str(trend.get("trend_id", ""))
	if tid == "trend_ai_efficiency" and (compute_score / maxf(1.0, power_watts)) >= 48.0:
		return true
	if tid == "trend_tensor_boom" and compute_score >= 12000.0:
		return true
	return false


static func evaluate_slot_listing(slot: Dictionary, trend: Dictionary, now_utc: int) -> void:
	var cid := str(slot.get("chip_id", ""))
	if cid.is_empty() or not bool(slot.get("unlocked", false)):
		slot["income_per_min"] = 0.0
		slot["age_hours"] = 0.0
		slot["retention_pct"] = 100
		slot["trend_matched"] = false
		return

	var listed_ts := int(slot.get("listed_at_utc", now_utc))
	var age_h := maxf(0.0, float(now_utc - listed_ts) / 3600.0)
	var ret := retention_ratio(age_h)
	var cls := str(slot.get("chip_class", "CPU"))
	var score := float(slot.get("compute_score", 0.0))
	var watts := maxf(10.0, float(slot.get("power_watts", 90.0)))

	var matched := is_trend_matched(cls, score, watts, trend)
	var trend_mult := 1.0 + (float(trend.get("bonus_pct", 0)) / 100.0 if matched else 0.0)
	var base_revenue := score * 2650.0

	slot["age_hours"] = snappedf(age_h, 0.1)
	slot["retention_pct"] = int(roundf(ret * 100.0))
	slot["trend_matched"] = matched
	slot["income_per_min"] = roundf(base_revenue * ret * trend_mult)
