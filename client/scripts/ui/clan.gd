extends Control
## Экран-заглушка Клана. Полноценная реализация в M7.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)