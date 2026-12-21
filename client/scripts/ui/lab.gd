extends Control
## Экран-заглушка Лаборатории. Полноценная реализация в M5.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)