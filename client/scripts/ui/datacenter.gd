extends Control
## Дата-центр (M4): схематичные серверные стойки с установленными чипами,
## лимиты энергосети/охлаждения, системный троттлинг и распределение мощности.
##
## Лэйаут (мобильный, крупный):
##   * верхний HUD — общий,
##   * сводка сверху,
##   * схематичные стойки слева направо,
##   * 4 нижние кнопки действий: распределение мощности / добавить чип /
##     прокачать энергосеть / прокачать охлаждение,
##   * нижняя навигация по разделам.

const DatacenterServiceScript = preload("res://scripts/services/datacenter_service.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")
const HudScript = preload("res://scripts/ui/hud.gd")
const NavBarScript = preload("res://scripts/ui/nav_bar.gd")

# Режимы нижних кнопок-действий
const MODE_ALLOC := 0
const MODE_ADD_CHIP := 1
const MODE_POWER := 2
const MODE_COOLING := 3

var _rack_view: HBoxContainer
var _summary_label: Label
var _throttle_label: Label
var _status_label: Label
var _action_panel: PanelContainer

# Панели действий (все создаются лениво и переключаются видимостью)
var _alloc_panel: VBoxContainer
var _add_chip_panel: VBoxContainer
var _power_panel: VBoxContainer
var _cooling_panel: VBoxContainer

# Ноды распределения мощности
var _farm_slider: HSlider
var _defense_slider: HSlider
var _attack_slider: HSlider
var _farm_label: Label
var _defense_label: Label
var _attack_label: Label
var _allocation_summary: Label

# Добавление чипа
var _install_option: OptionButton
var _install_btn: Button

# Прокачка инфраструктуры
var _power_label: Label
var _power_upgrade_btn: Button
var _cooling_label: Label
var _cooling_upgrade_btn: Button

# Предыдущие значения распределения
var _prev_allocation_farm: int = -1
var _prev_allocation_defense: int = -1
var _prev_allocation_attack: int = -1
var _updating_sliders: bool = false


func _ready() -> void:
	DatacenterServiceScript.load_config()
	ChipValidatorScript.load_module_db()
	add_child(HudScript.new())
	_build_layout()
	add_child(NavBarScript.new())
	_show_mode(MODE_ALLOC)
	_refresh()


func _build_layout() -> void:
	var margin := MarginContainer.new()
	margin.name = "MarginContainer"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 120)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 150)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# --- Верхняя панель: назад + заголовок ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vbox.add_child(top)

	var back_btn := Button.new()
	back_btn.text = "←  Назад"
	back_btn.pressed.connect(SceneManager.back)
	top.add_child(back_btn)

	var title := Label.new()
	title.text = "🏭  Дата-центр"
	title.add_theme_font_size_override("font_size", 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)

	# --- Сводка ---
	_summary_label = Label.new()
	_summary_label.text = "⚡ Мощность: 0.0  |  Стойки: 0/0"
	vbox.add_child(_summary_label)

	_throttle_label = Label.new()
	_throttle_label.text = "✅ В норме"
	vbox.add_child(_throttle_label)

	# --- Схематичные стойки ---
	var rack_panel := PanelContainer.new()
	rack_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(rack_panel)

	var rack_vbox := VBoxContainer.new()
	rack_vbox.add_theme_constant_override("separation", 8)
	rack_panel.add_child(rack_vbox)

	var rack_title := Label.new()
	rack_title.text = "🖥️  Стойки дата-центра"
	rack_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rack_vbox.add_child(rack_title)

	_rack_view = HBoxContainer.new()
	_rack_view.name = "RackView"
	_rack_view.alignment = BoxContainer.ALIGNMENT_CENTER
	_rack_view.add_theme_constant_override("separation", 12)
	rack_vbox.add_child(_rack_view)

	# --- 4 нижние кнопки действий ---
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	vbox.add_child(actions)

	actions.add_child(_make_action_button("⚖️", "Распределение\nмощности", MODE_ALLOC))
	actions.add_child(_make_action_button("➕", "Добавить\nчип", MODE_ADD_CHIP))
	actions.add_child(_make_action_button("🔌", "Прокачать\nэнергосеть", MODE_POWER))
	actions.add_child(_make_action_button("❄️", "Прокачать\nохлаждение", MODE_COOLING))

	# --- Панель активного действия ---
	_action_panel = PanelContainer.new()
	_action_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_action_panel)

	# --- Статус ---
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)


func _make_action_button(icon: String, label_text: String, mode: int) -> Button:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 120)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	btn.add_child(v)

	var ic := Label.new()
	ic.text = icon
	ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ic.add_theme_font_size_override("font_size", 44)
	v.add_child(ic)

	var lb := Label.new()
	lb.text = label_text
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lb.add_theme_font_size_override("font_size", 18)
	v.add_child(lb)

	btn.pressed.connect(_show_mode.bind(mode))
	return btn


func _build_alloc_panel() -> VBoxContainer:
	_alloc_panel = VBoxContainer.new()
	_alloc_panel.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "⚖️  Распределение мощности"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_alloc_panel.add_child(title)

	_farm_label = Label.new()
	_farm_label.text = "🌾 Фарм: 50%"
	_alloc_panel.add_child(_farm_label)
	_farm_slider = HSlider.new()
	_farm_slider.max_value = 100.0
	_farm_slider.step = 1.0
	_farm_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_farm_slider.value_changed.connect(_on_farm_slider_changed)
	_alloc_panel.add_child(_farm_slider)

	_defense_label = Label.new()
	_defense_label.text = "🛡️ Защита: 30%"
	_alloc_panel.add_child(_defense_label)
	_defense_slider = HSlider.new()
	_defense_slider.max_value = 100.0
	_defense_slider.step = 1.0
	_defense_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defense_slider.value_changed.connect(_on_defense_slider_changed)
	_alloc_panel.add_child(_defense_slider)

	_attack_label = Label.new()
	_attack_label.text = "⚔️ Атака: 20%"
	_alloc_panel.add_child(_attack_label)
	_attack_slider = HSlider.new()
	_attack_slider.max_value = 100.0
	_attack_slider.step = 1.0
	_attack_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attack_slider.value_changed.connect(_on_attack_slider_changed)
	_alloc_panel.add_child(_attack_slider)

	_allocation_summary = Label.new()
	_allocation_summary.text = "Сумма: 100%"
	_alloc_panel.add_child(_allocation_summary)

	var apply_btn := Button.new()
	apply_btn.text = "⚖️ Применить распределение"
	apply_btn.pressed.connect(_on_apply_allocation)
	_alloc_panel.add_child(apply_btn)

	return _alloc_panel


func _build_add_chip_panel() -> VBoxContainer:
	_add_chip_panel = VBoxContainer.new()
	_add_chip_panel.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "➕  Добавить чип в стойку"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_add_chip_panel.add_child(title)

	var hint := Label.new()
	hint.text = "Выберите сохранённый чертёж:"
	_add_chip_panel.add_child(hint)

	_install_option = OptionButton.new()
	_add_chip_panel.add_child(_install_option)

	_install_btn = Button.new()
	_install_btn.text = "🏭 Установить"
	_install_btn.pressed.connect(_on_install)
	_add_chip_panel.add_child(_install_btn)

	return _add_chip_panel


func _build_power_panel() -> VBoxContainer:
	_power_panel = VBoxContainer.new()
	_power_panel.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "🔌  Энергосеть"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_power_panel.add_child(title)

	# Схематичный рисунок энергосети
	var schematic := PanelContainer.new()
	schematic.custom_minimum_size = Vector2(0, 140)
	var s_v := VBoxContainer.new()
	s_v.alignment = BoxContainer.ALIGNMENT_CENTER
	schematic.add_child(s_v)
	var icon := Label.new()
	icon.text = "🔌"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 90)
	s_v.add_child(icon)
	_power_panel.add_child(schematic)

	# Значения под схематичным рисунком
	_power_label = Label.new()
	_power_label.text = "Энергосеть: 50.0/50.0 Вт (ур. 0)"
	_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_power_panel.add_child(_power_label)

	_power_upgrade_btn = Button.new()
	_power_upgrade_btn.text = "🔌 +25 Вт — 250"
	_power_upgrade_btn.pressed.connect(_on_upgrade_power)
	_power_panel.add_child(_power_upgrade_btn)

	return _power_panel


func _build_cooling_panel() -> VBoxContainer:
	_cooling_panel = VBoxContainer.new()
	_cooling_panel.add_theme_constant_override("separation", 8)

	var title := Label.new()
	title.text = "❄️  Охлаждение"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	_cooling_panel.add_child(title)

	# Схематичный рисунок охлаждения
	var schematic := PanelContainer.new()
	schematic.custom_minimum_size = Vector2(0, 140)
	var s_v := VBoxContainer.new()
	s_v.alignment = BoxContainer.ALIGNMENT_CENTER
	schematic.add_child(s_v)
	var icon := Label.new()
	icon.text = "❄️"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 90)
	s_v.add_child(icon)
	_cooling_panel.add_child(schematic)

	# Значения под схематичным рисунком
	_cooling_label = Label.new()
	_cooling_label.text = "Охлаждение: 60.0 Вт (ур. 0)"
	_cooling_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cooling_panel.add_child(_cooling_label)

	_cooling_upgrade_btn = Button.new()
	_cooling_upgrade_btn.text = "❄️ +25 Вт — 200"
	_cooling_upgrade_btn.pressed.connect(_on_upgrade_cooling)
	_cooling_panel.add_child(_cooling_upgrade_btn)

	return _cooling_panel


## Переключает видимую панель действия, лениво создавая нужную.
func _show_mode(mode: int) -> void:
	if _alloc_panel == null:
		_build_alloc_panel()
	if _add_chip_panel == null:
		_build_add_chip_panel()
	if _power_panel == null:
		_build_power_panel()
	if _cooling_panel == null:
		_build_cooling_panel()

	for panel in [_alloc_panel, _add_chip_panel, _power_panel, _cooling_panel]:
		if panel.get_parent() == null:
			_action_panel.add_child(panel)
		panel.visible = false

	match mode:
		MODE_ADD_CHIP:
			_add_chip_panel.visible = true
		MODE_POWER:
			_power_panel.visible = true
		MODE_COOLING:
			_cooling_panel.visible = true
		_:
			_alloc_panel.visible = true

	_refresh()


func _refresh() -> void:
	var profile: PlayerProfile = GameState.profile

	var t := DatacenterServiceScript.system_throttle(profile)
	var used: int = profile.installed_chips.size()
	_summary_label.text = (
		"⚡ Мощность: %.1f  |  Стойки: %d/%d" % [float(t["total_power"]), used, profile.rack_slots]
	)

	var throttle_text := "✅ В норме"
	if bool(t["power_over"]) and bool(t["cooling_over"]):
		throttle_text = "⚠️ Троттлинг: питание и охлаждение"
	elif bool(t["power_over"]):
		throttle_text = "⚠️ Троттлинг: нехватка питания"
	elif bool(t["cooling_over"]):
		throttle_text = "⚠️ Троттлинг: перегрев зала"
	if float(t["throttle_ratio"]) < 1.0:
		throttle_text += " (×%.2f)" % float(t["throttle_ratio"])
	_throttle_label.text = throttle_text

	_build_rack_view(profile)
	_refresh_alloc(profile)
	_refresh_power(profile)
	_refresh_cooling(profile)
	_refresh_install(profile)


## Схематичные серверные стойки слева направо (как на примере с чипом).
func _build_rack_view(profile: PlayerProfile) -> void:
	for child in _rack_view.get_children():
		_rack_view.remove_child(child)
		child.queue_free()

	for slot in profile.rack_slots:
		var chip_id = profile.installed_chips.get(slot, null)
		var rack := PanelContainer.new()
		rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rack.custom_minimum_size = Vector2(150, 0)

		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		rack.add_child(v)

		var header := Label.new()
		header.text = "СТОЙКА %d" % (slot + 1)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(header)

		# Схематичные серверные юниты (4 ряда).
		var unit_names := ["CPU", "GPU", "MEM", "ACC"]
		for i in 4:
			var unit := PanelContainer.new()
			unit.custom_minimum_size = Vector2(0, 34)
			var ul := Label.new()
			ul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ul.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if chip_id == null:
				ul.text = "—"
			else:
				ul.text = unit_names[i]
			unit.add_child(ul)
			v.add_child(unit)

		var name_label := Label.new()
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if chip_id == null:
			name_label.text = "пусто"
		else:
			var bp = profile.saved_blueprints.get(chip_id, null)
			if bp != null and not bp.chip_name.is_empty():
				name_label.text = "%s\n[%s]" % [bp.chip_name, bp.chip_type]
			else:
				name_label.text = "[%s]" % str(bp.chip_type if bp != null else "?")
		v.add_child(name_label)

		_rack_view.add_child(rack)


func _refresh_alloc(profile: PlayerProfile) -> void:
	if _farm_slider == null:
		return
	_updating_sliders = true
	_farm_slider.value = profile.allocation_farm
	_defense_slider.value = profile.allocation_defense
	_attack_slider.value = profile.allocation_attack
	_updating_sliders = false

	_farm_label.text = "🌾 Фарм: %d%%" % profile.allocation_farm
	_defense_label.text = "🛡️ Защита: %d%%" % profile.allocation_defense
	_attack_label.text = "⚔️ Атака: %d%%" % profile.allocation_attack
	_allocation_summary.text = "Сумма: %d%%" % (
		profile.allocation_farm + profile.allocation_defense + profile.allocation_attack
	)

	_prev_allocation_farm = profile.allocation_farm
	_prev_allocation_defense = profile.allocation_defense
	_prev_allocation_attack = profile.allocation_attack


func _refresh_power(profile: PlayerProfile) -> void:
	if _power_label == null:
		return
	_power_label.text = "Энергосеть: %.1f/%.1f Вт (ур. %d)" % [
		profile.power_limit, profile.power_limit, profile.power_level
	]
	_power_upgrade_btn.text = "🔌 +%.0f Вт — %d" % [
		float(DatacenterServiceScript.cfg("power_upgrade_step", 25.0)),
		DatacenterServiceScript.power_upgrade_cost(profile)
	]
	_power_upgrade_btn.disabled = profile.money < DatacenterServiceScript.power_upgrade_cost(profile)


func _refresh_cooling(profile: PlayerProfile) -> void:
	if _cooling_label == null:
		return
	_cooling_label.text = "Охлаждение: %.1f Вт (ур. %d)" % [profile.cooling_limit, profile.cooling_level]
	_cooling_upgrade_btn.text = "❄️ +%.0f Вт — %d" % [
		float(DatacenterServiceScript.cfg("cooling_upgrade_step", 25.0)),
		DatacenterServiceScript.cooling_upgrade_cost(profile)
	]
	_cooling_upgrade_btn.disabled = profile.money < DatacenterServiceScript.cooling_upgrade_cost(profile)


func _refresh_install(profile: PlayerProfile) -> void:
	if _install_option == null:
		return
	_install_option.clear()
	var free_slots: int = profile.rack_slots - profile.installed_chips.size()

	for id in profile.saved_blueprints:
		if _is_installed(profile, id):
			continue
		var bp = profile.saved_blueprints[id]
		var results := ChipValidatorScript.recalculate(bp)
		var name := id
		if not bp.chip_name.is_empty():
			name = "%s [%s]" % [bp.chip_name, bp.chip_type]
		var label := "%s — %.1f" % [name, float(results.get("effective_power", 0.0))]
		_install_option.add_item(label)
		_install_option.set_item_metadata(_install_option.item_count - 1, id)

	_install_option.disabled = _install_option.item_count == 0 or free_slots <= 0
	_install_btn.disabled = _install_option.disabled


# --- Взаимозависимые ползунки ---

func _on_farm_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true
	var new_farm := int(value)
	var defense := int(_defense_slider.value)
	var attack := int(_attack_slider.value)
	var remaining := maxi(0, 100 - new_farm)
	if defense + attack > 0:
		var ratio := float(defense) / float(defense + attack)
		var new_defense := int(round(remaining * ratio))
		_defense_slider.value = new_defense
		_attack_slider.value = remaining - new_defense
	else:
		_defense_slider.value = remaining
		_attack_slider.value = 0
	_updating_sliders = false
	_update_alloc_labels()


func _on_defense_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true
	var new_defense := int(value)
	var farm := int(_farm_slider.value)
	var attack := int(_attack_slider.value)
	var remaining := maxi(0, 100 - new_defense)
	if farm + attack > 0:
		var ratio := float(farm) / float(farm + attack)
		var new_farm := int(round(remaining * ratio))
		_farm_slider.value = new_farm
		_attack_slider.value = remaining - new_farm
	else:
		_farm_slider.value = remaining
		_attack_slider.value = 0
	_updating_sliders = false
	_update_alloc_labels()


func _on_attack_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true
	var new_attack := int(value)
	var farm := int(_farm_slider.value)
	var defense := int(_defense_slider.value)
	var remaining := maxi(0, 100 - new_attack)
	if farm + defense > 0:
		var ratio := float(farm) / float(farm + defense)
		var new_farm := int(round(remaining * ratio))
		_farm_slider.value = new_farm
		_defense_slider.value = remaining - new_farm
	else:
		_farm_slider.value = remaining
		_defense_slider.value = 0
	_updating_sliders = false
	_update_alloc_labels()


func _update_alloc_labels() -> void:
	_farm_label.text = "🌾 Фарм: %d%%" % int(_farm_slider.value)
	_defense_label.text = "🛡️ Защита: %d%%" % int(_defense_slider.value)
	_attack_label.text = "⚔️ Атака: %d%%" % int(_attack_slider.value)
	_allocation_summary.text = "Сумма: %d%%" % (
		int(_farm_slider.value) + int(_defense_slider.value) + int(_attack_slider.value)
	)


# --- Действия ---

func _is_installed(profile: PlayerProfile, blueprint_id: String) -> bool:
	for slot in profile.installed_chips:
		if str(profile.installed_chips[slot]) == blueprint_id:
			return true
	return false


func _find_free_rack_slot(profile: PlayerProfile) -> int:
	for i in profile.rack_slots:
		if not profile.installed_chips.has(i):
			return i
	return -1


func _on_install() -> void:
	var profile = GameState.profile
	var idx := _install_option.selected
	if idx < 0:
		return
	var blueprint_id: String = str(_install_option.get_item_metadata(idx))
	var slot := _find_free_rack_slot(profile)
	if slot < 0:
		_set_status("Нет свободных стоек")
		return
	profile.installed_chips[slot] = blueprint_id
	Backend.install_chip(blueprint_id, Backend.new_request_id())
	EventBus.chip_installed.emit(blueprint_id)
	EventBus.datacenter_updated.emit()
	_set_status("🏭 Установлено в стойку %d" % (slot + 1))
	_refresh()


func _on_upgrade_power() -> void:
	var res := Backend.upgrade_power(Backend.new_request_id())
	_set_status("🔌 Энергосеть улучшена" if res.get("ok", false) else "Недостаточно денег")
	_refresh()


func _on_upgrade_cooling() -> void:
	var res := Backend.upgrade_cooling(Backend.new_request_id())
	_set_status("❄️ Охлаждение улучшено" if res.get("ok", false) else "Недостаточно денег")
	_refresh()


func _on_apply_allocation() -> void:
	var farm: int = int(_farm_slider.value)
	var defense: int = int(_defense_slider.value)
	var attack: int = int(_attack_slider.value)

	if farm == _prev_allocation_farm and defense == _prev_allocation_defense and attack == _prev_allocation_attack:
		_set_status("⚖️ Распределение не изменилось")
		return

	var res := Backend.set_allocation(farm, defense, attack, Backend.new_request_id())
	if res.get("ok", false):
		_set_status("⚖️ Распределение обновлено")
		_prev_allocation_farm = farm
		_prev_allocation_defense = defense
		_prev_allocation_attack = attack
	elif res.get("error", "") == "cooldown":
		_set_status("⏳ Кулдаун: %d сек" % int(res.get("remaining", 0)))
	else:
		_set_status("Некорректное распределение")
	_refresh()


func _set_status(msg: String) -> void:
	_status_label.text = msg
