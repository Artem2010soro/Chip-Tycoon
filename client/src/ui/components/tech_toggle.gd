class_name TechToggle
extends Control
## Процедурный векторный тумблер-капсула с плавной Tween-анимацией без фонового _process().

signal toggled_value(enabled: bool)

var is_on: bool = false
var _anim_t: float = 0.0:
	set(v):
		_anim_t = v
		queue_redraw()
var _tween: Tween


func _init(initial_on: bool = false) -> void:
	custom_minimum_size = Vector2(114, 60)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_state_no_signal(initial_on)


func set_state_no_signal(enabled: bool) -> void:
	is_on = enabled
	_anim_t = 1.0 if enabled else 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		is_on = not is_on
		AudioHaptics.tap_feedback()
		_animate_to(1.0 if is_on else 0.0)
		toggled_value.emit(is_on)
		accept_event()


func _animate_to(target: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_anim_t", target, 0.12)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var radius := int(roundf(h * 0.5))

	var bg := UiPalette.SURFACE_DISABLED.lerp(UiPalette.ACCENT_EMERALD_DIM, _anim_t)
	var border := UiPalette.BORDER_HOVER.lerp(UiPalette.ACCENT_EMERALD, _anim_t)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, Rect2(Vector2.ZERO, size))

	var knob_r := h * 0.34
	var left_x := h * 0.5
	var right_x := w - h * 0.5
	var knob_x := lerpf(left_x, right_x, _anim_t)
	var knob_col := UiPalette.TEXT_MUTED.lerp(UiPalette.ACCENT_EMERALD, _anim_t)
	draw_circle(Vector2(knob_x, h * 0.5), knob_r, knob_col)
