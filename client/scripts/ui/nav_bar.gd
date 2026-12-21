extends Control
## NavBar — общая нижняя навигация по разделам игры.
## Заменяет список кнопок главного меню: постоянная панель внизу экрана,
## как в мобильных тайкунах. Добавляется на каждый экран.

const SECTIONS := [
	{ "key": "home",        "path": "res://scenes/ui/main_menu.tscn",   "icon": "🏠", "label": "Главная" },
	{ "key": "designer",    "path": "res://scenes/ui/designer.tscn",    "icon": "🔧", "label": "Конструктор" },
	{ "key": "market",      "path": "res://scenes/ui/market.tscn",      "icon": "📊", "label": "Рынок" },
	{ "key": "datacenter",  "path": "res://scenes/ui/datacenter.tscn",  "icon": "🏭", "label": "Дата-центр" },
	{ "key": "lab",         "path": "res://scenes/ui/lab.tscn",         "icon": "🔬", "label": "Лаборатория" },
	{ "key": "hacking",     "path": "res://scenes/ui/hacking.tscn",     "icon": "💻", "label": "Взломы" },
	{ "key": "clan",        "path": "res://scenes/ui/clan.tscn",        "icon": "🏰", "label": "Клан" },
	{ "key": "leaderboard", "path": "res://scenes/ui/leaderboard.tscn", "icon": "🏆", "label": "Топ" },
]

const BAR_HEIGHT := 150.0

var _buttons: Array[Button] = []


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
		btn.custom_minimum_size = Vector2(0, 0)
		btn.pressed.connect(_on_section_pressed.bind(section["path"]))

		var vbox := VBoxContainer.new()
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 4)
		btn.add_child(vbox)

		var icon := Label.new()
		icon.text = str(section["icon"])
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.add_theme_font_size_override("font_size", 48)
		vbox.add_child(icon)

		var label := Label.new()
		label.text = str(section["label"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Color("e0e6f0"))
		vbox.add_child(label)

		hbox.add_child(btn)
		_buttons.append(btn)


func _on_section_pressed(path: String) -> void:
	SceneManager.goto_scene(path)


func highlight(path: String) -> void:
	for btn in _buttons:
		btn.modulate = Color.WHITE
	for i in SECTIONS.size():
		if str(SECTIONS[i]["path"]) == path:
			_buttons[i].modulate = Color("00e5ff")
			return
