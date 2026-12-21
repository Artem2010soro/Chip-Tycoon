extends Control
## Экран-заглушка Лидербордов. Полноценная реализация в M7.

const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")


func _ready() -> void:
	add_child(HudScript.new())
	add_child(NavBarScript.new())
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)
