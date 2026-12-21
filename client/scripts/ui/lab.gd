extends Control
## Лаборатория (M5): исследования в виде крупных карточек с сеткой
## прогресса (схематичный вид «чипа/технологии»), стоимостью и кнопкой
## «Изучить». Внизу — общая нижняя навигация.
##
## Две вкладки: «Обычные улучшения» (конечные технологии) и
## «Бесконечные улучшения». Таймеры по UTC, старт тратит деньги и
## техноочки, ускорение — кристаллы.

const LabServiceScript = preload("res://scripts/services/lab_service.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")

var _active_label: Label
var _skip_btn: Button
var _tabs: TabContainer
var _tech_scroll: ScrollContainer
var _endless_scroll: ScrollContainer
var _status_label: Label

# Кэш заранее собранных VBox-контейнеров карточек (пересобираются при _refresh)
var _tech_vbox: VBoxContainer
var _endless_vbox: VBoxContainer


func _ready() -> void:
	LabServiceScript.load_config()
	add_child(HudScript.new())
	_build_layout()
	add_child(NavBarScript.new())

	var timer := Timer.new()
	timer.name = "RefreshTimer"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	add_child(timer)

	_refresh()


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.name = "MarginContainer"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 120)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 150)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Верхняя панель: назад + заголовок
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vbox.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "←  Назад"
	back_btn.pressed.connect(SceneManager.back)
	top.add_child(back_btn)

	var title := Label.new()
	title.text = "🔬  Лаборатория"
	title.add_theme_font_size_override("font_size", 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)

	# Активное исследование
	var active_panel := VBoxContainer.new()
	active_panel.add_theme_constant_override("separation", 6)
	vbox.add_child(active_panel)

	_active_label = Label.new()
	_active_label.text = "🧪 Нет активных исследований"
	active_panel.add_child(_active_label)

	_skip_btn = Button.new()
	_skip_btn.text = "⏩ Ускорить"
	_skip_btn.disabled = true
	_skip_btn.pressed.connect(_on_skip)
	active_panel.add_child(_skip_btn)

	# Вкладки
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_tabs)

	_tech_scroll = ScrollContainer.new()
	_tech_scroll.name = "NormalTab"
	_tech_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(_tech_scroll)
	_tech_vbox = VBoxContainer.new()
	_tech_vbox.name = "TechVBox"
	_tech_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_vbox.add_theme_constant_override("separation", 8)
	_tech_scroll.add_child(_tech_vbox)

	_endless_scroll = ScrollContainer.new()
	_endless_scroll.name = "EndlessTab"
	_endless_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_endless_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_child(_endless_scroll)
	_endless_vbox = VBoxContainer.new()
	_endless_vbox.name = "EndlessVBox"
	_endless_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_endless_vbox.add_theme_constant_override("separation", 8)
	_endless_scroll.add_child(_endless_vbox)

	_tabs.set_tab_title(0, "🧪  Обычные")
	_tabs.set_tab_title(1, "♾️  Бесконечные")

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)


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
	if profile.active_research_id.is_empty():
		_active_label.text = "🧪 Нет активных исследований"
		_skip_btn.disabled = true
		_skip_btn.text = "⏩ Ускорить"
		return

	var remaining := LabServiceScript.remaining_seconds(profile, now)
	var def := LabServiceScript.get_def(profile.active_research_id)
	var display_name := profile.active_research_id if def == null else def.name
	if remaining <= 0.0:
		_active_label.text = "🧪 %s — готово!" % display_name
		_skip_btn.disabled = false
		_skip_btn.text = "✅ Завершить"
	else:
		_active_label.text = "🧪 %s — %s" % [display_name, _fmt_duration(int(remaining))]
		var cost := LabServiceScript.skip_cost(profile, now)
		_skip_btn.disabled = profile.crystals < cost
		_skip_btn.text = "⏩ Ускорить за %d 💎" % cost


## Карточка исследования со схематичной мини-схемой 3×3 (как вид чипа).
func _make_research_card(def: ResearchDef, subtitle: String, state_text: String, available: bool, not_started: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	panel.add_child(hbox)

	# Схематичный рисунок технологии (сетка 3×3)
	var schematic := PanelContainer.new()
	schematic.custom_minimum_size = Vector2(120, 120)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	schematic.add_child(grid)
	for i in 9:
		var cell := Panel.new()
		cell.custom_minimum_size = Vector2(30, 30)
		grid.add_child(cell)
	hbox.add_child(schematic)

	# Текст и кнопка
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 4)
	hbox.add_child(middle)

	var name_lbl := Label.new()
	name_lbl.text = def.name
	name_lbl.add_theme_font_size_override("font_size", 28)
	middle.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = def.desc
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	middle.add_child(desc_lbl)

	var info_lbl := Label.new()
	info_lbl.text = "%s\n%s\n%s" % [subtitle, "Стоимость: %d💰  %d⚙️" % [def.cost_money, def.cost_tech], state_text]
	info_lbl.add_theme_color_override("font_color", Color("8890a0"))
	middle.add_child(info_lbl)

	var btn := Button.new()
	btn.text = "🔬 Изучить"
	btn.custom_minimum_size = Vector2(150, 0)
	btn.disabled = not available or not not_started
	btn.pressed.connect(_on_start_research.bind(def.id))
	hbox.add_child(btn)

	return panel


func _build_tech_tree(profile: PlayerProfile) -> void:
	for child in _tech_vbox.get_children():
		_tech_vbox.remove_child(child)
		child.queue_free()

	var techs := LabServiceScript.get_tech_tree()
	for def in techs:
		var available := LabServiceScript.is_available(profile, def.id)
		var not_started := profile.active_research_id.is_empty()
		var state_text := _tech_state_text(profile, def)
		_tech_vbox.add_child(_make_research_card(def, "", state_text, available, not_started))


func _build_endless(profile: PlayerProfile) -> void:
	for child in _endless_vbox.get_children():
		_endless_vbox.remove_child(child)
		child.queue_free()

	var endless := LabServiceScript.get_endless()
	for def in endless:
		var lvl := LabServiceScript.level(profile, def.id)
		var cost_money := LabServiceScript.cost_money(profile, def.id)
		var cost_tech := LabServiceScript.cost_tech(profile, def.id)
		var duration := LabServiceScript.duration_seconds(profile, def.id)
		var not_started := profile.active_research_id.is_empty()

		# Переопределяем стоимость с учётом уровня
		var def_copy := def
		def_copy.cost_money = cost_money
		def_copy.cost_tech = cost_tech

		_endless_vbox.add_child(_make_research_card(
			def_copy,
			"Уровень: %d\nДлительность: %s" % [lvl, _fmt_duration(int(duration))],
			"♾️ Бесконечное",
			true,
			not_started
		))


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
	_status_label.text = msg
