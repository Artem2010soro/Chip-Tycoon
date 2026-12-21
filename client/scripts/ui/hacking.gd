extends Control
## Экран-заглушка Взломов (PvP). Полноценная реализация в M6.

const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")


func _ready() -> void:
	add_child(HudScript.new())
	add_child(NavBarScript.new())
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)
