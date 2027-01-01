class_name SettingsModal
extends ModalFrame
## Модальное окно Настроек (по референсу 4): звук, вибрация, эко-режим 30 FPS, уведомления, облако и копирование ID.

var _music_val_lbl: Label
var _music_slider: TechSlider
var _sfx_val_lbl: Label
var _sfx_slider: TechSlider
var _haptics_sub_lbl: Label
var _haptics_toggle: TechToggle
var _eco_sub_lbl: Label
var _eco_toggle: TechToggle
var _notify_sub_lbl: Label
var _notify_toggle: TechToggle
var _notify_pills: Dictionary = {}
var _community_btn: Button
var _cloud_status_lbl: Label
var _cloud_btn: Button
var _player_id_lbl: Label
var _copy_btn: Button
var _update_btn: Button


func _init() -> void:
	super._init("НАСТРОЙКИ", "", true)
	_build_settings_ui()


func _ready() -> void:
	EventBus.settings_updated.connect(func(_s: Dictionary): refresh_view())
	EventBus.update_state_changed.connect(func(_snap: Dictionary): _refresh_update_btn())
	EventBus.network_status_changed.connect(func(_m: String, _st: String, _lat: int): refresh_view())
	refresh_view()


func refresh_view() -> void:
	var s := GameState.settings
	if s.is_empty():
		return

	var m_vol := int(s.get("music_volume", 30))
	_music_slider.set_value_no_signal(m_vol)
	_music_val_lbl.text = "%d%%" % m_vol

	var sfx_vol := int(s.get("sfx_volume", 30))
	_sfx_slider.set_value_no_signal(sfx_vol)
	_sfx_val_lbl.text = "%d%%" % sfx_vol

	var hap := bool(s.get("haptics_enabled", true))
	_haptics_toggle.set_state_no_signal(hap)
	_set_state_caption(_haptics_sub_lbl, hap, "ВКЛ", "ВЫКЛ")

	var eco := bool(s.get("battery_saver", false))
	_eco_toggle.set_state_no_signal(eco)
	_set_state_caption(_eco_sub_lbl, eco, "ВКЛ (30 FPS)", "ВЫКЛ (60 FPS)")

	var notif_on := bool(s.get("notifications_enabled", true))
	var scheduled_cnt := MobileSdkBridge.get_scheduled_notifications().size()
	_notify_toggle.set_state_no_signal(notif_on)
	_set_state_caption(_notify_sub_lbl, notif_on, "ВКЛ · АКТИВНЫХ PUSH: %d" % scheduled_cnt, "ВЫКЛ")

	for key in _notify_pills.keys():
		var btn: Button = _notify_pills[key]["button"]
		var label_base: String = _notify_pills[key]["title"]
		var active := notif_on and bool(s.get(key, true))
		btn.disabled = not notif_on
		btn.text = "● " + label_base if active else "○ " + label_base
		if active:
			ThemeApplier.apply_button_styles(btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 16, 2, 14, 12)
		else:
			ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_SLOT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_MUTED, 16, 2, 14, 12)

	var claimed := bool(s.get("community_reward_claimed", false))
	_community_btn.text = "DISCORD\n✓ БОНУС ПОЛУЧЕН" if claimed else "DISCORD\n+10 💎 БОНУС"

	var cloud_on := bool(s.get("cloud_linked", false))
	if BackendGateway.is_online_mode():
		var net_tag := "ONLINE %dмс" % BackendGateway.last_latency_ms if BackendGateway.network_status == "online" else BackendGateway.network_status.to_upper()
		_cloud_status_lbl.text = "● FASTAPI %s%s" % [net_tag, " · GOOGLE/APPLE LINKED" if cloud_on else " · GUEST JWT"]
		_cloud_status_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD if BackendGateway.network_status == "online" else UiPalette.ACCENT_AMBER)
		_cloud_btn.text = "ПРИВЯЗАТЬ ID" if not cloud_on else "ЛОКАЛЬНЫЙ MOCK"
	else:
		_cloud_status_lbl.text = "● ПРОФИЛЬ СИНХРОНИЗИРОВАН" if cloud_on else "● RECOVERY OFF (LOCAL MOCK)"
		_cloud_status_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD if cloud_on else UiPalette.TEXT_MUTED)
		_cloud_btn.text = "ОНЛАЙН API"

	_player_id_lbl.text = str(GameState.profile.get("player_id", "cxvErZf4qtQ33aAMbbjuVb6dcp8s"))
	_refresh_update_btn()


func _build_settings_ui() -> void:
	# 1. Блок Аудио, Вибрации и Экономии заряда
	var media_panel := TechPanel.new(TechPanel.Tier.CARD)
	content_vbox.add_child(media_panel)

	var music_row := _make_slider_row(VectorIcon.Kind.MUSIC, "МУЗЫКА", 30)
	_music_val_lbl = music_row["sub_label"]
	_music_slider = music_row["slider"]
	_music_slider.value_changed.connect(func(v: int):
		_music_val_lbl.text = "%d%%" % v
		GameState.update_settings({"music_volume": v})
	)
	media_panel.body_vbox.add_child(music_row["row"])

	var sfx_row := _make_slider_row(VectorIcon.Kind.SFX, "ЗВУК", 30)
	_sfx_val_lbl = sfx_row["sub_label"]
	_sfx_slider = sfx_row["slider"]
	_sfx_slider.value_changed.connect(func(v: int):
		_sfx_val_lbl.text = "%d%%" % v
		GameState.update_settings({"sfx_volume": v})
	)
	media_panel.body_vbox.add_child(sfx_row["row"])

	var hap_row := _make_toggle_row(VectorIcon.Kind.VIBRATION, "ВИБРАЦИЯ", true)
	_haptics_sub_lbl = hap_row["sub_label"]
	_haptics_toggle = hap_row["toggle"]
	_haptics_toggle.toggled_value.connect(func(on: bool): GameState.update_settings({"haptics_enabled": on}))
	media_panel.body_vbox.add_child(hap_row["row"])

	var eco_row := _make_toggle_row(VectorIcon.Kind.BATTERY, "ЭКОНОМИЯ ЗАРЯДА", false)
	_eco_sub_lbl = eco_row["sub_label"]
	_eco_toggle = eco_row["toggle"]
	_eco_toggle.toggled_value.connect(func(on: bool): GameState.set_battery_saver(on))
	media_panel.body_vbox.add_child(eco_row["row"])

	# 2. Блок Уведомлений
	var notif_panel := TechPanel.new(TechPanel.Tier.CARD)
	content_vbox.add_child(notif_panel)

	var master_row := _make_toggle_row(VectorIcon.Kind.BELL, "УВЕДОМЛЕНИЯ", true)
	_notify_sub_lbl = master_row["sub_label"]
	_notify_toggle = master_row["toggle"]
	_notify_toggle.toggled_value.connect(func(on: bool): GameState.update_settings({"notifications_enabled": on}))
	notif_panel.body_vbox.add_child(master_row["row"])

	var pills_row := HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 12)
	notif_panel.body_vbox.add_child(pills_row)

	for cfg in [
		{"key": "notify_daily", "title": "ЕЖЕДНЕВНО"},
		{"key": "notify_timers", "title": "ТАЙМЕРЫ"},
		{"key": "notify_clan", "title": "КЛАН"},
	]:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 68)
		btn.add_theme_font_size_override("font_size", 20)
		var k: String = cfg["key"]
		btn.pressed.connect(func():
			AudioHaptics.tap_feedback()
			var cur := bool(GameState.settings.get(k, true))
			GameState.update_settings({k: not cur})
		)
		pills_row.add_child(btn)
		_notify_pills[k] = {"button": btn, "title": cfg["title"]}

	# 3. Три плитки: Язык, Поддержка, Discord (+10 кристаллов)
	var links_row := HBoxContainer.new()
	links_row.add_theme_constant_override("separation", 14)
	content_vbox.add_child(links_row)

	var lang_btn := Button.new()
	lang_btn.text = "ЯЗЫК\nРУССКИЙ"
	lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_btn.custom_minimum_size = Vector2(0, 118)
	lang_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(lang_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.BORDER_HOVER, UiPalette.ACCENT_CYAN, 20, 2)
	links_row.add_child(lang_btn)

	var sup_btn := Button.new()
	sup_btn.text = "ПОДДЕРЖКА\nТИКЕТ / FAQ"
	sup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sup_btn.custom_minimum_size = Vector2(0, 118)
	sup_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(sup_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.BORDER_HOVER, UiPalette.ACCENT_CYAN, 20, 2)
	links_row.add_child(sup_btn)

	_community_btn = Button.new()
	_community_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_community_btn.custom_minimum_size = Vector2(0, 118)
	_community_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_community_btn, UiPalette.ACCENT_PURPLE_DIM, UiPalette.ACCENT_PURPLE, UiPalette.ACCENT_PURPLE_LIGHT, 20, 2)
	_community_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		GameState.claim_community_reward()
		refresh_view()
	)
	links_row.add_child(_community_btn)

	# 4. Облачное сохранение и ID игрока с копированием
	var acc_panel := TechPanel.new(TechPanel.Tier.CARD)
	content_vbox.add_child(acc_panel)

	var cloud_row := HBoxContainer.new()
	cloud_row.add_theme_constant_override("separation", 16)
	cloud_row.alignment = BoxContainer.ALIGNMENT_CENTER
	acc_panel.body_vbox.add_child(cloud_row)

	var cloud_col := VBoxContainer.new()
	cloud_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cloud_col.add_theme_constant_override("separation", 4)
	cloud_row.add_child(cloud_col)

	var cloud_title := Label.new()
	cloud_title.text = "ОБЛАЧНОЕ СОХРАНЕНИЕ"
	cloud_title.add_theme_font_override("font", FontRegistry.get_bold())
	cloud_title.add_theme_font_size_override("font_size", 25)
	cloud_col.add_child(cloud_title)

	_cloud_status_lbl = Label.new()
	_cloud_status_lbl.add_theme_font_size_override("font_size", 19)
	cloud_col.add_child(_cloud_status_lbl)

	_cloud_btn = Button.new()
	_cloud_btn.custom_minimum_size = Vector2(230, 68)
	_cloud_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_cloud_btn, UiPalette.SURFACE_ELEVATED, UiPalette.BORDER_HOVER, UiPalette.TEXT_PRIMARY, 34, 2)
	_cloud_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		if not BackendGateway.is_online_mode():
			var sw := GameState.switch_gateway_mode(true, BackendGateway.endpoint_url)
			if not sw.get("ok", false):
				var cur := bool(GameState.settings.get("cloud_linked", false))
				GameState.update_settings({"cloud_linked": not cur})
		elif not bool(GameState.settings.get("cloud_linked", false)):
			GameState.bind_cloud_account("google")
		else:
			GameState.switch_gateway_mode(false)
		refresh_view()
	)
	cloud_row.add_child(_cloud_btn)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 16)
	id_row.alignment = BoxContainer.ALIGNMENT_CENTER
	acc_panel.body_vbox.add_child(id_row)

	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_col.add_theme_constant_override("separation", 4)
	id_row.add_child(id_col)

	var id_cap := Label.new()
	id_cap.text = "ID ИГРОКА"
	id_cap.add_theme_font_override("font", FontRegistry.get_bold())
	id_cap.add_theme_font_size_override("font_size", 24)
	id_col.add_child(id_cap)

	_player_id_lbl = Label.new()
	_player_id_lbl.clip_text = true
	_player_id_lbl.add_theme_font_size_override("font_size", 20)
	_player_id_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	id_col.add_child(_player_id_lbl)

	_copy_btn = Button.new()
	_copy_btn.text = "❐ КОПИРОВАТЬ"
	_copy_btn.custom_minimum_size = Vector2(240, 68)
	_copy_btn.add_theme_font_size_override("font_size", 21)
	ThemeApplier.apply_button_styles(_copy_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.BORDER_HOVER, UiPalette.ACCENT_CYAN, 16, 2)
	_copy_btn.pressed.connect(_on_copy_player_id)
	id_row.add_child(_copy_btn)

	# Кнопка проверки и установки обновлений с GitHub + версия приложения
	_update_btn = Button.new()
	_update_btn.custom_minimum_size = Vector2(0, 74)
	_update_btn.add_theme_font_size_override("font_size", 21)
	_update_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		EventBus.modal_requested.emit("update", {"return_to": "settings"})
	)
	content_vbox.add_child(_update_btn)

	var ver_str := str(ProjectSettings.get_setting("application/config/version", "0.1.0-dev.7"))
	var ver_lbl := Label.new()
	ver_lbl.text = "ВЕРСИЯ %s  ·  %s" % [ver_str, MobileSdkBridge.get_sdk_status_summary()]
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.add_theme_font_size_override("font_size", 20)
	ver_lbl.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	content_vbox.add_child(ver_lbl)


func _make_icon_badge(kind: VectorIcon.Kind) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(68, 68)
	box.add_theme_stylebox_override("panel", ThemeApplier.make_panel(UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, 16, 2, 10, 10))
	var icon := VectorIcon.new(kind, UiPalette.TEXT_SECONDARY, 2.6)
	icon.custom_minimum_size = Vector2(44, 44)
	box.add_child(icon)
	return box


func _make_slider_row(kind: VectorIcon.Kind, title_text: String, initial_val: int) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_make_icon_badge(kind))

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(210, 0)
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var t := Label.new()
	t.text = title_text
	t.add_theme_font_override("font", FontRegistry.get_bold())
	t.add_theme_font_size_override("font_size", 25)
	col.add_child(t)

	var sub := Label.new()
	sub.text = "%d%%" % initial_val
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	col.add_child(sub)

	var slider := TechSlider.new(initial_val, 0, 100)
	row.add_child(slider)
	return {"row": row, "sub_label": sub, "slider": slider}


func _make_toggle_row(kind: VectorIcon.Kind, title_text: String, initial_on: bool) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_make_icon_badge(kind))

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)

	var t := Label.new()
	t.text = title_text
	t.add_theme_font_override("font", FontRegistry.get_bold())
	t.add_theme_font_size_override("font_size", 25)
	col.add_child(t)

	var sub := Label.new()
	sub.add_theme_font_size_override("font_size", 20)
	col.add_child(sub)

	var toggle := TechToggle.new(initial_on)
	row.add_child(toggle)
	return {"row": row, "sub_label": sub, "toggle": toggle}


func _set_state_caption(lbl: Label, active: bool, on_text: String, off_text: String) -> void:
	lbl.text = on_text if active else off_text
	lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD if active else UiPalette.TEXT_MUTED)


func _on_copy_player_id() -> void:
	AudioHaptics.tap_feedback()
	var pid := str(GameState.profile.get("player_id", ""))
	if not pid.is_empty():
		DisplayServer.clipboard_set(pid)
	_copy_btn.text = "✓ СКОПИРОВАНО"


func _refresh_update_btn() -> void:
	if _update_btn == null:
		return
	if UpdateService.status == UpdateService.Status.UPDATE_AVAILABLE:
		var rver := str(UpdateService.remote_release.get("version", ""))
		_update_btn.text = "⬆ ДОСТУПНО ОБНОВЛЕНИЕ v%s" % rver
		ThemeApplier.apply_button_styles(_update_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 18, 2)
	else:
		_update_btn.text = "⟳ ОБНОВЛЕНИЕ ИГРЫ (GITHUB)"
		ThemeApplier.apply_button_styles(_update_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 18, 2)
