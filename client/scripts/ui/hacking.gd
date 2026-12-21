extends Control
## Экран-заглушка Взломов (PvP). Полноценная реализация в M6.

const HudScript = preload("res://scripts/ui/hud.gd")


func _ready() -> void:
	add_child(HudScript.new())
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)
