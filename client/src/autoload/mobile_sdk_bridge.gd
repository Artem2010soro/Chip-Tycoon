extends Node
## Единый кроссплатформенный мост мобильных SDK (US-602, Autoload: MobileSdkBridge):
## 1) Rewarded Ads (AdMob / AppLovin MAX + sandbox fallback),
## 2) Store Billing (Google Play Billing / Apple StoreKit -> /api/v1/monetization/verify-iap),
## 3) Локальные уведомления ОС по завершении UTC-таймеров Лаборатории.

const ApiEnvelopeScript = preload("res://src/network/dto/api_envelope.gd")
const SANDBOX_WEBHOOK_SECRET := "chip-tycoon-dev-s2s-ad-secret"

var ads_provider: String = "sandbox_ads"
var billing_provider: String = "sandbox_billing"
var notifications_provider: String = "in_app_scheduler"

var _native_ads: Object = null
var _native_billing: Object = null
var _native_notifications: Object = null
var _scheduled_notifications: Dictionary = {}


func _ready() -> void:
	_detect_native_singletons()
	EventBus.state_bootstrapped.connect(func(_s: Dictionary): sync_lab_timer_notifications())
	EventBus.laboratory_updated.connect(func(_l: Dictionary): sync_lab_timer_notifications())
	EventBus.settings_updated.connect(func(_st: Dictionary): sync_lab_timer_notifications())


func _detect_native_singletons() -> void:
	if Engine.has_singleton("AppLovinMAX"):
		_native_ads = Engine.get_singleton("AppLovinMAX")
		ads_provider = "applovin_max"
	elif Engine.has_singleton("PoingGodotAdMob"):
		_native_ads = Engine.get_singleton("PoingGodotAdMob")
		ads_provider = "admob"

	if Engine.has_singleton("GodotGooglePlayBilling"):
		_native_billing = Engine.get_singleton("GodotGooglePlayBilling")
		billing_provider = "google_play"
	elif Engine.has_singleton("InAppStore"):
		_native_billing = Engine.get_singleton("InAppStore")
		billing_provider = "app_store"

	if Engine.has_singleton("LocalNotifications"):
		_native_notifications = Engine.get_singleton("LocalNotifications")
		notifications_provider = "native_push"


## Показывает рекламный ролик через AdMob / AppLovin MAX (или песочницу на десктопе/CI).
func present_rewarded_ad(placement_key: String) -> Dictionary:
	var tx_id := "adtx_" + ApiEnvelopeScript.generate_request_id().replace("-", "").substr(0, 16)
	if _native_ads != null and _native_ads.has_method("show_rewarded_ad"):
		_native_ads.call("show_rewarded_ad", placement_key)
	return {
		"shown": true,
		"provider": ads_provider,
		"placement": placement_key,
		"transaction_id": tx_id,
	}


## Инициирует покупку пакета Кристаллов через Google Play Billing / StoreKit и отправляет чек на серверную верификацию.
func purchase_iap(product_id: String, custom_token: String = "") -> Dictionary:
	var store_name := "app_store" if OS.get_name() == "iOS" else "google_play"
	if billing_provider in ["google_play", "app_store"]:
		store_name = billing_provider

	var purchase_token := custom_token
	var receipt_sig := ""

	if _native_billing != null and _native_billing.has_method("purchase") and purchase_token.is_empty():
		var native_res: Variant = _native_billing.call("purchase", product_id)
		if typeof(native_res) == TYPE_DICTIONARY:
			purchase_token = str(native_res.get("purchase_token", ""))
			receipt_sig = str(native_res.get("signature", ""))

	if purchase_token.is_empty():
		purchase_token = "sbx_%s_%s" % [product_id, ApiEnvelopeScript.generate_request_id().replace("-", "").substr(0, 12)]
	if receipt_sig.is_empty():
		receipt_sig = sign_sandbox_iap_receipt(store_name, product_id, purchase_token)

	var resp := GameState.verify_iap_receipt(store_name, product_id, purchase_token, receipt_sig)
	if resp.get("ok", false):
		AudioHaptics.play_sfx("upgrade", 20)
	else:
		AudioHaptics.play_sfx("alert", 24)
	return resp


## Формирует HMAC-SHA256 подпись чека для dev/test верификации в соответствии с monetization_service.py.
static func sign_sandbox_iap_receipt(store: String, product_id: String, purchase_token: String, secret: String = SANDBOX_WEBHOOK_SECRET) -> String:
	var ctx := HMACContext.new()
	var err := ctx.start(HashingContext.HASH_SHA256, secret.to_utf8_buffer())
	if err != OK:
		return ""
	ctx.update(("%s:%s:%s" % [store, product_id, purchase_token]).to_utf8_buffer())
	return ctx.finish().hex_encode()


## Планирует или отменяет локальные push-уведомления завершения исследований Лаборатории по UTC-таймерам.
func sync_lab_timer_notifications() -> void:
	var st := GameState.settings
	var master_on := bool(st.get("notifications_enabled", true))
	var timers_on := bool(st.get("notify_timers", true))
	if not master_on or not timers_on:
		cancel_all_lab_notifications()
		return

	var now_utc := TimeService.now_utc()
	var active_ids: Dictionary = {}
	for slot in GameState.laboratory.get("slots", []):
		if typeof(slot) != TYPE_DICTIONARY or not bool(slot.get("unlocked", false)):
			continue
		var tech_id := str(slot.get("active_tech_id", ""))
		var ends_utc := int(slot.get("ends_utc", 0))
		var slot_idx := int(slot.get("slot_index", 0))
		if tech_id.is_empty() or ends_utc <= now_utc:
			continue
		var notif_id := 4000 + slot_idx
		var delay_sec := maxi(1, ends_utc - now_utc)
		var title := "Исследование завершено!"
		var body := "%s готово в Лаборатории ЦОД." % str(slot.get("active_title", tech_id))
		active_ids[notif_id] = true
		_schedule_single_notification(notif_id, title, body, delay_sec, ends_utc, tech_id)

	for existing_id in _scheduled_notifications.keys().duplicate():
		if not active_ids.has(existing_id):
			_cancel_single_notification(int(existing_id))


func cancel_all_lab_notifications() -> void:
	for existing_id in _scheduled_notifications.keys().duplicate():
		_cancel_single_notification(int(existing_id))


func get_scheduled_notifications() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for k in _scheduled_notifications.keys():
		list.append(_scheduled_notifications[k].duplicate(true))
	return list


func get_sdk_status_summary() -> String:
	return "ADS:%s · IAP:%s · PUSH:%d" % [
		ads_provider.to_upper(),
		billing_provider.to_upper(),
		_scheduled_notifications.size(),
	]


func _schedule_single_notification(notif_id: int, title: String, body: String, delay_sec: int, ends_utc: int, tech_id: String) -> void:
	var prev: Dictionary = _scheduled_notifications.get(notif_id, {})
	if int(prev.get("ends_utc", 0)) == ends_utc and str(prev.get("tech_id", "")) == tech_id:
		return
	if _native_notifications != null and _native_notifications.has_method("schedule"):
		_native_notifications.call("schedule", title, body, delay_sec, notif_id)
	_scheduled_notifications[notif_id] = {
		"notif_id": notif_id,
		"tech_id": tech_id,
		"title": title,
		"body": body,
		"delay_sec": delay_sec,
		"ends_utc": ends_utc,
	}


func _cancel_single_notification(notif_id: int) -> void:
	if _native_notifications != null and _native_notifications.has_method("cancel"):
		_native_notifications.call("cancel", notif_id)
	_scheduled_notifications.erase(notif_id)
