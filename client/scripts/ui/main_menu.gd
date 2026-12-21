extends Control
## Главное меню. Применяет глобальную тёмную hi-tech тему,
## отображает навигационные кнопки во все разделы игры.

const ThemeScript = preload("res://resources/hi_tech_theme.gd")

const SECTIONS := {
	"designer":   { path = "res://scenes/ui/designer.tscn",   label = "🔧  Конструктор" },
	"market":     { path = "res://scenes/ui/market.tscn",      label = "📊  Рынок" },
	"datacenter": { path = "res://scenes/ui/datacenter.tscn",  label = "🏭  Дата-центр" },
	"lab":        { path = "res://scenes/ui/lab.tscn",         label = "🔬  Лаборатория" },
	"hacking":    { path = "res://scenes/ui/hacking.tscn",     label = "💻  Взломы" },
	"clan":       { path = "res://scenes/ui/clan.tscn",        label = "🏰  Клан" },
	"leaderboard":{ path = "res://scenes/ui/leaderboard.tscn", label = "🏆  Лидерборды" },
}


func _ready() -> void:
	get_tree().root.theme = ThemeScript.new()
	SceneManager.clear_stack("res://scenes/ui/main_menu.tscn")
	_build_buttons()


func _build_buttons() -> void:
	var vbox: VBoxContainer = $CenterContainer/VBox

	# Заголовок и подзаголовок уже есть в сцене.

	for key in SECTIONS:
		var btn := Button.new()
		btn.text = SECTIONS[key].label
		btn.pressed.connect(_on_section_pressed.bind(key))
		vbox.add_child(btn)

	# Отображение баланса
	var balance_label := Label.new()
	balance_label.name = "BalanceLabel"
	balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(balance_label)
	_update_balance()
	EventBus.money_changed.connect(_update_balance)


func _on_section_pressed(key: String) -> void:
	SceneManager.goto_scene(SECTIONS[key].path)


func _update_balance(_new_value: int = 0) -> void:
	var label: Label = $CenterContainer/VBox/BalanceLabel
	label.text = "💰 %d  |  💎 %d  |  ⚙️ %d" % [
		GameState.profile.money,
		GameState.profile.crystals,
		GameState.profile.tech_points
	]