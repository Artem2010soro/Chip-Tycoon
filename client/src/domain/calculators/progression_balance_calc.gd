class_name ProgressionBalanceCalc
extends RefCounted
## Аналитика кривой прогрессии CPU -> GPU -> TPU (US-601): техпроцесс 14NM..2NM, окупаемость чипа (ROI) и диагностика боттлнеков ЦОД (100% паритет с progression_balance.py).

const FARM_DOLLARS_PER_POWER_MIN := 4900.0
const MARKET_DOLLARS_PER_SCORE_MIN := 2650.0


## Определяет литографический техпроцесс по открытому размеру кристалла (4x4..7x7) и архитектуре TPU.
static func resolve_tech_node_label(max_unlocked_grid: int, unlocked_classes: Array) -> String:
	var g := clampi(max_unlocked_grid, 4, 10)
	var has_tpu := unlocked_classes.has("TPU")
	if g >= 7 and has_tpu:
		return "2NM"
	if g >= 7:
		return "3NM"
	if g == 6:
		return "5NM"
	if g == 5:
		return "7NM"
	return "14NM"


## Оценивает время окупаемости выпуска кристалла (в минутах) при установке в ЦОД или продаже на Рынке.
static func estimate_chip_payback_minutes(
	fabrication_cost: float,
	compute_score: float,
	target: String = "datacenter",
	farm_pct: int = 65,
	trend_bonus_pct: int = 0
) -> float:
	var safe_cost := maxf(0.0, fabrication_cost)
	var safe_score := maxf(1.0, compute_score)
	var gross_per_min := 0.0
	if target == "market":
		var trend_mult := 1.0 + maxf(0.0, float(trend_bonus_pct)) / 100.0
		gross_per_min = safe_score * MARKET_DOLLARS_PER_SCORE_MIN * trend_mult
	else:
		var eff_farm := float(clampi(farm_pct, 15, 100)) / 100.0
		gross_per_min = safe_score * eff_farm * FARM_DOLLARS_PER_POWER_MIN
	return _round1(safe_cost / maxf(1.0, gross_per_min))


## Считает суммарный уровень бесконечных процентных технологий Лаборатории.
static func sum_infinite_levels(laboratory: Dictionary) -> int:
	var total := 0
	for tech in laboratory.get("technologies", []):
		if typeof(tech) == TYPE_DICTIONARY and int(tech.get("max_level", 0)) == 0:
			total += maxi(0, int(tech.get("level", 0)))
	return total


## Классифицирует текущую фазу прогрессии игрока и выдаёт инженерную рекомендацию по узкому месту.
static func evaluate_progression_stage(
	unlocked_classes: Array,
	max_unlocked_grid: int,
	dc_power: float,
	cpu_bottleneck_pct: float,
	system_throttling_pct: float,
	infinite_levels_sum: int
) -> Dictionary:
	var has_gpu := unlocked_classes.has("GPU")
	var has_tpu := unlocked_classes.has("TPU")
	var node_lbl := resolve_tech_node_label(max_unlocked_grid, unlocked_classes)

	var phase_id := "early_cpu"
	var phase_label := "ФАЗА I · КРЕМНИЙ CPU"
	if has_tpu:
		phase_id = "endgame_tpu"
		phase_label = "ФАЗА III · ЭНДГЕЙМ TPU (%s)" % node_lbl
	elif has_gpu and dc_power >= 8000.0:
		phase_id = "mid_gpu"
		phase_label = "ФАЗА II · ГИБРИД GPU (%s)" % node_lbl

	var advisor_code := "BALANCED_GROWTH"
	var advisor_hint := "Баланс в норме · Проектируйте чипы %d×%d и расширяйте стойки ЦОД" % [
		clampi(max_unlocked_grid, 4, 7),
		clampi(max_unlocked_grid, 4, 7),
	]

	if cpu_bottleneck_pct >= 5.0:
		advisor_code = "CPU_BOTTLENECK"
		advisor_hint = "Боттлнек CPU (-%d%%): смонтируйте управляющий CPU или качайте Шину GHz" % int(roundf(cpu_bottleneck_pct))
	elif system_throttling_pct >= 5.0:
		advisor_code = "INFRA_THROTTLE"
		advisor_hint = "Системный троттлинг (-%d%%): усильте PSU (кВт) или Крио-чиллер зала" % int(roundf(system_throttling_pct))
	elif not has_tpu:
		advisor_code = "RESEARCH_TPU"
		advisor_hint = "Цель мидгейма: изучите Архитектуру TPU и Подложку 6×6..7×7 в Лаборатории"
	else:
		advisor_code = "ENDGAME_INFINITE"
		advisor_hint = "Эндгейм %s: бесконечные техн. Σ%d ур. · усиливайте пул Кланового ЦОД" % [node_lbl, maxi(0, infinite_levels_sum)]

	return {
		"phase_id": phase_id,
		"phase_label": phase_label,
		"tech_node_label": node_lbl,
		"advisor_code": advisor_code,
		"advisor_hint": advisor_hint,
	}


static func _round1(val: float) -> float:
	return floor(val * 10.0 + 0.5) / 10.0
