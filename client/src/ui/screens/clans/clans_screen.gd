extends MarginContainer
## Экран Вкладки 6 — Кланы и Клановые войны (US-204): состояния «Без клана» и «В клане» (Клановый ЦОД, Состав до 20 чел. и доли %, Клановая война и сундуки Топ-3).

const ROLE_LABELS := {
	"leader": "ГЛАВА",
	"coleader": "ЗАМЕСТИТЕЛЬ",
	"member": "УЧАСТНИК",
}

var _no_clan_view: ClanNoClanView
var _in_clan_box: VBoxContainer
var _header_panel: TechPanel
var _clan_title_lbl: Label
var _contrib_bar: ProgressBar
var _contrib_lbl: Label
var _power_card: StatMiniCard
var _income_card: StatMiniCard
var _rank_card: StatMiniCard
var _sub_tabs: SegmentedTabs
var _content_vbox: VBoxContainer
var _active_subtab: String = "clan_dc"


func _ready() -> void:
	add_theme_constant_override("margin_left", 24)
	add_theme_constant_override("margin_right", 24)
	add_theme_constant_override("margin_top", 18)
	add_theme_constant_override("margin_bottom", 18)
	_build_ui()

	EventBus.state_bootstrapped.connect(func(_s: Dictionary): _refresh_all())
	EventBus.clan_updated.connect(func(_c: Dictionary): _refresh_all())
	_refresh_all()


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)

	_no_clan_view = ClanNoClanView.new()
	_no_clan_view.join_requested.connect(func(cid: String): GameState.mutate_clan("join", {"clan_id": cid}))
	_no_clan_view.create_requested.connect(func(tag: String, cname: String): GameState.mutate_clan("create", {"clan_tag": tag, "clan_name": cname}))
	_no_clan_view.claim_chest_requested.connect(func(): GameState.mutate_clan("claim_chest"))
	root.add_child(_no_clan_view)

	_in_clan_box = VBoxContainer.new()
	_in_clan_box.add_theme_constant_override("separation", 14)
	root.add_child(_in_clan_box)

	# 1. Шапка клана + индикатор анти-абьюз защиты недельного вклада
	_header_panel = TechPanel.new(TechPanel.Tier.CARD_ALT, "КЛАНОВЫЙ ШТАБ", "ДО СУНДУКОВ ТОП-3: --", UiPalette.ACCENT_PURPLE_LIGHT, 22, 18)
	_in_clan_box.add_child(_header_panel)

	var hdr_top := HBoxContainer.new()
	hdr_top.add_theme_constant_override("separation", 12)
	_header_panel.body_vbox.add_child(hdr_top)

	_clan_title_lbl = Label.new()
	_clan_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clan_title_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_clan_title_lbl.add_theme_font_size_override("font_size", 28)
	_clan_title_lbl.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	hdr_top.add_child(_clan_title_lbl)

	var leave_btn := Button.new()
	leave_btn.text = "ПОКИНУТЬ"
	leave_btn.custom_minimum_size = Vector2(170, 54)
	leave_btn.add_theme_font_size_override("font_size", 18)
	ThemeApplier.apply_button_styles(leave_btn, UiPalette.ACCENT_RED_DIM, UiPalette.ACCENT_RED, UiPalette.ACCENT_RED, 14, 2)
	leave_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		GameState.mutate_clan("leave")
	)
	hdr_top.add_child(leave_btn)

	_contrib_bar = ProgressBar.new()
	_contrib_bar.min_value = 0.0
	_contrib_bar.max_value = 100.0
	_contrib_bar.show_percentage = false
	_contrib_bar.custom_minimum_size = Vector2(0, 18)
	_contrib_bar.add_theme_stylebox_override("background", ThemeApplier.make_panel(UiPalette.SURFACE_SLOT, UiPalette.BORDER_STANDARD, 9, 1, 0, 0))
	_contrib_bar.add_theme_stylebox_override("fill", ThemeApplier.make_panel(UiPalette.ACCENT_EMERALD, UiPalette.ACCENT_EMERALD, 9, 0, 0, 0))
	_header_panel.body_vbox.add_child(_contrib_bar)

	_contrib_lbl = Label.new()
	_contrib_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contrib_lbl.add_theme_font_size_override("font_size", 18)
	_contrib_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	_header_panel.body_vbox.add_child(_contrib_lbl)

	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 10)
	_in_clan_box.add_child(metrics)
	_power_card = StatMiniCard.new("МОЩЬ КЛАН-ЦОД", "0", UiPalette.ACCENT_PURPLE_LIGHT)
	_income_card = StatMiniCard.new("ДОХОД КЛАНА", "$0/м", UiPalette.ACCENT_EMERALD)
	_rank_card = StatMiniCard.new("МЕСТО В ВОЙНЕ", "#3", UiPalette.ACCENT_AMBER)
	metrics.add_child(_power_card)
	metrics.add_child(_income_card)
	metrics.add_child(_rank_card)

	# 2. Внутренние подвкладки клана
	_sub_tabs = SegmentedTabs.new([
		{"id": "clan_dc", "label": "КЛАНОВЫЙ ЦОД", "dot": "emerald"},
		{"id": "roster", "label": "СОСТАВ И ДОЛИ %"},
		{"id": "war", "label": "ВОЙНА · ТОП-3", "dot": "amber"},
	], 0)
	_sub_tabs.tab_selected.connect(func(tid: String, _i: int):
		_active_subtab = tid
		_rebuild_subtab()
	)
	_in_clan_box.add_child(_sub_tabs)

	_content_vbox = VBoxContainer.new()
	_content_vbox.add_theme_constant_override("separation", 12)
	_in_clan_box.add_child(_content_vbox)


func _refresh_all() -> void:
	var c := GameState.clan
	if c.is_empty():
		return
	var in_clan := bool(c.get("in_clan", true))
	var chest_eval := ClanCalculator.evaluate_weekly_chest_claim(c)
	_no_clan_view.visible = not in_clan
	_in_clan_box.visible = in_clan
	_no_clan_view.set_recommendations(c.get("recommended", []), bool(chest_eval.get("ok", false)))
	if not in_clan:
		return

	var rem := TimeService.remaining_seconds(int(c.get("war_ends_at_utc", 0)))
	_header_panel.set_header("КЛАН · РОЛЬ: %s" % str(ROLE_LABELS.get(str(c.get("player_role", "member")), "УЧАСТНИК")), "НАГРАДЫ ТОП-3 ЧЕРЕЗ %s" % NumberFormatter.format_duration(rem))
	_clan_title_lbl.text = "[%s] %s" % [str(c.get("clan_tag", "")), str(c.get("clan_name", ""))]

	var pts := int(c.get("personal_weekly_pts", 0))
	var min_pts := maxi(1, int(c.get("min_weekly_pts_for_chest", 1000)))
	_contrib_bar.value = clampf(float(pts) * 100.0 / float(min_pts), 0.0, 100.0)
	var protected := pts >= min_pts
	_contrib_lbl.text = (
		"🛡 АНТИ-АБЬЮЗ ЗАЩИТА АКТИВНА (%d / %d): сундук Топ-3 гарантирован даже при кике (лимит 1 сундук/нед.)"
		if protected
		else "Личный вклад недели: %d / %d до гарантии кланового сундука Топ-3"
	) % [pts, min_pts]

	_power_card.set_stat("МОЩЬ КЛАН-ЦОД", NumberFormatter.format_compact(float(c.get("clan_dc_power", 0.0))), UiPalette.ACCENT_PURPLE_LIGHT)
	_income_card.set_stat("ДОХОД КЛАНА", "+%s/м" % NumberFormatter.format_money(float(c.get("clan_income_per_min", 0.0))), UiPalette.ACCENT_EMERALD)
	_rank_card.set_stat("МЕСТО В ВОЙНЕ", "#%d (ТОП-3)" % int(c.get("war_rank", 3)), UiPalette.ACCENT_AMBER)

	_rebuild_subtab()


func _rebuild_subtab() -> void:
	for child in _content_vbox.get_children():
		child.queue_free()
	var c := GameState.clan
	if _active_subtab == "clan_dc":
		_build_clan_dc_tab(c)
	elif _active_subtab == "roster":
		_build_roster_tab(c)
	else:
		_build_war_tab(c)


func _build_clan_dc_tab(c: Dictionary) -> void:
	var sync_btn := Button.new()
	sync_btn.text = "⚡ ОБНОВИТЬ КОПИЮ МОЕГО ЛУЧШЕГО ЧИПА В ПУЛЕ КЛАНА"
	sync_btn.custom_minimum_size = Vector2(0, 68)
	sync_btn.add_theme_font_override("font", FontRegistry.get_bold())
	sync_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(sync_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	sync_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		GameState.mutate_clan("sync_pool")
	)
	_content_vbox.add_child(sync_btn)

	var can_manage := ClanCalculator.can_manage_clan(str(c.get("player_role", "member")))
	for chip in c.get("pool_chips", []):
		var owner := str(chip.get("owner_nickname", ""))
		var mounted := bool(chip.get("mounted_in_clan_dc", true))
		var p := TechPanel.new(
			TechPanel.Tier.CARD,
			"[%s] %s  ·  ИНЖЕНЕР: %s" % [str(chip.get("chip_class", "CPU")), str(chip.get("model_name", "")), owner],
			"В СТОЙКЕ КЛАНА" if mounted else "РЕЗЕРВ ПУЛА",
			UiPalette.ACCENT_EMERALD if mounted else UiPalette.BORDER_STANDARD,
			20,
			14
		)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		p.body_vbox.add_child(row)

		var sc := Label.new()
		sc.text = "ВКЛАД МОЩИ: +%s (авто-копия)" % NumberFormatter.format_compact(float(chip.get("compute_score", 0.0)))
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_theme_font_size_override("font_size", 19)
		sc.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
		row.add_child(sc)

		if can_manage:
			var m_btn := Button.new()
			m_btn.text = "СНЯТЬ В РЕЗЕРВ" if mounted else "В СТОЙКУ КЛАНА"
			m_btn.custom_minimum_size = Vector2(210, 50)
			m_btn.add_theme_font_size_override("font_size", 18)
			ThemeApplier.apply_button_styles(m_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_HOVER, UiPalette.TEXT_PRIMARY, 12, 2)
			m_btn.pressed.connect(func():
				AudioHaptics.tap_feedback()
				GameState.mutate_clan("toggle_mount", {"owner_nickname": owner})
			)
			row.add_child(m_btn)
		_content_vbox.add_child(p)


func _build_roster_tab(c: Dictionary) -> void:
	var members: Array = c.get("members", [])
	var total_pct := 0
	for m in members:
		total_pct += int(m.get("income_share_pct", 0))

	var sum_panel := TechPanel.new(TechPanel.Tier.CARD, "СОСТАВ: %d / 20 УЧАСТНИКОВ" % members.size(), "РАСПРЕДЕЛЕНО ДОХОДА: %d%% / 100%%" % total_pct, UiPalette.ACCENT_CYAN, 20, 14)
	_content_vbox.add_child(sum_panel)

	for m in members:
		var pid := str(m.get("player_id", ""))
		var role_txt := str(ROLE_LABELS.get(str(m.get("role", "member")), "УЧАСТНИК"))
		var card := TechPanel.new(TechPanel.Tier.CARD, "%s  ·  %s" % [str(m.get("nickname", "")), role_txt], "ЛУЧШИЙ ЧИП: %s" % NumberFormatter.format_compact(float(m.get("best_chip_score", 0.0))), UiPalette.BORDER_STANDARD, 20, 14)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.body_vbox.add_child(row)

		var share_lbl := Label.new()
		share_lbl.text = "ДОЛЯ КЛАНОВОГО ДОХОДА: %d%%" % int(m.get("income_share_pct", 0))
		share_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		share_lbl.add_theme_font_override("font", FontRegistry.get_bold())
		share_lbl.add_theme_font_size_override("font_size", 20)
		share_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
		row.add_child(share_lbl)

		for delta in [-5, 5]:
			var b := Button.new()
			b.text = ("%+d%%" % delta)
			b.custom_minimum_size = Vector2(96, 52)
			b.add_theme_font_override("font", FontRegistry.get_bold())
			b.add_theme_font_size_override("font_size", 19)
			ThemeApplier.apply_button_styles(b, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_HOVER, UiPalette.TEXT_PRIMARY, 12, 2)
			var d_val := int(delta)
			b.pressed.connect(func():
				AudioHaptics.tap_feedback()
				GameState.mutate_clan("share", {"member_player_id": pid, "delta_pct": d_val})
			)
			row.add_child(b)
		if str(c.get("player_role", "")) == "leader" and str(m.get("role", "")) != "leader":
			var r_btn := Button.new()
			r_btn.text = "СНЯТЬ ЗАМА" if str(m.get("role", "")) == "coleader" else "ДАТЬ ЗАМА"
			r_btn.custom_minimum_size = Vector2(160, 52)
			r_btn.add_theme_font_size_override("font_size", 18)
			ThemeApplier.apply_button_styles(r_btn, UiPalette.ACCENT_PURPLE_DIM, UiPalette.ACCENT_PURPLE_LIGHT, UiPalette.ACCENT_PURPLE_LIGHT, 12, 2)
			r_btn.pressed.connect(func():
				AudioHaptics.tap_feedback()
				GameState.mutate_clan("toggle_role", {"member_player_id": pid})
			)
			row.add_child(r_btn)
		_content_vbox.add_child(card)


func _build_war_tab(c: Dictionary) -> void:
	var chest_eval := ClanCalculator.evaluate_weekly_chest_claim(c)
	var chest_btn := Button.new()
	chest_btn.custom_minimum_size = Vector2(0, 72)
	chest_btn.add_theme_font_override("font", FontRegistry.get_bold())
	chest_btn.add_theme_font_size_override("font_size", 20)
	if bool(chest_eval.get("ok", false)):
		var rew: Dictionary = chest_eval["reward"]
		chest_btn.text = "🎁 ЗАБРАТЬ %s (+%d 💎 · +%d Ⓟ)" % [str(rew["title"]), int(rew["crystals"]), int(rew["tech_points"])]
		ThemeApplier.apply_button_styles(chest_btn, UiPalette.ACCENT_AMBER, UiPalette.ACCENT_AMBER_CORE, UiPalette.TEXT_ON_EMERALD, 16, 2)
		chest_btn.pressed.connect(func():
			AudioHaptics.tap_feedback()
			GameState.mutate_clan("claim_chest")
		)
	else:
		chest_btn.text = str(chest_eval.get("message", "Сундук недели уже получен"))
		chest_btn.disabled = true
		ThemeApplier.apply_button_styles(chest_btn, UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, UiPalette.TEXT_MUTED, 16, 2)
	_content_vbox.add_child(chest_btn)

	for st in c.get("war_standings", []):
		var rnk := int(st.get("rank", 1))
		var mine := bool(st.get("is_player_clan", false))
		var b_col := UiPalette.ACCENT_AMBER if rnk <= 3 else UiPalette.BORDER_STANDARD
		if mine:
			b_col = UiPalette.ACCENT_CYAN
		var card := TechPanel.new(
			TechPanel.Tier.CARD_ALT if mine else TechPanel.Tier.CARD,
			"#%d  [%s] %s" % [rnk, str(st.get("clan_tag", "")), str(st.get("clan_name", ""))],
			"СИЛА: %s" % NumberFormatter.format_compact(float(st.get("war_score", 0.0))),
			b_col,
			20,
			14
		)
		var chest := Label.new()
		chest.text = "🎁 %s" % str(st.get("chest_tier", ""))
		chest.add_theme_font_override("font", FontRegistry.get_bold())
		chest.add_theme_font_size_override("font_size", 19)
		chest.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER if rnk <= 3 else UiPalette.TEXT_MUTED)
		card.body_vbox.add_child(chest)
		_content_vbox.add_child(card)
