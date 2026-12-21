extends Node
## GameState — единственный источник истины на клиенте.
## Хранит профиль игрока, валюты, прогресс лаборатории, список чипов
## и конфигурацию дата-центра. Все изменения валидируются здесь.
##
## Пассивный доход рынка и дата-центра начисляется автоматически на
## основной счёт (деньги) без ручного сбора.

const MarketServiceScript = preload("res://scripts/services/market_service.gd")
const DatacenterServiceScript = preload("res://scripts/services/datacenter_service.gd")

var profile: PlayerProfile

# Накопленная дробная часть дохода, чтобы не терять центы при начислении.
var _pending_money: float = 0.0
var _tick: float = 0.0
var _cached_per_sec: float = 0.0


func _ready() -> void:
	profile = PlayerProfile.new()
	profile.set_defaults()
	_apply_offline_income()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:
		_tick -= 1.0
		_cached_per_sec = _passive_income_per_second()

	_pending_money += _cached_per_sec * delta
	_flush_pending_money()


## Суммарный пассивный доход в секунду: рынок + дата-центр.
func _passive_income_per_second() -> float:
	var per_min := MarketServiceScript.total_income_per_min(profile)
	per_min += float(DatacenterServiceScript.economy_per_min(profile).get("net", 0.0))
	return per_min / 60.0


## Разовый «догон» офлайн-дохода при запуске игры (с учётом лимита).
func _apply_offline_income() -> void:
	var now := Time.get_unix_time_from_system()
	_pending_money += MarketServiceScript.accumulated_income(profile, now)
	_pending_money += DatacenterServiceScript.accumulated_income(profile, now)
	profile.last_income_claim = now
	profile.last_dc_claim = now
	_flush_pending_money()


## Переводит целые доллары из дробного накопителя на основной счёт.
func _flush_pending_money() -> void:
	if _pending_money >= 1.0:
		var whole := int(floor(_pending_money))
		profile.money += whole
		_pending_money -= float(whole)
		EventBus.money_changed.emit(profile.money)
	elif _pending_money <= -1.0:
		var whole := int(ceil(_pending_money))
		profile.money += whole
		_pending_money -= float(whole)
		EventBus.money_changed.emit(profile.money)
