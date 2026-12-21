extends Control
## Экран-заглушка Взломов (PvP). Полноценная реализация в M6.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)