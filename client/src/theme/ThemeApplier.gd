class_name ThemeApplier
extends RefCounted
## Фабрика векторных стилей StyleBoxFlat для карточек, слотов, кнопок и вкладок (1080x2400).


static func make_panel(
	bg_color: Color = UiPalette.SURFACE_CARD,
	border_color: Color = UiPalette.BORDER_STANDARD,
	corner_radius: int = 20,
	border_width: int = 2,
	padding_h: int = 24,
	padding_v: int = 20
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = padding_h
	sb.content_margin_right = padding_h
	sb.content_margin_top = padding_v
	sb.content_margin_bottom = padding_v
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.25
	return sb


static func make_pill(
	bg_color: Color,
	border_color: Color = Color(0.0, 0.0, 0.0, 0.0),
	corner_radius: int = 26,
	border_width: int = 2,
	padding_h: int = 22,
	padding_v: int = 12
) -> StyleBoxFlat:
	return make_panel(bg_color, border_color, corner_radius, border_width, padding_h, padding_v)


static func apply_button_styles(
	btn: Button,
	normal_bg: Color,
	border_col: Color,
	font_col: Color,
	corner_radius: int = 16,
	border_width: int = 2,
	pad_h: int = 22,
	pad_v: int = 14
) -> void:
	var normal := make_panel(normal_bg, border_col, corner_radius, border_width, pad_h, pad_v)
	var hover := make_panel(normal_bg.lightened(0.08), border_col.lightened(0.15), corner_radius, border_width, pad_h, pad_v)
	var pressed := make_panel(normal_bg.darkened(0.12), border_col, corner_radius, border_width, pad_h, pad_v)
	var disabled := make_panel(UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, corner_radius, border_width, pad_h, pad_v)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)

	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)
	btn.add_theme_color_override("font_disabled_color", UiPalette.TEXT_DISABLED)


static func style_line_edit(edit: LineEdit) -> void:
	var normal := make_panel(UiPalette.SURFACE_SLOT, UiPalette.BORDER_STANDARD, 14, 2, 18, 12)
	var focus := make_panel(UiPalette.SURFACE_SLOT, UiPalette.ACCENT_CYAN, 14, 2, 18, 12)
	edit.add_theme_stylebox_override("normal", normal)
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	edit.add_theme_color_override("font_placeholder_color", UiPalette.TEXT_MUTED)
	edit.add_theme_color_override("caret_color", UiPalette.ACCENT_CYAN)
