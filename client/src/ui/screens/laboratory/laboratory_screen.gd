extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "laboratory"
	section_title = "ИССЛЕДОВАНИЯ"
	section_subtitle = "ТРЕБУЕТ ВРЕМЕНИ · СИНХРОНИЗАЦИЯ ТАЙМЕРОВ ПО UTC"
	accent_color = UiPalette.ACCENT_CYAN
	planned_widgets = [
		"Горизонтальные вкладки: ЧИПЫ И МОДУЛИ | СЕТКА И СЛОТЫ | ЦОД | БЕСКОНЕЧНЫЕ",
		"Слоты активных исследований с прогресс-баром, скипом за Кристаллы и рекламу",
		"Карточки технологий с предпросмотром эффекта (+50% → +55%) и запуском таймера",
	]
