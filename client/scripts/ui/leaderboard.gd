extends Control
## Экран-заглушка Лидербордов. Полноценная реализация в M7.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)