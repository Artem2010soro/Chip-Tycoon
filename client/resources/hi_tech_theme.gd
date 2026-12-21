extends Theme

## Строгая минималистичная hi-tech тема Silicon & Server Tycoon.
## Палитра:
##   фон #090C0E, карточки #13191D, вложенные элементы #1A2227,
##   рамки 1px #263238, скругления 8px (6px у кнопок),
##   акценты: бирюзовый #5CE1E6, зелёный #38D98A, янтарный #F59E0B,
##   красный #EF4444, текст #F1F5F9 / #64748B.
## Без теней и градиентов.

const BG       := Color("090c0e")
const CARD     := Color("13191d")
const NESTED   := Color("1a2227")
const BORDER   := Color("263238")
const ACCENT   := Color("5ce1e6")
const GREEN    := Color("38d98a")
const AMBER    := Color("f59e0b")
const RED      := Color("ef4444")
const TEXT     := Color("f1f5f9")
const TEXT_DIM := Color("64748b")


func _init() -> void:
	# Технический моноширинный шрифт с лёгким трекингом.
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray([
		"Consolas", "Courier New", "JetBrains Mono", "DejaVu Sans Mono", "monospace",
	])

	var tracked := FontVariation.new()
	tracked.base_font = mono
	tracked.spacing_glyph = 1
	tracked.spacing_space = 1

	default_font = tracked
	default_font_size = 32

	# --- Панели / карточки ---
	set_stylebox("panel", "Panel", _box(CARD, 1, BORDER, 8))
	set_stylebox("panel", "PanelContainer", _box(CARD, 1, BORDER, 8))
	set_stylebox("panel", "PopupPanel", _box(CARD, 1, BORDER, 8))

	# --- Кнопки (мелкие скругления 6px) ---
	set_stylebox("normal", "Button", _box(NESTED, 1, BORDER, 6))
	set_stylebox("hover", "Button", _box(NESTED, 1, ACCENT, 6))
	set_stylebox("pressed", "Button", _box(ACCENT, 1, ACCENT, 6))
	set_stylebox("disabled", "Button", _box(NESTED, 1, BORDER, 6))
	set_stylebox("focus", "Button", _box(NESTED, 1, ACCENT, 6))
	set_color("font_color", "Button", TEXT)
	set_color("font_hover_color", "Button", TEXT)
	set_color("font_pressed_color", "Button", BG)
	set_color("font_disabled_color", "Button", TEXT_DIM)
	set_color("font_focus_color", "Button", TEXT)

	# --- Выпадающие списки (OptionButton) ---
	set_stylebox("normal", "OptionButton", _box(NESTED, 1, BORDER, 6))
	set_stylebox("hover", "OptionButton", _box(NESTED, 1, ACCENT, 6))
	set_stylebox("pressed", "OptionButton", _box(ACCENT, 1, ACCENT, 6))
	set_stylebox("disabled", "OptionButton", _box(NESTED, 1, BORDER, 6))
	set_color("font_color", "OptionButton", TEXT)

	# --- Текст ---
	set_color("font_color", "Label", TEXT)

	# --- Поля ввода ---
	set_stylebox("normal", "LineEdit", _box(NESTED, 1, BORDER, 8))
	set_stylebox("focus", "LineEdit", _box(NESTED, 1, ACCENT, 8))
	set_color("font_color", "LineEdit", TEXT)

	# --- Прогресс ---
	set_stylebox("background", "ProgressBar", _box(NESTED, 1, BORDER, 6))
	set_stylebox("fill", "ProgressBar", _box(GREEN, 0, Color.TRANSPARENT, 6))
	set_color("font_color", "ProgressBar", TEXT)


func _box(bg: Color, border_w: int, border_c: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.border_color = border_c
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.shadow_color = Color.TRANSPARENT
	return sb
