extends Node
## SceneManager — навигация между экранами со стеком сцен.
## Позволяет переключать экраны и возвращаться назад без жёстких связей.

var _stack: Array[String] = []


func goto_scene(path: String) -> void:
	# Если уже стоим на этой сцене — не дублируем
	if _stack.size() > 0 and _stack.back() == path:
		return
	_stack.push_back(path)
	get_tree().change_scene_to_file(path)


func back() -> void:
	if _stack.size() <= 1:
		return
	_stack.pop_back()
	# После pop_back() берём предыдущую сцену из стека
	var prev := _stack.back()
	_stack.pop_back()
	# Запоминаем текущий путь, чтобы потом его не дублировать
	goto_scene(prev)


func clear_stack(root_path: String) -> void:
	_stack.clear()
	_stack.push_back(root_path)
