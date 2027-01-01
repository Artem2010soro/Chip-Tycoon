class_name DatacenterAllocationCard
extends TechPanel
## Панель процентной балансировки мощностей ЦОД: Фарм $ / Защита Firewall / Резерв Атаки (сумма 100% + таймер КД).

var _farm_slider: TechSlider
var _fw_slider: TechSlider
var _farm_lbl: Label
var _fw_lbl: Label
var _atk_lbl: Label
var _apply_btn: Button
var _status_lbl: Label

var _draft_farm: int = 65
var _draft_fw: int = 20
var _draft_atk: int = 15


func _init() -> void:
	super._init(TechPanel.Tier.CARD, "БАЛАНС МОЩНОСТЕЙ ЦОД", "КД: ГОТОВО", UiPalette.BORDER_STANDARD, 22, 18)
	_build_controls()


func _build_controls() -> void:
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 10)
	body_vbox.add_child(presets)

	for cfg in [
		{"label": "ФАРМ 70/20/10", "f": 70, "w": 20},
		{"label": "БАЛАНС 50/30/20", "f": 50, "w": 30},
		{"label": "ЩИТ 20/65/15", "f": 20, "w": 65},
	]:
		var p_btn := Button.new()
		p_btn.text = str(cfg["label"])
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.custom_minimum_size = Vector2(0, 54)
		p_btn.add_theme_font_size_override("font_size", 18)
		ThemeApplier.apply_button_styles(p_btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_SECONDARY, 14, 2, 10, 8)
		var f_val := int(cfg["f"])
		var w_val := int(cfg["w"])
		p_btn.pressed.connect(func():
			AudioHaptics.tap_feedback()
			_set_draft(f_val, w_val)
		)
		presets.add_child(p_btn)

	_farm_lbl = _make_row_header("ФАРМ ВАЛЮТЫ ($)", UiPalette.ACCENT_EMERALD)
	_farm_slider = TechSlider.new(65, 0, 100)
	_farm_slider.value_changed.connect(func(v: int): _set_draft(v, mini(_draft_fw, 100 - v)))
	body_vbox.add_child(_farm_slider)

	_fw_lbl = _make_row_header("ЗАЩИТА FIREWALL", UiPalette.ACCENT_CYAN)
	_fw_slider = TechSlider.new(20, 0, 100)
	_fw_slider.value_changed.connect(func(v: int):
		var clamped_w := mini(v, 100 - _draft_farm)
		_set_draft(_draft_farm, clamped_w)
	)
	body_vbox.add_child(_fw_slider)

	_atk_lbl = _make_row_header("РЕЗЕРВ АТАКИ (PVP)", UiPalette.ACCENT_AMBER)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	body_vbox.add_child(footer)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 19)
	_status_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	_status_lbl.text = "Сумма направлений всегда равна 100%"
	footer.add_child(_status_lbl)

	_apply_btn = Button.new()
	_apply_btn.text = "ПРИМЕНИТЬ БАЛАНС"
	_apply_btn.custom_minimum_size = Vector2(310, 66)
	_apply_btn.add_theme_font_override("font", FontRegistry.get_bold())
	_apply_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_apply_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
	_apply_btn.pressed.connect(_on_apply_pressed)
	footer.add_child(_apply_btn)

	_refresh_labels()


func sync_from_state(alloc: Dictionary, cooldown_until_utc: int) -> void:
	_draft_farm = int(alloc.get("farm_pct", 65))
	_draft_fw = int(alloc.get("firewall_pct", 20))
	_draft_atk = maxi(0, 100 - _draft_farm - _draft_fw)
	_farm_slider.set_value_no_signal(_draft_farm)
	_fw_slider.set_value_no_signal(_draft_fw)
	_refresh_labels()
	refresh_cooldown(cooldown_until_utc)


func refresh_cooldown(cooldown_until_utc: int) -> void:
	var rem := TimeService.remaining_seconds(cooldown_until_utc)
	if rem > 0:
		set_header("БАЛАНС МОЩНОСТЕЙ ЦОД", "КД СМЕНЫ: %s" % NumberFormatter.format_duration(rem))
		_apply_btn.disabled = true
		_apply_btn.text = "ПЕРЕЗАРЯДКА (%dс)" % rem
	else:
		set_header("БАЛАНС МОЩНОСТЕЙ ЦОД", "КД: ГОТОВО")
		_apply_btn.disabled = false
		_apply_btn.text = "ПРИМЕНИТЬ БАЛАНС"


func _set_draft(farm: int, fw: int) -> void:
	_draft_farm = clampi(farm, 0, 100)
	_draft_fw = clampi(fw, 0, 100 - _draft_farm)
	_draft_atk = 100 - _draft_farm - _draft_fw
	_farm_slider.set_value_no_signal(_draft_farm)
	_fw_slider.set_value_no_signal(_draft_fw)
	_refresh_labels()


func _refresh_labels() -> void:
	_farm_lbl.text = "ФАРМ ВАЛЮТЫ ($): %d%%" % _draft_farm
	_fw_lbl.text = "ЗАЩИТА FIREWALL: %d%%" % _draft_fw
	_atk_lbl.text = "РЕЗЕРВ АТАКИ (PVP): %d%%  (автоостаток до 100%%)" % _draft_atk


func _on_apply_pressed() -> void:
	AudioHaptics.tap_feedback()
	var resp := GameState.update_dc_allocation(_draft_farm, _draft_fw, _draft_atk)
	if resp.get("ok", false):
		_status_lbl.text = "Режим ЦОД обновлён (%d%% / %d%% / %d%%)" % [_draft_farm, _draft_fw, _draft_atk]
	else:
		_status_lbl.text = str(resp.get("error", {}).get("message", "Ошибка смены режима."))


func _make_row_header(caption: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = caption
	lbl.add_theme_font_override("font", FontRegistry.get_bold())
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", col)
	body_vbox.add_child(lbl)
	return lbl
