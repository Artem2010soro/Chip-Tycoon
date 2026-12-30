extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "market"
	section_title = "РЫНОК ЧИПОВ"
	section_subtitle = "ТОРГОВЫЕ СЛОТЫ · ГЛОБАЛЬНЫЙ ТРЕНД 14Д · УСТАРЕВАНИЕ 24Ч"
	accent_color = UiPalette.ACCENT_EMERALD
	planned_widgets = [
		"Баннер глобального 2-недельного тренда рынка и таймер смены спроса",
		"Карточки активных торговых слотов с кривой устаревания (пик 24ч → база)",
		"Кнопки выставления созданных чипов и освобождения старых слотов",
	]
