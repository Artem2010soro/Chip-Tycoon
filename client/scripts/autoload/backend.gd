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


## Сбор дохода с дата-центра.
func collect_income(request_id: String = "") -> Dictionary:
	if _is_remote():
		return _remote_post("/economy/collect", {}, request_id)
	return _local_collect_income()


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


# --- Локальные реализации (заглушки, логика появится в M2+) ---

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


func _local_start_research(_research_id: String) -> Dictionary:
	return {"ok": true}


func _local_start_battle(_target_id: String) -> Dictionary:
	return {"ok": true, "battle_id": new_request_id()}


# --- Реальные вызовы (заглушка до подключения HTTP) ---

func _remote_post(path: String, _payload: Dictionary, _request_id: String) -> Dictionary:
	# TODO(M0+): HTTP-клиент к FastAPI, Gzip, повтор при обрыве связи.
	push_warning("Backend REMOTE ещё не реализован: %s" % path)
	return {"ok": false, "error": "not_implemented"}
