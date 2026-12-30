class_name UpdateModal
extends ModalFrame
## Модальное окно обновления игры с GitHub Releases: выбор канала, скачивание в user://updates/, установка и очистка APK.

const CHANNEL_TABS: Array[Dictionary] = [
	{"id": "dev", "label": "КАНАЛ DEV (ПРЕДРЕЛИЗЫ)"},
	{"id": "stable", "label": "КАНАЛ STABLE"},
]

var _tabs: SegmentedTabs
var _cur_ver_card: StatMiniCard
var _rem_ver_card: StatMiniCard
var _status_lbl: Label
var _notes_lbl: Label
var _progress_box: VBoxContainer
var _progress_bar: ProgressBar
var _progress_lbl: Label
var _primary_btn: Button
var _cache_info_lbl: Label
var _cleanup_btn: Button


func _init() -> void:
	super._init("ОБНОВЛЕНИЕ ИГРЫ", "GITHUB RELEASES · АВТОМАТИЧЕСКАЯ ЗАГРУЗКА И ОЧИСТКА APK", false)
	_build_update_ui()


func _ready() -> void:
	EventBus.update_state_changed.connect(func(_snap: Dictionary): refresh_view())
	EventBus.update_download_progress.connect(_on_download_progress)
	refresh_view()
	if UpdateService.status == UpdateService.Status.IDLE:
		UpdateService.check_for_updates()


func refresh_view() -> void:
	var snap := UpdateService.get_state_snapshot()
	var cur_ver := str(snap.get("current_version", "0.1.0-dev.2"))
	var rem: Dictionary = snap.get("remote_release", {})
	var rem_ver := str(rem.get("version", ""))
	var st: int = int(snap.get("status", UpdateService.Status.IDLE))

	_tabs.set_active_index(1 if str(snap.get("channel", "dev")) == "stable" else 0, false)
	_cur_ver_card.set_stat("ТЕКУЩАЯ ВЕРСИЯ", "v" + cur_ver, UiPalette.TEXT_PRIMARY)

	if rem_ver.is_empty():
		_rem_ver_card.set_stat("ВЕРСИЯ НА GITHUB", "—", UiPalette.TEXT_MUTED)
	elif SemVer.is_newer(rem_ver, cur_ver):
		_rem_ver_card.set_stat("ДОСТУПЕН РЕЛИЗ", "v" + rem_ver, UiPalette.ACCENT_EMERALD)
	else:
		_rem_ver_card.set_stat("НА GITHUB", "v" + rem_ver, UiPalette.ACCENT_CYAN)

	_status_lbl.text = str(snap.get("status_message", ""))
	var notes := str(rem.get("release_notes", "")).strip_edges()
	var size_b := int(rem.get("apk_size_bytes", 0))
	var size_line := ("Размер пакета: %.2f МБ\n" % (float(size_b) / 1048576.0)) if size_b > 0 else ""
	_notes_lbl.text = size_line + (notes if not notes.is_empty() else "Пакеты обновляются напрямую из репозитория Artem2010soro/Chip-Tycoon.")

	_progress_box.visible = (st == UpdateService.Status.DOWNLOADING or st == UpdateService.Status.VERIFYING)
	_configure_primary_button(st)

	var cached_b := int(snap.get("cached_installer_bytes", 0))
	if cached_b > 0:
		_cache_info_lbl.text = "Установочный APK в user://updates: %.2f МБ" % (float(cached_b) / 1048576.0)
		_cleanup_btn.disabled = (st == UpdateService.Status.DOWNLOADING)
	else:
		_cache_info_lbl.text = "Системная папка user://updates чиста (0 МБ)"
		_cleanup_btn.disabled = true


func _build_update_ui() -> void:
	var init_idx := 1 if UpdateService.channel == "stable" else 0
	_tabs = SegmentedTabs.new(CHANNEL_TABS, init_idx)
	_tabs.tab_selected.connect(func(tab_id: String, _i: int): UpdateService.set_channel(tab_id))
	content_vbox.add_child(_tabs)

	var ver_row := HBoxContainer.new()
	ver_row.add_theme_constant_override("separation", 16)
	content_vbox.add_child(ver_row)

	_cur_ver_card = StatMiniCard.new("ТЕКУЩАЯ ВЕРСИЯ", "v" + UpdateService.get_current_version(), UiPalette.TEXT_PRIMARY)
	ver_row.add_child(_cur_ver_card)

	_rem_ver_card = StatMiniCard.new("ВЕРСИЯ НА GITHUB", "—", UiPalette.TEXT_MUTED)
	ver_row.add_child(_rem_ver_card)

	var info_panel := TechPanel.new(TechPanel.Tier.CARD, "СТАТУС СИНХРОНИЗАЦИИ", "USER://UPDATES")
	content_vbox.add_child(info_panel)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	_status_lbl.add_theme_font_size_override("font_size", 24)
	_status_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	info_panel.body_vbox.add_child(_status_lbl)

	_progress_box = VBoxContainer.new()
	_progress_box.visible = false
	_progress_box.add_theme_constant_override("separation", 8)
	info_panel.body_vbox.add_child(_progress_box)

	_progress_bar = ProgressBar.new()
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(0, 32)
	_progress_box.add_child(_progress_bar)

	_progress_lbl = Label.new()
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_lbl.add_theme_font_size_override("font_size", 20)
	_progress_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD)
	_progress_box.add_child(_progress_lbl)

	var notes_slot := TechPanel.new(TechPanel.Tier.SLOT, " ИНФОРМАЦИЯ О СБОРКЕ")
	info_panel.body_vbox.add_child(notes_slot)

	_notes_lbl = Label.new()
	_notes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes_lbl.add_theme_font_size_override("font_size", 20)
	_notes_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	notes_slot.body_vbox.add_child(_notes_lbl)

	_primary_btn = Button.new()
	_primary_btn.custom_minimum_size = Vector2(0, 84)
	_primary_btn.add_theme_font_size_override("font_size", 24)
	_primary_btn.pressed.connect(_on_primary_pressed)
	info_panel.body_vbox.add_child(_primary_btn)

	# Блок контроля автоочистки установщика APK
	var clean_panel := TechPanel.new(TechPanel.Tier.CARD_ALT, "АВТООЧИСТКА УСТАНОВЩИКА")
	content_vbox.add_child(clean_panel)

	var clean_row := HBoxContainer.new()
	clean_row.add_theme_constant_override("separation", 14)
	clean_row.alignment = BoxContainer.ALIGNMENT_CENTER
	clean_panel.body_vbox.add_child(clean_row)

	_cache_info_lbl = Label.new()
	_cache_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cache_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cache_info_lbl.add_theme_font_size_override("font_size", 20)
	_cache_info_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	clean_row.add_child(_cache_info_lbl)

	_cleanup_btn = Button.new()
	_cleanup_btn.text = "ОЧИСТИТЬ APK"
	_cleanup_btn.custom_minimum_size = Vector2(220, 64)
	_cleanup_btn.add_theme_font_size_override("font_size", 20)
	ThemeApplier.apply_button_styles(_cleanup_btn, UiPalette.SURFACE_SLOT, UiPalette.BORDER_HOVER, UiPalette.TEXT_SECONDARY, 16, 2)
	_cleanup_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		UpdateService.cleanup_installer_files(true)
		refresh_view()
	)
	clean_row.add_child(_cleanup_btn)


func _configure_primary_button(st: int) -> void:
	_primary_btn.disabled = false
	match st:
		UpdateService.Status.CHECKING, UpdateService.Status.VERIFYING:
			_primary_btn.text = "ПРОВЕРКА..."
			_primary_btn.disabled = true
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, UiPalette.TEXT_MUTED, 18, 2)
		UpdateService.Status.UPDATE_AVAILABLE:
			_primary_btn.text = "⬇  СКАЧАТЬ И УСТАНОВИТЬ ОБНОВЛЕНИЕ"
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 18, 2)
		UpdateService.Status.DOWNLOADING:
			_primary_btn.text = "✕  ОТМЕНИТЬ И УДАЛИТЬ ФАЙЛ"
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.ACCENT_RED_DIM, UiPalette.ACCENT_RED, UiPalette.ACCENT_RED, 18, 2)
		UpdateService.Status.NEED_PERMISSION:
			_primary_btn.text = "⚙  РАЗРЕШИТЬ УСТАНОВКУ APK В ANDROID"
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.ACCENT_AMBER_DIM, UiPalette.ACCENT_AMBER, UiPalette.ACCENT_AMBER, 18, 2)
		UpdateService.Status.READY_TO_INSTALL, UpdateService.Status.INSTALLING:
			_primary_btn.text = "📲  УСТАНОВИТЬ ЗАГРУЖЕННЫЙ APK"
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 18, 2)
		_:
			_primary_btn.text = "⟳  ПРОВЕРИТЬ ОБНОВЛЕНИЯ НА GITHUB"
			ThemeApplier.apply_button_styles(_primary_btn, UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, UiPalette.ACCENT_CYAN, 18, 2)


func _on_primary_pressed() -> void:
	AudioHaptics.tap_feedback()
	match UpdateService.status:
		UpdateService.Status.UPDATE_AVAILABLE:
			UpdateService.start_download_and_install()
		UpdateService.Status.DOWNLOADING:
			UpdateService.cancel_download()
		UpdateService.Status.NEED_PERMISSION:
			UpdateService.open_android_install_permission()
		UpdateService.Status.READY_TO_INSTALL, UpdateService.Status.INSTALLING:
			UpdateService.install_downloaded_update()
		_:
			UpdateService.check_for_updates()


func _on_download_progress(dl_bytes: int, tot_bytes: int, pct: float) -> void:
	_progress_box.visible = true
	_progress_bar.value = pct
	if tot_bytes > 0:
		_progress_lbl.text = "%.1f / %.1f МБ (%.0f%%)" % [
			float(dl_bytes) / 1048576.0,
			float(tot_bytes) / 1048576.0,
			pct,
		]
	else:
		_progress_lbl.text = "%.1f МБ загружено" % (float(dl_bytes) / 1048576.0)
