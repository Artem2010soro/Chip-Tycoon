extends Control
## Экран-заглушка Рынка. Полноценная реализация в M3.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)