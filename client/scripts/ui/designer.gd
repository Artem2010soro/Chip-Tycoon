extends Control
## Экран-заглушка Конструктора чипов. Полноценная реализация в M2.


func _ready() -> void:
	$MarginContainer/VBox/BackBtn.pressed.connect(SceneManager.back)