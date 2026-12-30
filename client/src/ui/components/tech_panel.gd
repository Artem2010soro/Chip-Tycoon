class_name TechPanel
extends PanelContainer
## Базовая инженерная панель-карточка с опциональной шапкой (заголовок капсом слева + мета справа).

enum Tier {
	CARD,
	CARD_ALT,
	SLOT,
	ELEVATED,
}

var body_vbox: VBoxContainer
var _header_row: HBoxContainer
var _title_label: Label
var _meta_label: Label


func _init(
	tier: Tier = Tier.CARD,
	title_text: String = "",
	meta_text: String = "",
	border_override: Color = Color(0, 0, 0, 0),
	padding_h: int = 26,
	padding_v: int = 22
) -> void:
	var bg := UiPalette.SURFACE_CARD
	var border := UiPalette.BORDER_STANDARD
	var radius := 22
	match tier:
		Tier.CARD_ALT:
			bg = UiPalette.SURFACE_CARD_ALT
		Tier.SLOT:
			bg = UiPalette.SURFACE_SLOT
			border = UiPalette.BORDER_SUBTLE
			radius = 18
		Tier.ELEVATED:
			bg = UiPalette.SURFACE_ELEVATED
			border = UiPalette.BORDER_HOVER

	if border_override.a > 0.01:
		border = border_override

	add_theme_stylebox_override("panel", ThemeApplier.make_panel(bg, border, radius, 2, padding_h, padding_v))

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 18)
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(root_col)

	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", 12)
	root_col.add_child(_header_row)

	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_override("font", FontRegistry.get_bold())
	_title_label.add_theme_font_size_override("font_size", 21)
	_title_label.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	_header_row.add_child(_title_label)

	_meta_label = Label.new()
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meta_label.add_theme_font_size_override("font_size", 20)
	_meta_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	_header_row.add_child(_meta_label)

	body_vbox = VBoxContainer.new()
	body_vbox.add_theme_constant_override("separation", 16)
	body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.add_child(body_vbox)

	set_header(title_text, meta_text)


func set_header(title_text: String, meta_text: String = "") -> void:
	_title_label.text = title_text
	_meta_label.text = meta_text
	_header_row.visible = (not title_text.is_empty() or not meta_text.is_empty())
