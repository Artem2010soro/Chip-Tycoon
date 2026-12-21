class_name LabService
extends RefCounted
## LabService — зеркало серверной логики лаборатории на клиенте (LOCAL_MOCK).
## Отвечает за дерево конечных технологий, бесконечные исследования,
## таймеры по UTC, стоимость/длительность с учётом уровней, применение
## эффектов к профилю и расчёт стоимости скипа за кристаллы.

const CONFIG_PATH := "res://resources/lab_config.json"

static var _config: Dictionary = {}


static func load_config() -> void:
	if not _config.is_empty():
		return
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("LabService: не удалось открыть lab_config.json")
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data == null or typeof(data) != TYPE_DICTIONARY:
		push_error("LabService: некорректный JSON в lab_config.json")
		return
	_config = data


static func cfg(key: String, default: Variant = 0.0) -> Variant:
	load_config()
	return _config.get(key, default)


## Возвращает все определения конечных исследований (в порядке, как в JSON).
static func get_tech_tree() -> Array[ResearchDef]:
	load_config()
	var dict: Dictionary = _config.get("tech_tree", {})
	var out: Array[ResearchDef] = []
	for id in dict:
		out.append(ResearchDef.from_dict(dict[id]))
	return out


## Возвращает все определения бесконечных исследований.
static func get_endless() -> Array[ResearchDef]:
	load_config()
	var dict: Dictionary = _config.get("endless", {})
	var out: Array[ResearchDef] = []
	for id in dict:
		out.append(ResearchDef.from_dict(dict[id]))
	return out


## Поиск определения по id (сначала в дереве, затем в бесконечных).
static func get_def(research_id: String) -> ResearchDef:
	load_config()
	if _config.get("tech_tree", {}).has(research_id):
		return ResearchDef.from_dict(_config["tech_tree"][research_id])
	if _config.get("endless", {}).has(research_id):
		return ResearchDef.from_dict(_config["endless"][research_id])
	return null


## Является ли исследование бесконечным (у него есть cost_growth и effect.modifier).
static func is_endless(research_id: String) -> bool:
	return _config.get("endless", {}).has(research_id)


## Исследовано ли конечное исследование.
static func is_researched(profile, research_id: String) -> bool:
	return str(research_id) in profile.researched_ids


## Доступно ли для запуска (зависимости выполнены и не исследовано).
## Для бесконечных зависимостей нет — они всегда доступны.
static func is_available(profile, research_id: String) -> bool:
	if is_endless(research_id):
		return true
	if is_researched(profile, research_id):
		return false
	var def := get_def(research_id)
	if def == null:
		return false
	for req in def.requires:
		if not is_researched(profile, req):
			return false
	return true


## Уровень бесконечного исследования (0 = ещё не изучено).
static func level(profile, research_id: String) -> int:
	return int(profile.endless_levels.get(research_id, 0))


## Стоимость запуска бесконечного исследования с учётом текущего уровня.
static func cost_money(profile, research_id: String) -> int:
	var def := get_def(research_id)
	if def == null:
		return 0
	if is_endless(research_id):
		var lvl := level(profile, research_id)
		return int(round(def.cost_money * pow(def.cost_growth, lvl)))
	return def.cost_money


## Стоимость в техноочках с учётом уровня.
static func cost_tech(profile, research_id: String) -> int:
	var def := get_def(research_id)
	if def == null:
		return 0
	if is_endless(research_id):
		var lvl := level(profile, research_id)
		return int(round(def.cost_tech * pow(def.cost_growth, lvl)))
	return def.cost_tech


## Длительность (секунды) с учётом уровня бесконечного исследования.
static func duration_seconds(profile, research_id: String) -> float:
	var def := get_def(research_id)
	if def == null:
		return 0.0
	if is_endless(research_id):
		var lvl := level(profile, research_id)
		return def.duration_seconds * pow(def.duration_growth, lvl)
	return def.duration_seconds


## Оставшееся время активного исследования (0, если ничего не запущено).
static func remaining_seconds(profile, now: float) -> float:
	if profile.active_research_id.is_empty():
		return 0.0
	return maxf(0.0, profile.research_end_time - now)


## Стоимость мгновенного скипа активного исследования в кристаллах.
static func skip_cost(profile, now: float) -> int:
	var remaining := remaining_seconds(profile, now)
	if remaining <= 0.0:
		return 0
	var per_second := float(cfg("skip_cost_per_second", 0.02))
	var min_cost := int(cfg("skip_min_cost", 5))
	return maxi(min_cost, int(ceil(remaining * per_second)))


## Применяет эффект исследования к профилю (вызывается после завершения).
static func apply_effect(profile, research_id: String) -> void:
	var def := get_def(research_id)
	if def == null:
		return
	var effect: Dictionary = def.effect
	var etype := str(effect.get("type", ""))

	if is_endless(research_id):
		profile.endless_levels[research_id] = level(profile, research_id) + 1
		return

	match etype:
		"add_market_slot":
			profile.market_slots += int(effect.get("value", 1))
		"add_rack_slot":
			profile.rack_slots += int(effect.get("value", 1))
		"unlock_chip_type":
			var chip_type := str(effect.get("value", ""))
			if not chip_type.is_empty() and not (chip_type in profile.unlocked_chip_types):
				profile.unlocked_chip_types.append(chip_type)
		"set_grid_size":
			var size := int(effect.get("value", 4))
			if size > profile.grid_size:
				profile.grid_size = size
