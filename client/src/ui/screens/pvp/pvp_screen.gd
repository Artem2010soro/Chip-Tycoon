extends MarginContainer
## Экран Вкладки 5 — Асинхронный PvP / Взломы ЦОД (US-204): 3 боевых вектора, эксплойты, пул целей с рероллом и журнал защит.

var _elo_card: StatMiniCard
var _pwr_card: StatMiniCard
var _vec_comp_card: StatMiniCard
var _vec_net_card: StatMiniCard
var _vec_def_card: StatMiniCard
var _mode_tabs: SegmentedTabs
var _attack_box: VBoxContainer
var _exploit_row: GridContainer
var _battle_banner: PvpBattleBanner
var _targets_vbox: VBoxContainer
var _reroll_money_btn: Button
var _defense_vbox: VBoxContainer

var _selected_exploit_id: String = "exp_packet_flood"
var _active_mode: String = "targets"
var _last_battle_id: String = ""


func _ready() -> void:
	add_theme_constant_override("margin_left", 24)
	add_theme_constant_override("margin_right", 24)
	add_theme_constant_override("margin_top", 18)
	add_theme_constant_override("margin_bottom", 18)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _refresh_all(false))
	EventBus.pvp_updated.connect(func(_p: Dictionary): _refresh_all(true))
	_refresh_all(false)


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	# 1. Сводка атакующего: ELO, мощь атаки и 3 боевых параметра
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	root.add_child(top_row)
	_elo_card = StatMiniCard.new("РЕЙТИНГ ВЗЛОМА", "1484 ELO", UiPalette.ACCENT_RED)
	_pwr_card = StatMiniCard.new("АТАКУЮЩАЯ МОЩЬ", "14.2K", UiPalette.ACCENT_AMBER)
	top_row.add_child(_elo_card)
	top_row.add_child(_pwr_card)

	var vec_row := HBoxContainer.new()
	vec_row.add_theme_constant_override("separation", 10)
	root.add_child(vec_row)
	_vec_comp_card = StatMiniCard.new("⚔ ВЫЧИСЛЕНИЯ", "0", UiPalette.ACCENT_EMERALD)
	_vec_net_card = StatMiniCard.new("🌐 СЕТЬ", "0", UiPalette.ACCENT_CYAN)
	_vec_def_card = StatMiniCard.new("🛡 ЗАЩИТА/ОХЛ.", "0", UiPalette.ACCENT_PURPLE_LIGHT)
	vec_row.add_child(_vec_comp_card)
	vec_row.add_child(_vec_net_card)
	vec_row.add_child(_vec_def_card)

	# 2. Переключение Цели взлома <-> Журнал защит ЦОД
	_mode_tabs = SegmentedTabs.new([
		{"id": "targets", "label": "ЦЕЛИ ВЗЛОМА", "dot": "red"},
		{"id": "defense_log", "label": "ЖУРНАЛ ЗАЩИТ ЦОД"},
	], 0)
	_mode_tabs.tab_selected.connect(_on_mode_selected)
	root.add_child(_mode_tabs)

	_attack_box = VBoxContainer.new()
	_attack_box.add_theme_constant_override("separation", 14)
	root.add_child(_attack_box)

	# 3. Выбор расходника-эксплойта
	var exp_panel := TechPanel.new(TechPanel.Tier.CARD, "СКРИПТ-ЭКСПЛОЙТ (РАСХОДНИК ПЕРЕД АТАКОЙ)", "УСИЛЕНИЕ ВЕКТОРА", UiPalette.BORDER_PURPLE, 20, 16)
	_attack_box.add_child(exp_panel)

	_exploit_row = GridContainer.new()
	_exploit_row.columns = 2
	_exploit_row.add_theme_constant_override("h_separation", 10)
	_exploit_row.add_theme_constant_override("v_separation", 10)
	exp_panel.body_vbox.add_child(_exploit_row)

	# 4. Виджет результата пробоя Firewall
	_battle_banner = PvpBattleBanner.new()
	_attack_box.add_child(_battle_banner)

	# 5. Список подобранных целей + кнопки обновления целей
	_targets_vbox = VBoxContainer.new()
	_targets_vbox.add_theme_constant_override("separation", 12)
	_attack_box.add_child(_targets_vbox)

	var reroll_row := HBoxContainer.new()
	reroll_row.add_theme_constant_override("separation", 12)
	_attack_box.add_child(reroll_row)

	_reroll_money_btn = Button.new()
	_reroll_money_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reroll_money_btn.custom_minimum_size = Vector2(0, 70)
	_reroll_money_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_reroll_money_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(_reroll_money_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_HOVER, UiPalette.TEXT_PRIMARY, 16, 2)
	_reroll_money_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		GameState.reroll_pvp_targets("money")
	)
	reroll_row.add_child(_reroll_money_btn)

	var reroll_ad_btn := Button.new()
	reroll_ad_btn.text = "▶ РЕРОЛЛ ЦЕЛЕЙ (РЕКЛАМА)"
	reroll_ad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reroll_ad_btn.custom_minimum_size = Vector2(0, 70)
	reroll_ad_btn.add_theme_font_override("font", FontRegistry.get_bold())
	reroll_ad_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(reroll_ad_btn, UiPalette.ACCENT_EMERALD_DIM, UiPalette.ACCENT_EMERALD, UiPalette.ACCENT_EMERALD, 16, 2)
	reroll_ad_btn.pressed.connect(func():
		RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.PVP_FREE_REROLL)
	)
	reroll_row.add_child(reroll_ad_btn)

	var buy_exp_btn := Button.new()
	buy_exp_btn.text = "+2 ЭКСПЛОЙТА ($120M)"
	buy_exp_btn.custom_minimum_size = Vector2(250, 70)
	buy_exp_btn.add_theme_font_override("font", FontRegistry.get_bold())
	buy_exp_btn.add_theme_font_size_override("font_size", 19)
	ThemeApplier.apply_button_styles(buy_exp_btn, UiPalette.ACCENT_PURPLE_DIM, UiPalette.ACCENT_PURPLE_LIGHT, UiPalette.ACCENT_PURPLE_LIGHT, 16, 2)
	buy_exp_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		var target_exp := _selected_exploit_id if _selected_exploit_id != "none" else "exp_packet_flood"
		GameState.buy_pvp_exploit(target_exp)
	)
	reroll_row.add_child(buy_exp_btn)

	# 6. Вкладка журнала защит своего дата-центра
	_defense_vbox = VBoxContainer.new()
	_defense_vbox.add_theme_constant_override("separation", 12)
	_defense_vbox.visible = false
	root.add_child(_defense_vbox)


func _on_mode_selected(mode_id: String, _idx: int) -> void:
	_active_mode = mode_id
	_attack_box.visible = (_active_mode == "targets")
	_defense_vbox.visible = (_active_mode == "defense_log")


func _refresh_all(from_mutation: bool) -> void:
	var p := GameState.pvp
	if p.is_empty():
		return
	_selected_exploit_id = str(p.get("selected_exploit_id", _selected_exploit_id))
	_elo_card.set_stat("РЕЙТИНГ ВЗЛОМА", "%d ELO" % int(p.get("hack_rating", 1484)), UiPalette.ACCENT_RED)
	_pwr_card.set_stat("АТАКУЮЩАЯ МОЩЬ", NumberFormatter.format_compact(float(p.get("attack_power", 14200.0))), UiPalette.ACCENT_AMBER)

	var base_av: Dictionary = p.get("attacker_vectors", {})
	var av := PvpCalculator.apply_exploit(base_av, _selected_exploit_id)
	_vec_comp_card.set_stat("⚔ ВЫЧИСЛЕНИЯ", NumberFormatter.format_compact(float(av.get("compute", 0.0))), UiPalette.ACCENT_EMERALD)
	_vec_net_card.set_stat("🌐 СЕТЬ", NumberFormatter.format_compact(float(av.get("network", 0.0))), UiPalette.ACCENT_CYAN)
	_vec_def_card.set_stat("🛡 ЗАЩИТА/ОХЛ.", NumberFormatter.format_compact(float(av.get("defense", 0.0))), UiPalette.ACCENT_PURPLE_LIGHT)

	_reroll_money_btn.text = "↻ ОБНОВИТЬ ЦЕЛИ (%s)" % NumberFormatter.format_money(float(p.get("reroll_cost_money", 50000000.0)))

	var last_b: Dictionary = p.get("last_battle", {})
	var new_bid := str(last_b.get("battle_id", ""))
	_battle_banner.show_report(last_b, from_mutation and new_bid != _last_battle_id)
	_last_battle_id = new_bid

	_rebuild_exploits(p.get("exploits", []))
	_rebuild_targets(p.get("targets", []))
	_rebuild_defense_log(p.get("defense_log", []))


func _refresh_exploit_preview(exploits: Array) -> void:
	var av := PvpCalculator.apply_exploit(GameState.pvp.get("attacker_vectors", {}), _selected_exploit_id)
	_vec_comp_card.set_stat("⚔ ВЫЧИСЛЕНИЯ", NumberFormatter.format_compact(float(av.get("compute", 0.0))), UiPalette.ACCENT_EMERALD)
	_vec_net_card.set_stat("🌐 СЕТЬ", NumberFormatter.format_compact(float(av.get("network", 0.0))), UiPalette.ACCENT_CYAN)
	_vec_def_card.set_stat("🛡 ЗАЩИТА/ОХЛ.", NumberFormatter.format_compact(float(av.get("defense", 0.0))), UiPalette.ACCENT_PURPLE_LIGHT)
	_rebuild_exploits(exploits)


func _rebuild_exploits(exploits: Array) -> void:
	for child in _exploit_row.get_children():
		child.queue_free()
	for ex in exploits:
		var eid := str(ex.get("exploit_id", "none"))
		var stock := int(ex.get("stock", 0))
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 74)
		btn.add_theme_font_override("font", FontRegistry.get_bold())
		btn.add_theme_font_size_override("font_size", 17)
		var stock_str := "" if eid == "none" else (" [%d шт.]" % stock)
		btn.text = "%s%s\n%s · %s" % [str(ex.get("title", "")), stock_str, str(ex.get("boost_label", "")), str(ex.get("penalty_label", ""))]
		btn.disabled = (eid != "none" and stock <= 0)
		if eid == _selected_exploit_id:
			ThemeApplier.apply_button_styles(btn, UiPalette.ACCENT_PURPLE_DIM, UiPalette.ACCENT_PURPLE_LIGHT, UiPalette.TEXT_PRIMARY, 14, 2, 12, 8)
		else:
			ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 14, 2, 12, 8)
		btn.pressed.connect(func():
			AudioHaptics.tap_feedback()
			_selected_exploit_id = eid
			_refresh_exploit_preview(exploits)
		)
		_exploit_row.add_child(btn)


func _rebuild_targets(targets: Array) -> void:
	for child in _targets_vbox.get_children():
		child.queue_free()
	for tgt in targets:
		var tid := str(tgt.get("target_id", ""))
		var panel := TechPanel.new(
			TechPanel.Tier.CARD,
			"%s [%s]  ·  %d ELO" % [str(tgt.get("nickname", "")), str(tgt.get("clan_tag", "")), int(tgt.get("hack_rating", 1400))],
			"МОЩЬ ЦОД: %s" % NumberFormatter.format_compact(float(tgt.get("estimated_dc_power", 0.0))),
			UiPalette.BORDER_STANDARD,
			22,
			16
		)
		var tv: Dictionary = tgt.get("vectors", {})
		var vec_txt := Label.new()
		vec_txt.text = "Оценка узлов цели:  ⚔ Вычисл. %s   ·   🌐 Сеть %s   ·   🛡 Защита %s" % [
			NumberFormatter.format_compact(float(tv.get("compute", 0.0))),
			NumberFormatter.format_compact(float(tv.get("network", 0.0))),
			NumberFormatter.format_compact(float(tv.get("defense", 0.0))),
		]
		vec_txt.add_theme_font_size_override("font_size", 19)
		vec_txt.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
		panel.body_vbox.add_child(vec_txt)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		panel.body_vbox.add_child(row)

		var rew := Label.new()
		rew.text = "НАГРАДА: +%s  ·  +%d Ⓟ  ·  +%d ELO" % [
			NumberFormatter.format_money(float(tgt.get("reward_money", 0.0))),
			int(tgt.get("reward_tech_points", 0)),
			int(tgt.get("reward_elo", 15)),
		]
		rew.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rew.add_theme_font_override("font", FontRegistry.get_bold())
		rew.add_theme_font_size_override("font_size", 20)
		rew.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
		row.add_child(rew)

		var atk_btn := Button.new()
		atk_btn.text = "⚡ ВЗЛОМАТЬ ЦОД"
		atk_btn.custom_minimum_size = Vector2(250, 62)
		atk_btn.add_theme_font_override("font", FontRegistry.get_bold())
		atk_btn.add_theme_font_size_override("font_size", 20)
		ThemeApplier.apply_button_styles(atk_btn, UiPalette.ACCENT_RED, UiPalette.ACCENT_RED_CORE, UiPalette.TEXT_PRIMARY, 14, 2)
		atk_btn.pressed.connect(func():
			var r := GameState.execute_pvp_hack(tid, _selected_exploit_id)
			var won := bool(r.get("data", {}).get("pvp", {}).get("last_battle", {}).get("victory", false))
			AudioHaptics.play_sfx("victory" if (r.get("ok", false) and won) else "alert", 22)
		)
		row.add_child(atk_btn)
		_targets_vbox.add_child(panel)


func _rebuild_defense_log(entries: Array) -> void:
	for child in _defense_vbox.get_children():
		child.queue_free()
	var rule_note := TechPanel.new(TechPanel.Tier.CARD, "ПРАВИЛО ЗАЩИТЫ FIREWALL", "АНТИ-ГРИФИНГ", UiPalette.ACCENT_CYAN, 20, 16)
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = "При пробое вашей защиты противником вы теряете только очки рейтинга ELO — накопленные Деньги ($) и Очки технологий (Ⓟ) никогда не списываются."
	lbl.add_theme_font_size_override("font_size", 19)
	lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	rule_note.body_vbox.add_child(lbl)
	_defense_vbox.add_child(rule_note)

	var max_visible := mini(12, entries.size())
	for idx in range(max_visible):
		var b := PvpBattleBanner.new()
		b.set_header("ЖУРНАЛ ОБОРОНЫ ЗАЛА", "ОТЧЁТ FIREWALL")
		b.show_report(entries[idx], false)
		_defense_vbox.add_child(b)
