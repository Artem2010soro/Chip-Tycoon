extends Control
## Экран-заглушка Лидербордов. Полноценная реализация в M7.

const HudScript = preload("res://scripts/ui/hud.gd")


func _ready() -> void:
	add_child(HudScript.new())
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)
