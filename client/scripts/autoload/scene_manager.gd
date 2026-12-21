extends Node
## SceneManager — навигация между экранами со стеком сцен.
## Позволяет переключать экраны и возвращаться назад без жёстких связей.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

var _stack: Array[String] = []


func goto_scene(path: String) -> void:
	# Если уже стоим на этой сцене — не дублируем
	if _stack.size() > 0 and _stack.back() == path:
		return
	_stack.push_back(path)
	get_tree().change_scene_to_file(path)


func back() -> void:
	# Кнопка «Назад» всегда куда-то ведёт: если стек пуст/состоит из
	# одного экрана — возвращаемся в главное меню.
	if _stack.size() <= 1:
		_stack.clear()
		_stack.push_back(MAIN_MENU)
		get_tree().change_scene_to_file(MAIN_MENU)
		return
	_stack.pop_back()
	# Переключаемся на предыдущую сцену, не добавляя её в стек повторно
	get_tree().change_scene_to_file(_stack.back())


func clear_stack(root_path: String) -> void:
	_stack.clear()
	_stack.push_back(root_path)
