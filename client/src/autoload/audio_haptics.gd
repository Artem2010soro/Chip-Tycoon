extends Node
## Управление тактильным откликом, звуками и режимом энергосбережения 30 FPS (Autoload: AudioHaptics).

var haptics_enabled: bool = true
var battery_saver_enabled: bool = false


func apply_settings(settings: Dictionary) -> void:
	haptics_enabled = bool(settings.get("haptics_enabled", true))
	set_battery_saver(bool(settings.get("battery_saver", false)))


func set_battery_saver(enabled: bool) -> void:
	battery_saver_enabled = enabled
	Engine.max_fps = 30 if enabled else 60
	EventBus.power_saving_changed.emit(enabled)


func tap_feedback(duration_ms: int = 12) -> void:
	if not haptics_enabled:
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)
