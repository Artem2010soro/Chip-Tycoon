extends Control
## Главное меню. Применяет глобальную тёмную hi-tech тему,
## отображает навигационные кнопки во все разделы игры.
## Верхний HUD (деньги/кристаллы/доход + меню аккаунта) общий для всех экранов.

const ThemeScript = preload("res://resources/hi_tech_theme.gd")
const HudScript = preload("res://scripts/ui/hud.gd")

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
	add_child(HudScript.new())
	_build_buttons()


func _build_buttons() -> void:
	var vbox: VBoxContainer = $CenterContainer/VBox

	for key in SECTIONS:
		var btn := Button.new()
		btn.text = SECTIONS[key].label
		btn.pressed.connect(_on_section_pressed.bind(key))
		vbox.add_child(btn)


func _on_section_pressed(key: String) -> void:
	SceneManager.goto_scene(SECTIONS[key].path)
