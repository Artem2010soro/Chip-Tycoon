extends MarginContainer
## Экран Вкладки 4 — Лаборатория (US-203, в стиле скриншота 2): 4 категории, слоты исследований с UTC-таймерами и сетка карточек.

const CATEGORY_TITLES := {
	"chips_modules": "ЧИПЫ И МОДУЛИ",
	"grid_slots": "СЕТКА И СЛОТЫ",
	"dc_infra": "ИНФРАСТРУКТУРА ЦОД",
	"infinite": "БЕСКОНЕЧНЫЕ (%)",
}

var _tabs: SegmentedTabs
var _slots_counter_lbl: Label
var _slots_vbox: VBoxContainer
var _section_lbl: Label
var _tech_grid: GridContainer
var _slot_cards: Array[LabSlotCard] = []
var _active_category: String = "chips_modules"
var _tick_accum: float = 0.0


func _ready() -> void:
	add_theme_constant_override("margin_left", 24)
	add_theme_constant_override("margin_right", 24)
	add_theme_constant_override("margin_top", 18)
	add_theme_constant_override("margin_bottom", 18)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _rebuild_all())
	EventBus.laboratory_updated.connect(func(_l: Dictionary): _rebuild_all())
	EventBus.currencies_updated.connect(func(_c: Dictionary): _rebuild_tech_cards())
	_rebuild_all()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_tick_accum += delta
	if _tick_accum >= 1.0:
		_tick_accum = 0.0
		var now_utc := TimeService.now_utc()
		for card in _slot_cards:
			card.refresh_timer(now_utc)


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	# 1. Заголовок раздела (как на Screenshot 2)
	var header_col := VBoxContainer.new()
	header_col.add_theme_constant_override("separation", 4)
	root.add_child(header_col)

	var title := Label.new()
	title.text = "ИССЛЕДОВАНИЯ"
	title.add_theme_font_override("font", FontRegistry.get_bold())
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	header_col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ТРЕБУЕТ ВРЕМЕНИ  ·  СИНХРОНИЗАЦИЯ ПО UTC  ·  НЕ СБРАСЫВАЕТСЯ"
	subtitle.add_theme_font_size_override("font_size", 19)
	subtitle.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	header_col.add_child(subtitle)

	# 2. Вкладки категорий Лаборатории
	_tabs = SegmentedTabs.new([
		{"id": "chips_modules", "label": "ЧИПЫ", "dot": "cyan"},
		{"id": "grid_slots", "label": "СЕТКА/СЛОТЫ", "dot": "emerald"},
		{"id": "dc_infra", "label": "ЦОД", "dot": "emerald"},
		{"id": "infinite", "label": "БЕСКОНЕЧН.", "dot": "purple"},
	], 0)
	_tabs.tab_selected.connect(func(cat_id: String, _idx: int):
		_active_category = cat_id
		_rebuild_tech_cards()
	)
	root.add_child(_tabs)

	# 3. Шапка и список слотов исследований
	var slots_hdr := HBoxContainer.new()
	root.add_child(slots_hdr)

	var s_title := Label.new()
	s_title.text = "СЛОТЫ ИССЛЕДОВАНИЙ"
	s_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_title.add_theme_font_override("font", FontRegistry.get_bold())
	s_title.add_theme_font_size_override("font_size", 21)
	s_title.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	slots_hdr.add_child(s_title)

	_slots_counter_lbl = Label.new()
	_slots_counter_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_slots_counter_lbl.add_theme_font_size_override("font_size", 21)
	_slots_counter_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	slots_hdr.add_child(_slots_counter_lbl)

	_slots_vbox = VBoxContainer.new()
	_slots_vbox.add_theme_constant_override("separation", 12)
	root.add_child(_slots_vbox)

	# 4. Секция карточек доступных исследований выбранной категории
	var tech_hdr := HBoxContainer.new()
	root.add_child(tech_hdr)

	_section_lbl = Label.new()
	_section_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_section_lbl.add_theme_font_size_override("font_size", 21)
	_section_lbl.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	tech_hdr.add_child(_section_lbl)

	var eff_hint := Label.new()
	eff_hint.text = "ЭФФЕКТ — ПОСЛЕ ЗАВЕРШЕНИЯ"
	eff_hint.add_theme_font_size_override("font_size", 19)
	eff_hint.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	tech_hdr.add_child(eff_hint)

	_tech_grid = GridContainer.new()
	_tech_grid.columns = 2
	_tech_grid.add_theme_constant_override("h_separation", 14)
	_tech_grid.add_theme_constant_override("v_separation", 14)
	_tech_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(_tech_grid)

	var foot := Label.new()
	foot.text = "Таймеры идут по серверному времени UTC, даже когда игра закрыта."
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 19)
	foot.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	root.add_child(foot)


func _rebuild_all() -> void:
	_rebuild_slots()
	_rebuild_tech_cards()


func _rebuild_slots() -> void:
	for child in _slots_vbox.get_children():
		child.queue_free()
	_slot_cards.clear()

	var slots: Array = GameState.laboratory.get("slots", [])
	var busy_count := 0
	var open_count := 0
	for s in slots:
		if bool(s.get("unlocked", false)):
			open_count += 1
			if not str(s.get("active_tech_id", "")).is_empty():
				busy_count += 1
		var card := LabSlotCard.new()
		card.configure(s)
		card.speedup_requested.connect(func(idx: int, mode: String):
			if mode == "rewarded_ad":
				RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.LAB_SKIP_15M, {"slot_index": idx})
			else:
				GameState.speedup_lab_research(idx, mode)
		)
		card.unlock_requested.connect(func(idx: int): GameState.unlock_lab_slot(idx))
		_slots_vbox.add_child(card)
		_slot_cards.append(card)

	_slots_counter_lbl.text = "В РАБОТЕ  %d  /  %d" % [busy_count, open_count]


func _rebuild_tech_cards() -> void:
	if _tech_grid == null:
		return
	for child in _tech_grid.get_children():
		child.queue_free()

	_section_lbl.text = "ИССЛЕДОВАНИЯ: %s" % str(CATEGORY_TITLES.get(_active_category, ""))
	var money := float(GameState.currencies.get("money", 0.0))
	var tp := int(GameState.currencies.get("tech_points", 0))
	var has_free_slot := _has_free_lab_slot()

	for tech in GameState.laboratory.get("technologies", []):
		if str(tech.get("category", "")) != _active_category:
			continue
		var tid := str(tech.get("tech_id", ""))
		var lvl := int(tech.get("level", 0))
		var max_l := int(tech.get("max_level", 0))
		var running := bool(tech.get("in_progress", false))
		var c_money := float(tech.get("cost_money", 0.0))
		var c_tp := int(tech.get("cost_tech_points", 0))
		var dur := int(tech.get("duration_sec", 600))

		var lvl_str := ("УР. %d · ∞" % lvl) if max_l == 0 else ("УР. %d / %d" % [lvl, max_l])
		var price_str := NumberFormatter.format_money(c_money)
		if c_tp > 0:
			price_str += " + %d Ⓟ" % c_tp

		var st := UpgradeCard.ActionState.AVAILABLE
		var btn_txt := price_str
		if running:
			st = UpgradeCard.ActionState.MAXED
			btn_txt = "ИЗУЧАЕТСЯ..."
		elif max_l > 0 and lvl >= max_l:
			st = UpgradeCard.ActionState.MAXED
			btn_txt = "ИЗУЧЕНО"
		elif not has_free_slot or money < c_money or tp < c_tp:
			st = UpgradeCard.ActionState.UNAFFORDABLE

		var card := UpgradeCard.new(tid)
		card.configure({
			"id": tid,
			"title": str(tech.get("title", "")),
			"level_text": lvl_str,
			"meta_text": "⏱ %s" % NumberFormatter.format_duration(dur),
			"current_value": str(tech.get("current_effect", "")),
			"next_value": str(tech.get("next_effect", "")),
			"description": str(tech.get("description", "")),
			"button_text": btn_txt,
			"state": st,
		})
		card.action_pressed.connect(func(id: String): GameState.start_lab_research(id))
		_tech_grid.add_child(card)


func _has_free_lab_slot() -> bool:
	for s in GameState.laboratory.get("slots", []):
		if bool(s.get("unlocked", false)) and str(s.get("active_tech_id", "")).is_empty():
			return true
	return false
