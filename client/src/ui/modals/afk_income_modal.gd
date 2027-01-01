class_name AfkIncomeModal
extends ModalFrame
## Модальное окно отчёта оффлайн (AFK) прибыли при возвращении в игру (с кнопкой удвоения ×2 за Rewarded Ad, US-303).


func _init() -> void:
	super._init("afk_income", "ОТЧЁТ ОФФЛАЙН-РАБОТЫ ЦОД")


func _ready() -> void:
	_build_report()


func _build_report() -> void:
	var report: Dictionary = GameState.pending_afk_report
	var elapsed := int(report.get("elapsed_sec", 0))
	var gross := float(report.get("gross_earned", 0.0))
	var elec := float(report.get("electricity_paid", 0.0))
	var net := float(report.get("net_earned", 0.0))
	var eco_triggered := bool(report.get("power_saving_triggered", false))

	var summary := TechPanel.new(
		TechPanel.Tier.CARD_ALT,
		"АВТОНОМНАЯ СМЕНА ЗАВЕРШЕНА",
		"ОТСУТСТВИЕ: %s" % NumberFormatter.format_duration(elapsed),
		UiPalette.ACCENT_EMERALD,
		24,
		20
	)
	content_vbox.add_child(summary)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	summary.body_vbox.add_child(grid)

	grid.add_child(StatMiniCard.new("ВАЛОВАЯ ВЫРУЧКА", "+" + NumberFormatter.format_money(gross), UiPalette.ACCENT_EMERALD))
	grid.add_child(StatMiniCard.new("ОПЛАТА СВЕТА", "-" + NumberFormatter.format_money(elec), UiPalette.ACCENT_AMBER))

	var net_lbl := Label.new()
	net_lbl.text = "ЧИСТЫЙ AFK-ДОХОД: +%s" % NumberFormatter.format_money(net)
	net_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	net_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	net_lbl.add_theme_font_size_override("font_size", 32)
	net_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	summary.body_vbox.add_child(net_lbl)

	if eco_triggered:
		var warn := Label.new()
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warn.text = "⚠ Во время смены сработала защита от банкротства: ЦОД перешёл в энергосбережение, баланс сохранён без ухода в минус."
		warn.add_theme_font_size_override("font_size", 19)
		warn.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER)
		summary.body_vbox.add_child(warn)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	footer_vbox.add_child(btns)

	var claim_btn := Button.new()
	claim_btn.text = "ЗАБРАТЬ +%s" % NumberFormatter.format_money(net)
	claim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim_btn.custom_minimum_size = Vector2(0, 78)
	claim_btn.add_theme_font_override("font", FontRegistry.get_bold())
	claim_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(claim_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 16, 2)
	claim_btn.pressed.connect(func(): _claim(false))
	btns.add_child(claim_btn)

	var double_btn := Button.new()
	double_btn.text = "▶ ×2 ЗА РЕКЛАМУ (+%s)" % NumberFormatter.format_money(net * 2.0)
	double_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	double_btn.custom_minimum_size = Vector2(0, 78)
	double_btn.add_theme_font_override("font", FontRegistry.get_bold())
	double_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(double_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	double_btn.pressed.connect(func(): _claim(true))
	btns.add_child(double_btn)


func _claim(double_via_ad: bool) -> void:
	AudioHaptics.tap_feedback()
	if double_via_ad:
		RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.AFK_DOUBLE)
	else:
		GameState.claim_afk_income(false)
	close_requested.emit()
