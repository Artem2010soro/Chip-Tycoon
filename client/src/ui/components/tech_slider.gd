class_name TechSlider
extends Control
## Процедурный векторный ползунок 0..100 (изумрудная линия и круглая ручка как в референсе Настроек).

signal value_changed(new_value: int)

const PADDING_X := 26.0
const THUMB_RADIUS := 22.0

var min_value: int = 0
var max_value: int = 100
var value: int = 30:
	set(v):
		var clamped := clampi(v, min_value, max_value)
		if value != clamped:
			value = clamped
			queue_redraw()

var _dragging: bool = false


func _init(initial_value: int = 30, p_min: int = 0, p_max: int = 100) -> void:
	min_value = p_min
	max_value = maxi(p_min + 1, p_max)
	value = clampi(initial_value, min_value, max_value)
	custom_minimum_size = Vector2(260, 64)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_value_no_signal(new_val: int) -> void:
	value = clampi(new_val, min_value, max_value)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_update_from_local_x(event.position.x)
			accept_event()
		else:
			if _dragging:
				AudioHaptics.tap_feedback(8)
			_dragging = false
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_update_from_local_x(event.position.x)
		accept_event()


func _update_from_local_x(local_x: float) -> void:
	var track_w := maxf(1.0, size.x - PADDING_X * 2.0)
	var ratio := clampf((local_x - PADDING_X) / track_w, 0.0, 1.0)
	var computed := int(roundf(float(min_value) + ratio * float(max_value - min_value)))
	if computed != value:
		value = computed
		value_changed.emit(value)


func _draw() -> void:
	var cy := size.y * 0.5
	var x_start := PADDING_X
	var x_end := maxf(x_start + 1.0, size.x - PADDING_X)
	var ratio := float(value - min_value) / float(maxi(1, max_value - min_value))
	var knob_x := lerpf(x_start, x_end, clampf(ratio, 0.0, 1.0))

	# Неактивный трек справа
	draw_line(Vector2(knob_x, cy), Vector2(x_end, cy), UiPalette.BORDER_HOVER, 5.0, true)
	# Активный неоновый трек слева
	if knob_x > x_start + 1.0:
		draw_line(Vector2(x_start, cy), Vector2(knob_x, cy), UiPalette.ACCENT_EMERALD, 7.0, true)

	# Круглая ручка с изумрудным ободком
	draw_circle(Vector2(knob_x, cy), THUMB_RADIUS, UiPalette.ACCENT_EMERALD)
	draw_circle(Vector2(knob_x, cy), THUMB_RADIUS - 5.0, UiPalette.SURFACE_CARD)
