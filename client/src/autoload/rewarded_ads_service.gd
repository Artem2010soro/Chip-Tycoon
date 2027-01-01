extends Node
## Единый мок-провайдер всех 5 точек Rewarded Ads из GDD §9.2 (Autoload: RewardedAdsService).
## Точки: 1) afk_double, 2) profit_boost_x2, 3) lab_skip_15m, 4) pvp_free_reroll, 5) dc_spontaneous_bonus.

const SPONTANEOUS_INTERVAL_SEC := 75.0

enum Placement {
	AFK_DOUBLE,
	PROFIT_BOOST_X2,
	LAB_SKIP_15M,
	PVP_FREE_REROLL,
	DC_SPONTANEOUS_BONUS,
}

var ads_watched_session: int = 0
var spontaneous_bonus_ready: bool = true
var _spontaneous_timer: float = 0.0


func _ready() -> void:
	set_process(not spontaneous_bonus_ready)


func _process(delta: float) -> void:
	if spontaneous_bonus_ready:
		set_process(false)
		return
	_spontaneous_timer += delta
	if _spontaneous_timer >= SPONTANEOUS_INTERVAL_SEC:
		_spontaneous_timer = 0.0
		spontaneous_bonus_ready = true
		set_process(false)
		EventBus.spontaneous_bonus_changed.emit(true)


## Запускает показ рекламы за вознаграждение через MobileSdkBridge и выполняет соответствующее действие через GameState/BackendGateway.
func show_rewarded_ad(placement: Placement, context: Dictionary = {}) -> Dictionary:
	AudioHaptics.tap_feedback(12)
	var ad_session := MobileSdkBridge.present_rewarded_ad(str(Placement.keys()[int(placement)]).to_lower())
	if not bool(ad_session.get("shown", false)):
		return {"ok": false, "error": {"code": "AD_NOT_READY", "message": "Рекламный ролик сейчас недоступен."}}
	ads_watched_session += 1
	var resp: Dictionary = {}

	match placement:
		Placement.AFK_DOUBLE:
			resp = GameState.claim_afk_income(true)
		Placement.PROFIT_BOOST_X2:
			resp = GameState.purchase_shop_offer("ad_boost_x2")
		Placement.LAB_SKIP_15M:
			var slot_idx := int(context.get("slot_index", 1))
			resp = GameState.speedup_lab_research(slot_idx, "rewarded_ad")
		Placement.PVP_FREE_REROLL:
			resp = GameState.reroll_pvp_targets("rewarded_ad")
		Placement.DC_SPONTANEOUS_BONUS:
			if not spontaneous_bonus_ready:
				return {"ok": false, "error": {"code": "BONUS_COOLDOWN", "message": "Спонтанный бонус ещё заряжается."}}
			resp = GameState.claim_spontaneous_ad_bonus()
			if resp.get("ok", false):
				spontaneous_bonus_ready = false
				_spontaneous_timer = 0.0
				set_process(true)
				EventBus.spontaneous_bonus_changed.emit(false)

	if resp.get("ok", false):
		EventBus.rewarded_ad_completed.emit(int(placement), resp.get("data", {}))
	return resp
