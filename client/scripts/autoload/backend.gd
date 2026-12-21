extends Node
## Backend — единый слой связи с сервером.
##
## Поддерживает два режима:
##   - LOCAL_MOCK: офлайн-песочница с зеркальной логикой на клиенте.
##   - REMOTE:     реальные вызовы FastAPI (будет подключено позже).
##
## Каждый важный запрос принимает request_id (UUID) для идемпотентности.

enum Mode { LOCAL_MOCK, REMOTE }

var mode: Mode = Mode.LOCAL_MOCK

const MarketServiceScript = preload("res://scripts/services/market_service.gd")
const DatacenterServiceScript = preload("res://scripts/services/datacenter_service.gd")

# --- Утилиты ---
func new_request_id() -> String:
	return str(Time.get_unix_time_from_system()) + "_" + str(randi())


func _is_remote() -> bool:
	return mode == Mode.REMOTE


# --- Контракты API (заглушки LOCAL_MOCK) ---

## Проверка и расчёт чертежа чипа на сервере.
func validate_chip(blueprint: Dictionary, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/chips/validate", blueprint, request_id)
	return _local_validate_chip(blueprint)


## Публикация чертежа на рынок.
func publish_chip(blueprint: Dictionary, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/chips/publish", blueprint, request_id)
	return _local_publish_chip(blueprint)


## Установка чипа в стойку дата-центра.
func install_chip(chip_id: String, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/datacenter/install", {"chip_id": chip_id}, request_id)
	return _local_install_chip(chip_id)


## Сбор дохода с рынка.
func collect_income(request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/economy/collect", {}, request_id)
	return _local_collect_income()


## Сбор дохода с дата-центра.
func collect_dc_income(request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/datacenter/collect", {}, request_id)
	return _local_collect_dc_income()


## Апгрейд энергосети дата-центра.
func upgrade_power(request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/datacenter/upgrade_power", {}, request_id)
	return _local_upgrade_power()


## Апгрейд охлаждения дата-центра.
func upgrade_cooling(request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/datacenter/upgrade_cooling", {}, request_id)
	return _local_upgrade_cooling()


## Изменение распределения мощности Фарм/Защита/Атака.
func set_allocation(farm: int, defense: int, attack: int, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/datacenter/allocation", {
			"farm": farm, "defense": defense, "attack": attack
		}, request_id)
	return _local_set_allocation(farm, defense, attack)


## Запуск исследования.
func start_research(research_id: String, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/lab/start", {"research_id": research_id}, request_id)
	return _local_start_research(research_id)


## Старт PvP-взлома.
func start_battle(target_id: String, request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/pvp/start", {"target_id": target_id}, request_id)
	return _local_start_battle(target_id)


# --- Локальные реализации (заглушки, логика появляется в M2+) ---

func _local_validate_chip(_blueprint: Dictionary) -> Dictionary:
	return {"ok": true, "blueprint": _blueprint}


func _local_publish_chip(_blueprint: Dictionary) -> Dictionary:
	# Слот назначается на клиенте (market.gd) — здесь фиксируем контракт.
	return {"ok": true, "market_slot": -1}


func _local_install_chip(_chip_id: String) -> Dictionary:
	return {"ok": true}


func _local_collect_income() -> Dictionary:
	var now := Time.get_unix_time_from_system()
	var amount := MarketServiceScript.accumulated_income(GameState.profile, now)
	return {"ok": true, "amount": int(amount)}


func _local_collect_dc_income() -> Dictionary:
	var now := Time.get_unix_time_from_system()
	var amount := DatacenterServiceScript.accumulated_income(GameState.profile, now)
	return {"ok": true, "amount": int(amount)}


func _local_upgrade_power() -> Dictionary:
	var profile = GameState.profile
	var cost := DatacenterServiceScript.power_upgrade_cost(profile)
	if profile.money < cost:
		return {"ok": false, "error": "not_enough_money", "cost": cost}
	profile.money -= cost
	profile.power_level += 1
	profile.power_limit += float(DatacenterServiceScript.cfg("power_upgrade_step", 25.0))
	EventBus.money_changed.emit(profile.money)
	EventBus.datacenter_updated.emit()
	return {"ok": true, "cost": cost}


func _local_upgrade_cooling() -> Dictionary:
	var profile = GameState.profile
	var cost := DatacenterServiceScript.cooling_upgrade_cost(profile)
	if profile.money < cost:
		return {"ok": false, "error": "not_enough_money", "cost": cost}
	profile.money -= cost
	profile.cooling_level += 1
	profile.cooling_limit += float(DatacenterServiceScript.cfg("cooling_upgrade_step", 25.0))
	EventBus.money_changed.emit(profile.money)
	EventBus.datacenter_updated.emit()
	return {"ok": true, "cost": cost}


func _local_set_allocation(farm: int, defense: int, attack: int) -> Dictionary:
	var profile = GameState.profile
	var now := Time.get_unix_time_from_system()
	var cooldown := float(DatacenterServiceScript.cfg("allocation_cooldown", 300.0))
	if now - profile.last_allocation_change < cooldown:
		var remaining := int(ceil(cooldown - (now - profile.last_allocation_change)))
		return {"ok": false, "error": "cooldown", "remaining": remaining}
	if farm < 0 or defense < 0 or attack < 0:
		return {"ok": false, "error": "invalid_value"}
	if farm + defense + attack <= 0:
		return {"ok": false, "error": "empty_allocation"}
	profile.allocation_farm = farm
	profile.allocation_defense = defense
	profile.allocation_attack = attack
	profile.last_allocation_change = now
	EventBus.power_allocation_changed.emit()
	return {"ok": true}


func _local_start_research(_research_id: String) -> Dictionary:
	return {"ok": true}


func _local_start_battle(_target_id: String) -> Dictionary:
	return {"ok": true, "battle_id": new_request_id()}


# --- Реальные вызовы (заглушка до подключения HTTP) ---

func _remote_post(path: String, _payload: Dictionary, _request_id: String) -> Dictionary:
	# TODO(M0+): HTTP-клиент к FastAPI, Gzip, повтор при обрыве связи.
	push_warning("Backend REMOTE ещё не реализован: %s" % path)
	return {"ok": false, "error": "not_implemented"}
