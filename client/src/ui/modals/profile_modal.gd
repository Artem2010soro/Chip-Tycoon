class_name ProfileModal
extends ModalFrame
## Модальное окно Профиля игрока (по референсу 3): аватар, смена имени, 8 карточек статов и позиция в мире.

var _nickname_label: Label
var _rename_btn: Button
var _rename_box: VBoxContainer
var _rename_input: LineEdit
var _rename_status: Label
var _country_btn: Button
var _clan_btn: Button
var _stat_cards: Array[StatMiniCard] = []
var _hack_rank_val: Label
var _hack_rank_sub: Label
var _chip_rank_val: Label
var _chip_rank_sub: Label


func _init() -> void:
	super._init("ПРОФИЛЬ", "7NM · ЧИП 3 ИЗ 4", false)
	enable_aux_button(VectorIcon.Kind.SETTINGS_GEAR, "Настройки")
	aux_action_requested.connect(func(): EventBus.modal_requested.emit("settings", {"return_to": "profile"}))
	_build_profile_content()


func _ready() -> void:
	EventBus.profile_updated.connect(func(_p: Dictionary): refresh_view())
	EventBus.currencies_updated.connect(func(_c: Dictionary): _refresh_rename_button())
	refresh_view()


func refresh_view() -> void:
	var p := GameState.profile
	if p.is_empty():
		return

	set_titles(
		"ПРОФИЛЬ",
		"%s  ·  %s" % [str(p.get("tech_node_label", "7NM")), str(p.get("chip_slot_summary", "ЧИП 3 ИЗ 4"))]
	)
	_nickname_label.text = str(p.get("nickname", "Asortini"))
	_country_btn.text = "%s · %s" % [str(p.get("country_code", "RU")), str(p.get("country_name", "РОССИЯ"))]
	_clan_btn.text = "🛡  %s [%s]   ›" % [str(p.get("clan_name", "RUSSIA")), str(p.get("clan_tag", "HESH"))]
	_refresh_rename_button()

	var s: Dictionary = p.get("stats", {})
	var stat_defs := [
		["МАКС. ЧИП", NumberFormatter.format_compact(float(s.get("best_chip_score", p.get("best_chip_score", 0.0)))), UiPalette.ACCENT_AMBER],
		["МОЩЬ ЦОД", NumberFormatter.format_compact(float(s.get("datacenter_power", p.get("datacenter_power", 0.0)))), UiPalette.ACCENT_AMBER],
		["ЗАРАБОТАНО", NumberFormatter.format_money(float(s.get("total_money_earned", 890000000.0))), UiPalette.ACCENT_EMERALD],
		["ВЫПУЩЕНО", NumberFormatter.format_grouped_int(int(s.get("chips_released", 64))), UiPalette.ACCENT_CYAN],
		["ТЕХПРОЦЕСС", str(s.get("max_tech_node", p.get("tech_node_label", "7NM"))), UiPalette.TEXT_PRIMARY],
		["ВРЕМЯ В ИГРЕ", NumberFormatter.format_duration(int(s.get("playtime_seconds", 19740))), UiPalette.TEXT_PRIMARY],
		["ИЗУЧЕНО", NumberFormatter.format_grouped_int(int(s.get("researches_completed", 111))), UiPalette.ACCENT_PURPLE_LIGHT],
		["ВСТУПИЛ", str(s.get("started_at_label", p.get("created_at_label", "дек. 2026"))), UiPalette.TEXT_PRIMARY],
	]
	for i in range(mini(_stat_cards.size(), stat_defs.size())):
		_stat_cards[i].set_stat(stat_defs[i][0], stat_defs[i][1], stat_defs[i][2])

	var ranks: Dictionary = p.get("world_ranks", {})
	_hack_rank_val.text = "#" + NumberFormatter.format_grouped_int(int(ranks.get("hack_rank", 1185)))
	_hack_rank_sub.text = "ТОП %d%%  ·  %s" % [
		int(ranks.get("hack_top_pct", 2)),
		NumberFormatter.format_grouped_int(int(p.get("hack_rating", 1484)))
	]
	_chip_rank_val.text = "#" + NumberFormatter.format_grouped_int(int(ranks.get("best_chip_rank", 15790)))
	_chip_rank_sub.text = "ТОП %d%%  ·  %s" % [
		int(ranks.get("best_chip_top_pct", 5)),
		NumberFormatter.format_compact(float(p.get("best_chip_score", 9580.0)))
	]


func _build_profile_content() -> void:
	# 1. Карточка идентификации игрока
	var id_panel := TechPanel.new(TechPanel.Tier.CARD)
	content_vbox.add_child(id_panel)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 24)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	id_panel.body_vbox.add_child(top_row)

	var avatar_box := PanelContainer.new()
	avatar_box.custom_minimum_size = Vector2(152, 152)
	avatar_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_box.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, 76, 4, 0, 0)
	)
	var av_icon := VectorIcon.new(VectorIcon.Kind.AVATAR, UiPalette.ACCENT_CYAN, 4.2)
	av_icon.custom_minimum_size = Vector2(144, 144)
	avatar_box.add_child(av_icon)
	top_row.add_child(avatar_box)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.add_theme_constant_override("separation", 14)
	top_row.add_child(info_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 14)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	info_col.add_child(name_row)

	_nickname_label = Label.new()
	_nickname_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nickname_label.clip_text = true
	_nickname_label.add_theme_font_override("font", FontRegistry.get_bold())
	_nickname_label.add_theme_font_size_override("font_size", 36)
	_nickname_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	name_row.add_child(_nickname_label)

	_rename_btn = Button.new()
	_rename_btn.custom_minimum_size = Vector2(210, 62)
	_rename_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(_rename_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_HOVER, UiPalette.TEXT_SECONDARY, 16, 2, 16, 10)
	_rename_btn.pressed.connect(_on_toggle_rename_box)
	name_row.add_child(_rename_btn)

	_country_btn = Button.new()
	_country_btn.custom_minimum_size = Vector2(240, 56)
	_country_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_country_btn.disabled = true
	ThemeApplier.apply_button_styles(_country_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 28, 2, 20, 8)
	_country_btn.add_theme_color_override("font_disabled_color", UiPalette.TEXT_SECONDARY)
	info_col.add_child(_country_btn)

	_clan_btn = Button.new()
	_clan_btn.custom_minimum_size = Vector2(340, 58)
	_clan_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ThemeApplier.apply_button_styles(_clan_btn, UiPalette.ACCENT_PURPLE_DIM, UiPalette.BORDER_PURPLE, UiPalette.ACCENT_PURPLE_LIGHT, 28, 2, 20, 8)
	_clan_btn.pressed.connect(_on_clan_badge_pressed)
	info_col.add_child(_clan_btn)

	# Блок смены никнейма (раскрывается по клику ИЗМЕНИТЬ)
	_rename_box = VBoxContainer.new()
	_rename_box.visible = false
	_rename_box.add_theme_constant_override("separation", 10)
	id_panel.body_vbox.add_child(_rename_box)

	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", 12)
	_rename_box.add_child(edit_row)

	_rename_input = LineEdit.new()
	_rename_input.placeholder_text = "Новый никнейм (3–16 символов)"
	_rename_input.max_length = 16
	_rename_input.custom_minimum_size = Vector2(0, 68)
	_rename_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeApplier.style_line_edit(_rename_input)
	edit_row.add_child(_rename_input)

	var save_name_btn := Button.new()
	save_name_btn.text = "ПРИМЕНИТЬ"
	save_name_btn.custom_minimum_size = Vector2(210, 68)
	ThemeApplier.apply_button_styles(save_name_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	save_name_btn.pressed.connect(_on_apply_rename_pressed)
	edit_row.add_child(save_name_btn)

	_rename_status = Label.new()
	_rename_status.visible = false
	_rename_status.add_theme_font_size_override("font_size", 20)
	_rename_box.add_child(_rename_status)

	# 2. Сетка из 8 карточек статистики (4x2)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	content_vbox.add_child(grid)

	for _i in range(8):
		var card := StatMiniCard.new("СТАТ", "0")
		grid.add_child(card)
		_stat_cards.append(card)

	# 3. Блок «Твоя позиция в мире» + переход в Таблицы лидеров
	var world_panel := TechPanel.new(TechPanel.Tier.CARD, "ТВОЯ ПОЗИЦИЯ", "МЕСТО В МИРЕ")
	content_vbox.add_child(world_panel)

	var ranks_row := HBoxContainer.new()
	ranks_row.add_theme_constant_override("separation", 16)
	world_panel.body_vbox.add_child(ranks_row)

	var hack_box := _make_rank_card("🏆  ВЗЛОМЫ ЦОД")
	_hack_rank_val = hack_box["value_label"]
	_hack_rank_sub = hack_box["sub_label"]
	ranks_row.add_child(hack_box["panel"])

	var chip_box := _make_rank_card("◔  ЛУЧШИЙ ЧИП")
	_chip_rank_val = chip_box["value_label"]
	_chip_rank_sub = chip_box["sub_label"]
	ranks_row.add_child(chip_box["panel"])

	var lb_btn := Button.new()
	lb_btn.text = "🌐   РЕЙТИНГИ   ›"
	lb_btn.custom_minimum_size = Vector2(0, 82)
	lb_btn.add_theme_font_size_override("font_size", 26)
	ThemeApplier.apply_button_styles(lb_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 18, 2)
	lb_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		EventBus.modal_requested.emit("leaderboards", {"return_to": "profile"})
	)
	world_panel.body_vbox.add_child(lb_btn)


func _make_rank_card(caption_text: String) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		ThemeApplier.make_panel(UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, 20, 2, 22, 20)
	)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)

	var cap := Label.new()
	cap.text = caption_text
	cap.add_theme_font_size_override("font_size", 19)
	cap.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	col.add_child(cap)

	var val := Label.new()
	val.add_theme_font_override("font", FontRegistry.get_bold())
	val.add_theme_font_size_override("font_size", 38)
	val.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	col.add_child(val)

	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER)
	col.add_child(sub)

	return {"panel": card, "value_label": val, "sub_label": sub}


func _refresh_rename_button() -> void:
	var is_free := bool(GameState.profile.get("free_rename_available", false))
	var cost := int(GameState.profile.get("rename_cost_crystals", 50))
	_rename_btn.text = "✎ ИЗМЕНИТЬ (0 💎)" if is_free else "✎ ИЗМЕНИТЬ (💎 %d)" % cost


func _on_toggle_rename_box() -> void:
	AudioHaptics.tap_feedback()
	_rename_box.visible = not _rename_box.visible
	_rename_status.visible = false
	if _rename_box.visible:
		_rename_input.text = str(GameState.profile.get("nickname", ""))
		_rename_input.grab_focus()


func _on_apply_rename_pressed() -> void:
	AudioHaptics.tap_feedback()
	var resp := GameState.rename_player(_rename_input.text)
	_rename_status.visible = true
	if resp.get("ok", false):
		_rename_status.text = "✓ Никнейм обновлён"
		_rename_status.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
		_rename_box.visible = false
		refresh_view()
	else:
		var err: Dictionary = resp.get("error", {})
		_rename_status.text = "✕ " + str(err.get("message", "Ошибка смены имени"))
		_rename_status.add_theme_color_override("font_color", UiPalette.ACCENT_RED)


func _on_clan_badge_pressed() -> void:
	AudioHaptics.tap_feedback()
	close_requested.emit()
	EventBus.tab_requested.emit(EventBus.TabId.CLANS)
