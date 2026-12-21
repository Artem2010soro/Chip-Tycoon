extends Control
## Лаборатория (M5): две вкладки — «Обычные улучшения» (дерево конечных
## технологий) и «Бесконечные улучшения». Таймеры считаются по UTC-времени,
## старт тратит Деньги и Техноочки, ускорение — Кристаллы.

const LabServiceScript = preload("res://scripts/services/lab_service.gd")
const HudScript = preload("res://scripts/ui/hud.gd")


func _ready() -> void:
	LabServiceScript.load_config()
	add_child(HudScript.new())
	$MarginContainer/VBox/TopBar/BackBtn.pressed.connect(SceneManager.back)
	$MarginContainer/VBox/ActivePanel/SkipBtn.pressed.connect(_on_skip)

	# Подписи вкладок.
	$MarginContainer/VBox/Tabs.set_tab_title(0, "🧪  Обычные улучшения")
	$MarginContainer/VBox/Tabs.set_tab_title(1, "♾️  Бесконечные улучшения")

	# Автообновление таймера раз в секунду.
	var timer := Timer.new()
	timer.name = "RefreshTimer"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	add_child(timer)

	_refresh()


func _on_tick() -> void:
	Backend.poll_research()
	_refresh()


func _refresh() -> void:
	var profile: PlayerProfile = GameState.profile
	var now := Time.get_unix_time_from_system()

	_refresh_active(profile, now)
	_build_tech_tree(profile)
	_build_endless(profile)


func _refresh_active(profile: PlayerProfile, now: float) -> void:
	var panel: VBoxContainer = $MarginContainer/VBox/ActivePanel
	var label: Label = panel.get_node("ActiveLabel")
	var skip_btn: Button = panel.get_node("SkipBtn")

	if profile.active_research_id.is_empty():
		label.text = "🧪 Нет активных исследований"
		skip_btn.disabled = true
		skip_btn.text = "⏩ Ускорить"
		return

	var remaining := LabServiceScript.remaining_seconds(profile, now)
	var def := LabServiceScript.get_def(profile.active_research_id)
	var display_name := profile.active_research_id if def == null else def.name
	if remaining <= 0.0:
		label.text = "🧪 %s — готово!" % display_name
		skip_btn.disabled = false
		skip_btn.text = "✅ Завершить"
	else:
		label.text = "🧪 %s — %s" % [display_name, _fmt_duration(int(remaining))]
		var cost := LabServiceScript.skip_cost(profile, now)
		skip_btn.disabled = profile.crystals < cost
		skip_btn.text = "⏩ Ускорить за %d 💎" % cost


func _build_tech_tree(profile: PlayerProfile) -> void:
	var vbox: VBoxContainer = $MarginContainer/VBox/Tabs/NormalTab/TechVBox
	for child in vbox.get_children():
		vbox.remove_child(child)
		child.queue_free()

	var techs := LabServiceScript.get_tech_tree()
	for def in techs:
		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		panel.add_child(hbox)

		var info := Label.new()
		var state_text := _tech_state_text(profile, def)
		info.text = "%s\n%s\nСтоимость: %d💰  %d⚙️  |  %s" % [
			def.name, def.desc, def.cost_money, def.cost_tech, state_text
		]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var btn := Button.new()
		var available := LabServiceScript.is_available(profile, def.id)
		var not_started := profile.active_research_id.is_empty()
		btn.text = "🔬 Изучить"
		btn.disabled = not available or not not_started
		btn.pressed.connect(_on_start_research.bind(def.id))
		hbox.add_child(btn)

		vbox.add_child(panel)


func _build_endless(profile: PlayerProfile) -> void:
	var vbox: VBoxContainer = $MarginContainer/VBox/Tabs/EndlessTab/EndlessVBox
	for child in vbox.get_children():
		vbox.remove_child(child)
		child.queue_free()

	var endless := LabServiceScript.get_endless()
	for def in endless:
		var panel := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		panel.add_child(hbox)

		var lvl := LabServiceScript.level(profile, def.id)
		var cost_money := LabServiceScript.cost_money(profile, def.id)
		var cost_tech := LabServiceScript.cost_tech(profile, def.id)
		var duration := LabServiceScript.duration_seconds(profile, def.id)

		var info := Label.new()
		info.text = "%s (ур. %d)\n%s\nСтоимость: %d💰  %d⚙️  |  %s" % [
			def.name, lvl, def.desc, cost_money, cost_tech, _fmt_duration(int(duration))
		]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var btn := Button.new()
		var not_started := profile.active_research_id.is_empty()
		btn.text = "🔬 Изучить"
		btn.disabled = not not_started
		btn.pressed.connect(_on_start_research.bind(def.id))
		hbox.add_child(btn)

		vbox.add_child(panel)


func _tech_state_text(profile: PlayerProfile, def: ResearchDef) -> String:
	if LabServiceScript.is_researched(profile, def.id):
		return "✅ Изучено"
	if not LabServiceScript.is_available(profile, def.id):
		var missing := ""
		for req in def.requires:
			if not LabServiceScript.is_researched(profile, req):
				missing += (", " if not missing.is_empty() else "") + _req_name(req)
		return "🔒 Требуется: %s" % missing
	return "🔓 Доступно"


func _req_name(research_id: String) -> String:
	var def := LabServiceScript.get_def(research_id)
	return research_id if def == null else def.name


func _on_start_research(research_id: String) -> void:
	var res := Backend.start_research(research_id, Backend.new_request_id())
	if res.get("ok", false):
		_set_status("🔬 Исследование запущено")
	elif res.get("error", "") == "busy":
		_set_status("⏳ Уже идёт другое исследование")
	elif res.get("error", "") == "not_enough_money":
		_set_status("Недостаточно денег")
	elif res.get("error", "") == "not_enough_tech":
		_set_status("Недостаточно техноочков")
	elif res.get("error", "") == "unavailable":
		_set_status("Исследование недоступно")
	else:
		_set_status("Ошибка запуска")
	_refresh()


func _on_skip() -> void:
	var profile: PlayerProfile = GameState.profile
	if profile.active_research_id.is_empty():
		return
	var res := Backend.skip_research(Backend.new_request_id())
	if res.get("ok", false):
		_set_status("✅ Исследование завершено")
	elif res.get("error", "") == "not_enough_crystals":
		_set_status("Недостаточно кристаллов")
	else:
		_set_status("Нет активного исследования")
	_refresh()


func _fmt_duration(total_seconds: int) -> String:
	var total := maxi(0, total_seconds)
	var h := int(floor(float(total) / 3600.0))
	var m := int(floor(float(total % 3600) / 60.0))
	var s := total % 60
	if h > 0:
		return "%dч %02dм" % [h, m]
	if m > 0:
		return "%dм %02dс" % [m, s]
	return "%dс" % s


func _set_status(msg: String) -> void:
	$MarginContainer/VBox/StatusLabel.text = msg
