class_name PvpBattleBanner
extends TechPanel
## Визуализация тактического пробоя Firewall по 3 боевым векторам («камень-ножницы-бумага») и карточка трофеев взлома.

var _headline_lbl: Label
var _vectors_lbl: Label
var _breach_bar: ProgressBar
var _loot_lbl: Label


func _init() -> void:
	super._init(TechPanel.Tier.CARD_ALT, "ПОСЛЕДНИЙ ПРОТОКОЛ ВЗЛОМА FIREWALL", "СЕССИЯ PVP", UiPalette.ACCENT_CYAN, 22, 18)
	_build_content()


func _build_content() -> void:
	_headline_lbl = Label.new()
	_headline_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_headline_lbl.add_theme_font_size_override("font_size", 25)
	body_vbox.add_child(_headline_lbl)

	_vectors_lbl = Label.new()
	_vectors_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vectors_lbl.add_theme_font_size_override("font_size", 19)
	_vectors_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	body_vbox.add_child(_vectors_lbl)

	_breach_bar = ProgressBar.new()
	_breach_bar.min_value = 0.0
	_breach_bar.max_value = 100.0
	_breach_bar.show_percentage = false
	_breach_bar.custom_minimum_size = Vector2(0, 22)
	_breach_bar.add_theme_stylebox_override("background", ThemeApplier.make_panel(UiPalette.SURFACE_SLOT, UiPalette.BORDER_STANDARD, 10, 1, 0, 0))
	body_vbox.add_child(_breach_bar)

	_loot_lbl = Label.new()
	_loot_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_loot_lbl.add_theme_font_size_override("font_size", 21)
	body_vbox.add_child(_loot_lbl)


func show_report(report: Dictionary, animate: bool = false) -> void:
	if report.is_empty():
		visible = false
		return
	visible = true

	var win := bool(report.get("victory", false))
	var opp := str(report.get("opponent_name", "НЕИЗВЕСТНЫЙ ЦОД"))
	var pct := int(report.get("breach_score_pct", 50))
	var v_won := int(report.get("vectors_won", 0))
	var exp_txt := str(report.get("exploit_used", "БЕЗ СКРИПТА"))

	var accent := UiPalette.ACCENT_EMERALD if win else UiPalette.ACCENT_RED
	add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD_ALT, accent, 22, 2, 22, 18))
	_breach_bar.add_theme_stylebox_override("fill", ThemeApplier.make_panel(accent, accent, 10, 0, 0, 0))

	_headline_lbl.text = ("%s · FIREWALL ПРОБИТ (%d%%)" if win else "%s · АТАКА ОТРАЖЕНА (%d%%)") % [opp, pct]
	_headline_lbl.add_theme_color_override("font_color", accent)
	_vectors_lbl.text = "Превосходство по векторам: %d из 3  ·  Эксплойт: %s  ·  [Вычисл. > Защита > Сеть > Вычисл.]" % [v_won, exp_txt]

	var elo := int(report.get("elo_delta", 0))
	var elo_str := ("+%d ELO" % elo) if elo >= 0 else ("%d ELO" % elo)
	if win:
		_loot_lbl.text = "ТРОФЕИ: +%s   ·   +%d Ⓟ   ·   %s" % [
			NumberFormatter.format_money(float(report.get("money_delta", 0.0))),
			int(report.get("tech_points_delta", 0)),
			elo_str,
		]
	else:
		_loot_lbl.text = "ИТОГ СТОЛКНОВЕНИЯ: %s  (ресурсы ЦОД не потеряны)" % elo_str
	_loot_lbl.add_theme_color_override("font_color", accent)

	if animate and is_inside_tree():
		_breach_bar.value = 0.0
		var tw := create_tween()
		tw.tween_property(_breach_bar, "value", float(pct), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_breach_bar.value = float(pct)
