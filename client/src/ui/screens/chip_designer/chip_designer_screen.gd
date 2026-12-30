extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "chip_designer"
	section_title = "КОНСТРУКТОР ЧИПОВ"
	section_subtitle = "АРХИТЕКТУРЫ CPU / GPU / TPU · СЕТКА · ТЕПЛОВИЗОР"
	accent_color = UiPalette.ACCENT_CYAN
	planned_widgets = [
		"Переключатель архитектуры (CPU / GPU / TPU) и режим «Схема ↔ Тепловизор»",
		"Интерактивная подложка 4×4+ с подсветкой бонусов соседства модулей",
		"Инженерная сводка мощностей, Вт, TDP и локального троттлинга в реальном времени",
		"Нижняя палитра ядер, кэша L1–L3, контроллеров памяти и кнопки выпуска",
	]
