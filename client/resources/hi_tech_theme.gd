extends Theme

## Тёмная hi-tech тема для Silicon & Server Tycoon.
## Стиль: строгий минималистичный хай-тек, неоновые акценты,
## стилизация под инженерные чертежи.

func _init() -> void:
	# --- Базовые цвета ---
	var _bg_dark    := Color("0b0e14")   # #0B0E14 — основной фон
	var panel_dark := Color("131820")   # #131820 — панели
	var accent     := Color("00e5ff")   # #00E5FF — неоновый акцент (циан)
	var accent_dim := Color("008899")   # приглушённый акцент
	var text_bright := Color("e0e6f0")  # яркий текст
	var _text_dim   := Color("8890a0")   # приглушённый текст (используется в M1+)
	var _red_warn   := Color("ff4444")   # предупреждения / тепло (используется в M2+)
	var _orange_warn:= Color("ff8800")   # троттлинг (используется в M2+)
	var _green_ok   := Color("00e676")   # успех (используется в M3+)

	default_font = SystemFont.new()
	default_font_size = 32

	# --- Стиль Panel ---
	set_stylebox("panel", "Panel", _panel_stylebox(panel_dark))

	# --- Стиль Button ---
	set_stylebox("normal", "Button", _button_stylebox(accent_dim, "normal"))
	set_stylebox("hover", "Button", _button_stylebox(accent, "hover"))
	set_stylebox("pressed", "Button", _button_stylebox(Color("00b8cc"), "pressed"))
	set_color("font_color", "Button", text_bright)
	set_color("font_hover_color", "Button", Color.BLACK)

	# --- Стиль Label ---
	set_color("font_color", "Label", text_bright)

	# --- Стиль LineEdit ---
	set_stylebox("normal", "LineEdit", _panel_stylebox(panel_dark, 2, accent_dim * 0.5))
	set_color("font_color", "LineEdit", text_bright)

	# --- Стиль ProgressBar ---
	set_stylebox("background", "ProgressBar", _panel_stylebox(panel_dark))
	set_stylebox("fill", "ProgressBar", _panel_stylebox(accent_dim))
	set_color("font_color", "ProgressBar", text_bright)


func _panel_stylebox(color: Color, border: float = 2, border_color: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_width_left = int(border)
	sb.border_width_right = int(border)
	sb.border_width_top = int(border)
	sb.border_width_bottom = int(border)
	sb.border_color = border_color
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	return sb


func _button_stylebox(color: Color, _state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_color = color.lightened(0.3)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb