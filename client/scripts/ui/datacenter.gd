extends Control
## Экран-заглушка Дата-центра. Полноценная реализация в M4.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)