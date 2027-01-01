class_name TopHud
extends PanelContainer
## Постоянный верхний HUD-бар: Аватар/Профиль, метрики игрока, поток $/МИН и кнопка Баланса/Магазина.

var _font_bold: Font = FontRegistry.get_bold()

var _power_label: Label
var _crystals_label: Label
var _tech_points_label: Label
var _tech_node_label: Label
var _rate_caption_label: Label
var _net_rate_label: Label
var _money_label: Label
var _update_badge_btn: Button


func _ready() -> void:
	custom_minimum_size = Vector2(0, 148)
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = UiPalette.BG_TOP_BAR
	bar_style.border_color = UiPalette.BORDER_SUBTLE
	bar_style.border_width_bottom = 2
	bar_style.content_margin_left = 24
	bar_style.content_margin_right = 24
	bar_style.content_margin_top = 18
	bar_style.content_margin_bottom = 18
	add_theme_stylebox_override("panel", bar_style)

	_build_ui()
	_connect_signals()
	_refresh_all()


func _build_ui() -> void:
	var root_row := HBoxContainer.new()
	root_row.add_theme_constant_override("separation", 18)
	root_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root_row)

	# 1. Круглая кнопка Аватара / Профиля (слева)
	var avatar_btn := Button.new()
	avatar_btn.custom_minimum_size = Vector2(96, 96)
	avatar_btn.tooltip_text = "Профиль игрока"
	var av_normal := ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, 48, 3, 0, 0)
	var av_hover := ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM.lightened(0.08), UiPalette.ACCENT_CYAN, 48, 3, 0, 0)
	avatar_btn.add_theme_stylebox_override("normal", av_normal)
	avatar_btn.add_theme_stylebox_override("hover", av_hover)
	avatar_btn.add_theme_stylebox_override("pressed", av_normal)
	avatar_btn.add_theme_stylebox_override("focus", av_hover)
	avatar_btn.pressed.connect(_on_avatar_pressed)

	var avatar_icon := VectorIcon.new(VectorIcon.Kind.AVATAR, UiPalette.ACCENT_CYAN, 3.6)
	avatar_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avatar_btn.add_child(avatar_icon)
	root_row.add_child(avatar_btn)

	# 2. Блок метрик игрока (Мощность ЦОД, Кристаллы, Очки технологий)
	var metrics_col := VBoxContainer.new()
	metrics_col.alignment = BoxContainer.ALIGNMENT_CENTER
	metrics_col.add_theme_constant_override("separation", 8)
	root_row.add_child(metrics_col)

	var power_row := HBoxContainer.new()
	power_row.add_theme_constant_override("separation", 8)
	var gauge_icon := VectorIcon.new(VectorIcon.Kind.GAUGE, UiPalette.ACCENT_AMBER, 2.8)
	gauge_icon.custom_minimum_size = Vector2(28, 28)
	power_row.add_child(gauge_icon)

	_power_label = _make_value_label("9.58K", 28, UiPalette.TEXT_PRIMARY)
	power_row.add_child(_power_label)
	metrics_col.add_child(power_row)

	var currencies_row := HBoxContainer.new()
	currencies_row.add_theme_constant_override("separation", 12)

	var crystal_group := HBoxContainer.new()
	crystal_group.add_theme_constant_override("separation", 6)
	var crystal_icon := VectorIcon.new(VectorIcon.Kind.CRYSTAL, UiPalette.ACCENT_CRYSTAL, 2.4)
	crystal_icon.custom_minimum_size = Vector2(24, 24)
	crystal_group.add_child(crystal_icon)
	_crystals_label = _make_value_label("251", 25, UiPalette.TEXT_PRIMARY)
	crystal_group.add_child(_crystals_label)
	currencies_row.add_child(crystal_group)

	var tech_group := HBoxContainer.new()
	tech_group.add_theme_constant_override("separation", 6)
	var tech_icon := VectorIcon.new(VectorIcon.Kind.TECH_POINT, UiPalette.ACCENT_PURPLE_LIGHT, 2.4)
	tech_icon.custom_minimum_size = Vector2(26, 26)
	tech_group.add_child(tech_icon)
	_tech_points_label = _make_value_label("35", 25, UiPalette.TEXT_PRIMARY)
	tech_group.add_child(_tech_points_label)
	currencies_row.add_child(tech_group)

	metrics_col.add_child(currencies_row)

	# 3. Центральный индикатор потока (Техпроцесс + ДОХОД /МИН x2 + $83M)
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.alignment = BoxContainer.ALIGNMENT_CENTER
	center_col.add_theme_constant_override("separation", 2)
	root_row.add_child(center_col)

	_tech_node_label = _make_value_label("7NM", 24, UiPalette.TEXT_PRIMARY)
	_tech_node_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_col.add_child(_tech_node_label)

	_rate_caption_label = Label.new()
	_rate_caption_label.text = "ДОХОД /МИН ×2"
	_rate_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rate_caption_label.add_theme_font_size_override("font_size", 18)
	_rate_caption_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	center_col.add_child(_rate_caption_label)

	_net_rate_label = _make_value_label("$83M", 36, UiPalette.ACCENT_EMERALD)
	_net_rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_col.add_child(_net_rate_label)

	_update_badge_btn = Button.new()
	_update_badge_btn.visible = false
	_update_badge_btn.text = "⬆ ОБНОВИТЬ"
	_update_badge_btn.custom_minimum_size = Vector2(148, 38)
	_update_badge_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_update_badge_btn.add_theme_font_size_override("font_size", 17)
	ThemeApplier.apply_button_styles(_update_badge_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 18, 1, 12, 4)
	_update_badge_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		EventBus.modal_requested.emit("update", {})
	)
	center_col.add_child(_update_badge_btn)

	# 4. Капсульная кнопка Баланса и Магазина (справа)
	var wallet_btn := Button.new()
	wallet_btn.custom_minimum_size = Vector2(296, 94)
	wallet_btn.tooltip_text = "Баланс и Магазин"
	var w_normal := ThemeApplier.make_pill(UiPalette.ACCENT_EMERALD_DIM, UiPalette.BORDER_EMERALD, 46, 2, 18, 12)
	var w_hover := ThemeApplier.make_pill(UiPalette.ACCENT_EMERALD_DIM.lightened(0.08), UiPalette.ACCENT_EMERALD, 46, 2, 18, 12)
	wallet_btn.add_theme_stylebox_override("normal", w_normal)
	wallet_btn.add_theme_stylebox_override("hover", w_hover)
	wallet_btn.add_theme_stylebox_override("pressed", w_normal)
	wallet_btn.add_theme_stylebox_override("focus", w_hover)
	wallet_btn.pressed.connect(_on_wallet_pressed)

	var wallet_row := HBoxContainer.new()
	wallet_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wallet_row.offset_left = 18
	wallet_row.offset_right = -18
	wallet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_row.add_theme_constant_override("separation", 14)
	wallet_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bill_icon := VectorIcon.new(VectorIcon.Kind.CASH_BILL, UiPalette.ACCENT_EMERALD, 2.5)
	bill_icon.custom_minimum_size = Vector2(56, 42)
	wallet_row.add_child(bill_icon)

	_money_label = _make_value_label("$9.66B", 34, UiPalette.ACCENT_EMERALD)
	_money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wallet_row.add_child(_money_label)

	wallet_btn.add_child(wallet_row)
	root_row.add_child(wallet_btn)


func _make_value_label(initial_text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = initial_text
	lbl.add_theme_font_override("font", _font_bold)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _connect_signals() -> void:
	EventBus.profile_updated.connect(_on_profile_updated)
	EventBus.currencies_updated.connect(_on_currencies_updated)
	EventBus.economy_updated.connect(_on_economy_updated)
	EventBus.power_saving_changed.connect(func(_enabled: bool): _on_economy_updated(GameState.economy))
	EventBus.update_state_changed.connect(_on_update_state_changed)
	EventBus.network_status_changed.connect(_on_network_status_changed)


func _refresh_all() -> void:
	_on_profile_updated(GameState.profile)
	_on_currencies_updated(GameState.currencies)
	_on_economy_updated(GameState.economy)
	_on_network_status_changed("ONLINE" if BackendGateway.is_online_mode() else "MOCK", BackendGateway.network_status, BackendGateway.last_latency_ms)


func _on_profile_updated(profile: Dictionary) -> void:
	if profile.is_empty():
		return
	_power_label.text = NumberFormatter.format_compact(float(profile.get("datacenter_power", 0.0)))
	_refresh_tech_and_net_caption()


func _on_network_status_changed(_mode_label: String, _status: String, _latency_ms: int) -> void:
	_refresh_tech_and_net_caption()


func _refresh_tech_and_net_caption() -> void:
	var node_txt := str(GameState.profile.get("tech_node_label", "7NM"))
	if not BackendGateway.is_online_mode():
		_tech_node_label.text = "%s · MOCK" % node_txt
		_tech_node_label.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
		return
	match BackendGateway.network_status:
		"online":
			_tech_node_label.text = "%s · ● %dмс" % [node_txt, BackendGateway.last_latency_ms]
			_tech_node_label.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
		"retrying", "connecting":
			_tech_node_label.text = "%s · ⟳ СЕТЬ" % node_txt
			_tech_node_label.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER)
		_:
			_tech_node_label.text = "%s · ✕ ОФФЛАЙН" % node_txt
			_tech_node_label.add_theme_color_override("font_color", UiPalette.ACCENT_RED)


func _on_currencies_updated(currencies: Dictionary) -> void:
	if currencies.is_empty():
		return
	_money_label.text = NumberFormatter.format_money(float(currencies.get("money", 0.0)))
	_crystals_label.text = NumberFormatter.format_compact(float(currencies.get("crystals", 0)))
	_tech_points_label.text = NumberFormatter.format_compact(float(currencies.get("tech_points", 0)))


func _on_economy_updated(economy: Dictionary) -> void:
	if economy.is_empty():
		return
	var base_rate := float(economy.get("net_income_per_min", 0.0))
	var mult := float(economy.get("boost_multiplier", 1.0))
	var effective_rate := base_rate * mult
	_net_rate_label.text = NumberFormatter.format_money(effective_rate)

	if AudioHaptics.battery_saver_enabled or bool(economy.get("power_saving_active", false)):
		_rate_caption_label.text = "ЭКО 30FPS · /МИН"
		_rate_caption_label.add_theme_color_override("font_color", UiPalette.ACCENT_AMBER)
	elif mult > 1.01:
		_rate_caption_label.text = "ДОХОД /МИН ×%d" % int(roundf(mult))
		_rate_caption_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	else:
		_rate_caption_label.text = "ДОХОД /МИН"
		_rate_caption_label.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)


func _on_avatar_pressed() -> void:
	AudioHaptics.tap_feedback()
	EventBus.modal_requested.emit("profile", {})


func _on_wallet_pressed() -> void:
	AudioHaptics.tap_feedback()
	EventBus.modal_requested.emit("shop", {})


func _on_update_state_changed(snap: Dictionary) -> void:
	if _update_badge_btn == null:
		return
	var has_new := int(snap.get("status", 0)) == UpdateService.Status.UPDATE_AVAILABLE
	_update_badge_btn.visible = has_new
	if has_new:
		var rver := str(snap.get("remote_release", {}).get("version", ""))
		_update_badge_btn.text = "⬆ v" + rver
		_tech_node_label.visible = false
	else:
		_tech_node_label.visible = true
