extends "res://src/ui/components/screen_scaffold.gd"


func _init() -> void:
	tab_key = "datacenter"
	section_title = "ДАТА-ЦЕНТР (ЦОД)"
	section_subtitle = "СТОЙКИ · ЭНЕРГОСЕТЬ PSU · ОТВОД ТЕПЛА · БАЛАНС МОЩНОСТИ"
	accent_color = UiPalette.ACCENT_AMBER
	planned_widgets = [
		"Сводка телеметрии: Валовый доход / Счета за свет ($/мин) / Чистая прибыль",
		"Центральная мнемосхема: синергия CPU, PSU (кВт), стойки с импульсами шин и радиатор",
		"Панель распределения мощностей: Фарм $ / Защита Firewall / Резерв Атаки (с КД)",
		"Нижние карточки апгрейдов стоек, подстанций питания и чиллеров охлаждения",
	]
