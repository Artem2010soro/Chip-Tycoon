extends Control
## NavBar — общая нижняя навигация по разделам игры.
## Заменяет список кнопок главного меню: постоянная панель внизу экрана.
## Иконки — строгий минималистичный line-art (SVG, обводка 2px, без заливки),
## цвет #64748B (неактивный) или #5CE1E6 (активный).
##
## SVG загружается в рантайме через Image.load_svg_from_string — это
## избавляет от зависимости от импорта ресурсов редактором и даёт точный
## контроль над цветом обводки через modulate (белая обводка × цвет).

const SECTIONS := [
	{ "key": "designer", "path": "res://scenes/ui/designer.tscn", "icon": "res://assets/icons/chip.svg", "emoji": "🔧", "label": "Конструктор" },
	{ "key": "market", "path": "res://scenes/ui/market.tscn", "icon": "res://assets/icons/market.svg", "emoji": "📊", "label": "Рынок" },
	{ "key": "datacenter", "path": "res://scenes/ui/datacenter.tscn", "icon": "res://assets/icons/datacenter.svg", "emoji": "🏭", "label": "Дата-центр" },
	{ "key": "lab", "path": "res://scenes/ui/lab.tscn", "icon": "res://assets/icons/lab.svg", "emoji": "🔬", "label": "Лаборатория" },
	{ "key": "hacking", "path": "res://scenes/ui/hacking.tscn", "icon": "res://assets/icons/hacking.svg", "emoji": "💻", "label": "Взломы" },
	{ "key": "clan", "path": "res://scenes/ui/clan.tscn", "icon": "res://assets/icons/clan.svg", "emoji": "🏰", "label": "Клан" },
	{ "key": "leaderboard", "path": "res://scenes/ui/leaderboard.tscn", "icon": "res://assets/icons/leaderboard.svg", "emoji": "🏆", "label": "Топ" },
]

const BAR_HEIGHT := 150.0
const SVG_SCALE := 2.0
const COLOR_ACTIVE := Color("5ce1e6")
const COLOR_INACTIVE := Color("64748b")
const COLOR_TEXT := Color("f1f5f9")

var _icons: Array[CanvasItem] = []


func _ready() -> void:
	# Нижняя панель во всю ширину экрана.
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -BAR_HEIGHT
	offset_bottom = 0
	mouse_filter = Control.MOUSE_FILTER_STOP

	var panel := PanelContainer.new()
	panel.name = "NavPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.name = "NavButtons"
	hbox.add_theme_constant_override("separation", 4)
	panel.add_child(hbox)

	for section in SECTIONS:
		var btn := Button.new()
		btn.name = "Nav_%s" % section["key"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_section_pressed.bind(section["path"]))

		var vbox := VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 6)
		btn.add_child(vbox)

		var icon := _make_icon(section)
		vbox.add_child(icon)
		_icons.append(icon)

		var label := Label.new()
		label.text = str(section["label"]).to_upper()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", COLOR_TEXT)
		vbox.add_child(label)

		hbox.add_child(btn)


func _make_icon(section: Dictionary) -> Control:
	var tex := _load_svg_texture(str(section["icon"]))
	if tex == null:
		# Фолбэк на эмодзи, если SVG не удалось прочитать.
		var emoji := Label.new()
		emoji.text = str(section["emoji"])
		emoji.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emoji.add_theme_font_size_override("font_size", 48)
		emoji.modulate = COLOR_INACTIVE
		return emoji

	var texture_rect := TextureRect.new()
	texture_rect.texture = tex
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.custom_minimum_size = Vector2(52, 52)
	texture_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	texture_rect.modulate = COLOR_INACTIVE
	return texture_rect


func _load_svg_texture(path: String) -> ImageTexture:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var svg := file.get_as_text()
	if svg.is_empty():
		return null

	var img := Image.new()
	if img.load_svg_from_string(svg, SVG_SCALE) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _on_section_pressed(path: String) -> void:
	SceneManager.goto_scene(path)


func highlight(path: String) -> void:
	for i in SECTIONS.size():
		var active := str(SECTIONS[i]["path"]) == path
		_icons[i].modulate = COLOR_ACTIVE if active else COLOR_INACTIVE
