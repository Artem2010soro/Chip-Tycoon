class_name ClanNoClanView
extends VBoxContainer
## Интерфейс состояния «Без клана»: поиск и фильтрация по порогу входа, список рекомендованных кланов и создание клана.

signal join_requested(clan_id: String)
signal create_requested(clan_tag: String, clan_name: String)
signal claim_chest_requested()

var _kick_chest_btn: Button
var _search_edit: LineEdit
var _filter_btn: Button
var _list_vbox: VBoxContainer
var _tag_edit: LineEdit
var _name_edit: LineEdit
var _filter_affordable_only: bool = false
var _cached_recs: Array = []


func _init() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()


func _build_ui() -> void:
	_kick_chest_btn = Button.new()
	_kick_chest_btn.text = "🛡 АНТИ-АБЬЮЗ: ЗАБРАТЬ ЗАРАБОТАННЫЙ СУНДУК ТОП-3"
	_kick_chest_btn.custom_minimum_size = Vector2(0, 70)
	_kick_chest_btn.visible = false
	_kick_chest_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_kick_chest_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(_kick_chest_btn, UiPalette.ACCENT_AMBER, UiPalette.ACCENT_AMBER_CORE, UiPalette.TEXT_ON_EMERALD, 16, 2)
	_kick_chest_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		claim_chest_requested.emit()
	)
	add_child(_kick_chest_btn)

	var search_panel := TechPanel.new(TechPanel.Tier.CARD, "ПОИСК КОРПОРАЦИИ / КЛАНА", "ЛИМИТ 20 ИНЖЕНЕРОВ", UiPalette.ACCENT_PURPLE_LIGHT, 22, 18)
	add_child(search_panel)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	search_panel.body_vbox.add_child(bar)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "ПОИСК ПО ТЕГУ ИЛИ НАЗВАНИЮ..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.custom_minimum_size = Vector2(0, 64)
	_search_edit.add_theme_font_size_override("font_size", 20)
	ThemeApplier.style_line_edit(_search_edit)
	_search_edit.text_changed.connect(func(_t: String): _render_list())
	bar.add_child(_search_edit)

	_filter_btn = Button.new()
	_filter_btn.text = "ПОРОГ: ВСЕ"
	_filter_btn.custom_minimum_size = Vector2(230, 64)
	_filter_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_filter_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(_filter_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_PRIMARY, 14, 2)
	_filter_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		_filter_affordable_only = not _filter_affordable_only
		_filter_btn.text = "ПОРОГ: ДОСТУПНЫЕ" if _filter_affordable_only else "ПОРОГ: ВСЕ"
		_render_list()
	)
	bar.add_child(_filter_btn)

	_list_vbox = VBoxContainer.new()
	_list_vbox.add_theme_constant_override("separation", 12)
	add_child(_list_vbox)

	# Блок создания нового клана
	var create_panel := TechPanel.new(TechPanel.Tier.CARD_ALT, "СОЗДАТЬ НОВЫЙ КЛАН", "СТОИМОСТЬ: $500M", UiPalette.BORDER_EMERALD, 22, 18)
	add_child(create_panel)

	var form := HBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	create_panel.body_vbox.add_child(form)

	_tag_edit = LineEdit.new()
	_tag_edit.placeholder_text = "ТЕГ (2–5)"
	_tag_edit.max_length = 5
	_tag_edit.custom_minimum_size = Vector2(180, 64)
	_tag_edit.add_theme_font_override("font", FontRegistry.get_bold())
	_tag_edit.add_theme_font_size_override("font_size", 20)
	ThemeApplier.style_line_edit(_tag_edit)
	form.add_child(_tag_edit)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "НАЗВАНИЕ КЛАНА"
	_name_edit.max_length = 18
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size = Vector2(0, 64)
	_name_edit.add_theme_font_size_override("font_size", 20)
	ThemeApplier.style_line_edit(_name_edit)
	form.add_child(_name_edit)

	var create_btn := Button.new()
	create_btn.text = "ОСНОВАТЬ КЛАН ($500M)"
	create_btn.custom_minimum_size = Vector2(0, 68)
	create_btn.add_theme_font_override("font", FontRegistry.get_bold())
	create_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(create_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	create_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		create_requested.emit(_tag_edit.text, _name_edit.text)
	)
	create_panel.body_vbox.add_child(create_btn)


func set_recommendations(recs: Array, kick_chest_eligible: bool = false) -> void:
	_cached_recs = recs.duplicate(true)
	if _kick_chest_btn != null:
		_kick_chest_btn.visible = kick_chest_eligible
	_render_list()


func _render_list() -> void:
	for child in _list_vbox.get_children():
		child.queue_free()

	var q := _search_edit.text.strip_edges().to_lower()
	var my_best := float(GameState.profile.get("best_chip_score", 0.0))

	for rec in _cached_recs:
		var tag := str(rec.get("clan_tag", ""))
		var cname := str(rec.get("clan_name", ""))
		var min_sc := float(rec.get("min_chip_score", 0.0))
		if not q.is_empty() and tag.to_lower().find(q) < 0 and cname.to_lower().find(q) < 0:
			continue
		if _filter_affordable_only and my_best < min_sc:
			continue

		var cid := str(rec.get("clan_id", ""))
		var card := TechPanel.new(
			TechPanel.Tier.CARD,
			"[%s] %s" % [tag, cname],
			"УЧАСТНИКИ: %d / 20" % int(rec.get("members_count", 1)),
			UiPalette.BORDER_STANDARD,
			20,
			16
		)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.body_vbox.add_child(row)

		var info := Label.new()
		info.text = "МОЩЬ КЛАНА: %s  ·  ПОРОГ ЧИПА: %s" % [
			NumberFormatter.format_compact(float(rec.get("clan_dc_power", 0.0))),
			NumberFormatter.format_compact(min_sc),
		]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 19)
		info.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
		row.add_child(info)

		var j_btn := Button.new()
		var ok_score := my_best >= min_sc
		j_btn.text = "ВСТУПИТЬ" if ok_score else "НИЗКИЙ ЧИП"
		j_btn.disabled = not ok_score
		j_btn.custom_minimum_size = Vector2(200, 58)
		j_btn.add_theme_font_override("font", FontRegistry.get_bold())
		j_btn.add_theme_font_size_override("font_size", 19)
		ThemeApplier.apply_button_styles(j_btn, UiPalette.ACCENT_CYAN_PILL, UiPalette.ACCENT_CYAN, UiPalette.TEXT_ON_CYAN, 14, 2)
		j_btn.pressed.connect(func():
			AudioHaptics.tap_feedback()
			join_requested.emit(cid)
		)
		row.add_child(j_btn)
		_list_vbox.add_child(card)
