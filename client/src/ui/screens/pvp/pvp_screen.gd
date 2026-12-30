extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "pvp"
	section_title = "PVP-ВЗЛОМЫ ЦОД"
	section_subtitle = "МАТЧМЕЙКИНГ · СКРИПТЫ-ЭКСПЛОЙТЫ · 3 ВЕКТОРА БОЯ"
	accent_color = UiPalette.ACCENT_RED
	planned_widgets = [
		"Боевая сводка атакующего: Рейтинг ELO, Вычисления, Сеть и Защита/Охлаждение",
		"Список 3–5 дата-центров целей с наградами ($, Очки технологий) и рероллом",
		"Слот выбора расходника-эксплойта и экран тактического пробоя Firewall",
	]
