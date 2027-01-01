class_name ModalLayer
extends Control
## Слой сервисных модальных окон (Профиль, Настройки, Таблицы лидеров, Магазин/Задания) с возвратом по стеку.

var _backdrop: ColorRect
var _host_margin: MarginContainer
var _center: CenterContainer
var _active_modal: ModalFrame
var _current_modal_id: String = ""
var _return_modal_id: String = ""


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_layer()
	EventBus.modal_requested.connect(open_modal)


func _build_layer() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = UiPalette.BG_MODAL_DIM
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	_host_margin = MarginContainer.new()
	_host_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host_margin.add_theme_constant_override("margin_left", 36)
	_host_margin.add_theme_constant_override("margin_right", 36)
	_host_margin.add_theme_constant_override("margin_top", 84)
	_host_margin.add_theme_constant_override("margin_bottom", 84)
	_host_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_host_margin)

	_center = CenterContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host_margin.add_child(_center)


func open_modal(modal_id: String, payload: Dictionary = {}) -> void:
	_clear_active_modal()
	_current_modal_id = modal_id
	_return_modal_id = str(payload.get("return_to", ""))

	match modal_id:
		"profile":
			_active_modal = ProfileModal.new()
		"leaderboards":
			_active_modal = LeaderboardsModal.new()
		"settings":
			_active_modal = SettingsModal.new()
		"shop":
			_active_modal = ShopQuestsModal.new(str(payload.get("tab", "offers")))
		"quests":
			_active_modal = ShopQuestsModal.new("quests")
		"update":
			_active_modal = UpdateModal.new()
		"afk_income":
			_active_modal = AfkIncomeModal.new()
		_:
			_active_modal = ProfileModal.new()

	_active_modal.custom_minimum_size = Vector2(980, 0)
	_active_modal.close_requested.connect(_on_modal_close_pressed)
	_center.add_child(_active_modal)

	visible = true
	modulate.a = 0.0
	_active_modal.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.13)
	tw.tween_property(_active_modal, "scale", Vector2(1.0, 1.0), 0.15)


func close_modal() -> void:
	if not visible:
		return
	var closed_id := _current_modal_id
	_current_modal_id = ""
	_return_modal_id = ""
	_clear_active_modal()
	visible = false
	EventBus.modal_closed.emit(closed_id)


func _on_modal_close_pressed() -> void:
	if not _return_modal_id.is_empty():
		var target := _return_modal_id
		_return_modal_id = ""
		open_modal(target, {})
	else:
		close_modal()


func _clear_active_modal() -> void:
	if _active_modal != null and is_instance_valid(_active_modal):
		_active_modal.queue_free()
	_active_modal = null


func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		AudioHaptics.tap_feedback()
		close_modal()
