extends Control
## Главное меню. Применяет глобальную тёмную hi-tech тему
## и отображает стартовый экран. Навигация появится в M1.

const ThemeScript = preload("res://resources/hi_tech_theme.gd")


func _ready() -> void:
	# Применяем тему ко всему дереву UI (переживает смену сцены).
	get_tree().root.theme = ThemeScript.new()
