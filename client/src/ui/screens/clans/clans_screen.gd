extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "clans"
	section_title = "КЛАНЫ И ВОЙНЫ"
	section_subtitle = "ДО 20 УЧАСТНИКОВ · КЛАНОВЫЙ ЦОД · СУНДУКИ ТОП-3"
	accent_color = UiPalette.ACCENT_PURPLE_LIGHT
	planned_widgets = [
		"Шапка клана, недельный рейтинг войны и индикатор личного минимального вклада",
		"Пул лучших чипов участников и конфигуратор Кланового ЦОД",
		"Управление составом (Глава / Зам / Участник) и долями распределения дохода (%)",
	]
