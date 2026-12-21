extends Control
## Главное меню. Применяет глобальную тёмную hi-tech тему,
## отображает общий HUD сверху, крупный заголовок по центру и
## нижнюю навигацию по всем разделам игры (как в мобильных тайкунах).

const ThemeScript = preload("res://resources/hi_tech_theme.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")


func _ready() -> void:
	get_tree().root.theme = ThemeScript.new()
	SceneManager.clear_stack("res://scenes/ui/main_menu.tscn")
	add_child(HudScript.new())
	add_child(NavBarScript.new())
