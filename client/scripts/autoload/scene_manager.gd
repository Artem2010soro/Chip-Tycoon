extends Node
## SceneManager — навигация между экранами со стеком сцен.
## Позволяет переключать экраны и возвращаться назад без жёстких связей.

var _stack: Array[String] = []


func goto_scene(path: String) -> void:
	_stack.push_back(path)
	get_tree().change_scene_to_file(path)


func back() -> void:
	if _stack.size() <= 1:
		return
	_stack.pop_back()
	get_tree().change_scene_to_file(_stack.back())


func clear_stack(root_path: String) -> void:
	_stack.clear()
	_stack.push_back(root_path)
