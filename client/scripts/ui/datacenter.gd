extends Control
## Дата-центр (M4): стойки со слотами, установка сохранённых чертежей,
## лимиты энергосети/охлаждения, системный троттлинг, боттлнек GPU/TPU
## от CPU и контроллеров памяти, распределение мощности и экономика.
##
## Лэйаут: верхний HUD — общий, сводка — сверху, миниатюры стоек — по центру,
## прокачка энергосети/охлаждения — внизу экрана.
##
## Распределение мощности: три взаимозависимых ползунка HSlicer.
## Сумма всегда = 100. При изменении одного, остальные пересчитываются
## пропорционально. Кнопка "Применить" проверяет, изменились ли значения.

const DatacenterServiceScript = preload("res://scripts/services/datacenter_service.gd")
const ChipValidatorScript = preload("res://scripts/services/chip_validator.gd")
const HudScript = preload("res://scripts/ui/hud.gd")

# Предыдущие значения распределения (для проверки изменений)
var _prev_allocation_farm: int = -1
var _prev_allocation_defense: int = -1
var _prev_allocation_attack: int = -1

# Флаг для подавления рекурсии при обновлении ползунков
var _updating_sliders: bool = false


func _ready() -> void:
	DatacenterServiceScript.load_config()
	ChipValidatorScript.load_module_db()
	add_child(HudScript.new())
	$MarginContainer/VBox/TopBar/BackBtn.pressed.connect(SceneManager.back)
	$MarginContainer/VBox/InfraVBox/PowerUpgradeBtn.pressed.connect(_on_upgrade_power)
	$MarginContainer/VBox/InfraVBox/CoolingUpgradeBtn.pressed.connect(_on_upgrade_cooling)
	$MarginContainer/VBox/InstallBtn.pressed.connect(_on_install)
	$MarginContainer/VBox/AllocationVBox/ApplyBtn.pressed.connect(_on_apply_allocation)

	# Подключаем сигналы ползунков
	$MarginContainer/VBox/AllocationVBox/FarmSlider.value_changed.connect(_on_farm_slider_changed)
	$MarginContainer/VBox/AllocationVBox/DefenseSlider.value_changed.connect(_on_defense_slider_changed)
	$MarginContainer/VBox/AllocationVBox/AttackSlider.value_changed.connect(_on_attack_slider_changed)

	_refresh()


func _refresh() -> void:
	var profile: PlayerProfile = GameState.profile

	var t := DatacenterServiceScript.system_throttle(profile)
	var econ := DatacenterServiceScript.economy_per_min(profile)
	var s: Dictionary = t["summary"]

	var used: int = profile.installed_chips.size()
	$MarginContainer/VBox/SummaryLabel.text = (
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
	$MarginContainer/VBox/ThrottleLabel.text = throttle_text

	var bottleneck_text := "—"
	if float(s["accel_raw_power"]) > 0.0:
		var ratio := 0.0
		if float(s["accel_raw_power"]) > 0.0:
			ratio = float(s["accel_power"]) / float(s["accel_raw_power"])
		bottleneck_text = "GPU/TPU ×%.2f от CPU/MК" % ratio
	$MarginContainer/VBox/BottleneckLabel.text = "🔗 Боттлнек: %s" % bottleneck_text

	var saving := " (энергосбережение)" if bool(econ["power_saving"]) else ""
	$MarginContainer/VBox/EconomyLabel.text = (
		"💰 Валовый: +%.1f/мин\n⚡ Электричество: -%.1f/мин\n📈 Чистая: %+.1f/мин%s" % [
			float(econ["farm_income"]), float(econ["electricity"]), float(econ["net"]), saving
		]
	)

	_refresh_infrastructure(profile)
	_build_rack_mini_panels(profile)
	_build_rack_panels(profile)
	_refresh_install_option(profile)
	_refresh_allocation(profile)


func _refresh_infrastructure(profile: PlayerProfile) -> void:
	$MarginContainer/VBox/InfraVBox/PowerLabel.text = (
		"🔌 Энергосеть: %.1f/%.1f Вт (ур. %d)" % [
			profile.power_limit, profile.power_limit, profile.power_level
		]
	)
	$MarginContainer/VBox/InfraVBox/CoolingLabel.text = (
		"❄️ Охлаждение: %.1f Вт (ур. %d)" % [profile.cooling_limit, profile.cooling_level]
	)
	$MarginContainer/VBox/InfraVBox/PowerUpgradeBtn.text = (
		"🔌 +%.0f Вт — %d" % [
			float(DatacenterServiceScript.cfg("power_upgrade_step", 25.0)),
			DatacenterServiceScript.power_upgrade_cost(profile)
		]
	)
	$MarginContainer/VBox/InfraVBox/CoolingUpgradeBtn.text = (
		"❄️ +%.0f Вт — %d" % [
			float(DatacenterServiceScript.cfg("cooling_upgrade_step", 25.0)),
			DatacenterServiceScript.cooling_upgrade_cost(profile)
		]
	)
	var affordable_power := profile.money >= DatacenterServiceScript.power_upgrade_cost(profile)
	var affordable_cooling := profile.money >= DatacenterServiceScript.cooling_upgrade_cost(profile)
	$MarginContainer/VBox/InfraVBox/PowerUpgradeBtn.disabled = not affordable_power
	$MarginContainer/VBox/InfraVBox/CoolingUpgradeBtn.disabled = not affordable_cooling


## Миниатюры стоек по центру экрана: визуальные серверные блоки с именем чипа.
func _build_rack_mini_panels(profile: PlayerProfile) -> void:
	var grid: GridContainer = $MarginContainer/VBox/RackMiniPanel/RackMiniVBox/RackMiniGrid
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	for slot in profile.rack_slots:
		var chip_id = profile.installed_chips.get(slot, null)
		var panel := PanelContainer.new()
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		panel.add_child(vbox)

		var header := Label.new()
		header.text = "СТОЙКА %d" % (slot + 1)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(header)

		# Миниатюра серверов в стойке.
		var servers := VBoxContainer.new()
		servers.add_theme_constant_override("separation", 2)
		vbox.add_child(servers)
		for row in 4:
			var unit := Panel.new()
			unit.custom_minimum_size = Vector2(0, 16)
			servers.add_child(unit)

		var name_label := Label.new()
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if chip_id == null:
			name_label.text = "— пусто —"
		else:
			var bp = profile.saved_blueprints.get(chip_id, null)
			if bp != null and not bp.chip_name.is_empty():
				name_label.text = "%s\n[%s]" % [bp.chip_name, bp.chip_type]
			else:
				name_label.text = "[%s]" % str(bp.chip_type if bp != null else "?")
		vbox.add_child(name_label)

		grid.add_child(panel)


func _build_rack_panels(profile: PlayerProfile) -> void:
	var vbox: VBoxContainer = $MarginContainer/VBox/RacksScroll/RacksVBox
	for child in vbox.get_children():
		vbox.remove_child(child)
		child.queue_free()
	for slot in profile.rack_slots:
		vbox.add_child(_make_rack_panel(slot, profile))


func _make_rack_panel(slot: int, profile: PlayerProfile) -> PanelContainer:
	var panel := PanelContainer.new()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var chip_id = profile.installed_chips.get(slot, null)
	if chip_id == null:
		var free_label := Label.new()
		free_label.text = "Стойка %d: пусто" % (slot + 1)
		free_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(free_label)
		return panel

	var bp = profile.saved_blueprints.get(chip_id, null)
	var power := 0.0
	var watt := 0.0
	var chip_type := "?"
	var chip_name := str(chip_id)
	if bp != null:
		var results := ChipValidatorScript.recalculate(bp)
		power = float(results.get("effective_power", 0.0))
		watt = float(results.get("watt", 0.0))
		chip_type = str(bp.chip_type)
		if not bp.chip_name.is_empty():
			chip_name = bp.chip_name

	var label := Label.new()
	label.text = "Стойка %d: %s [%s]\nМощность %.1f | %.1f Вт" % [slot + 1, chip_name, chip_type, power, watt]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(label)

	var remove_btn := Button.new()
	remove_btn.text = "Извлечь"
	remove_btn.pressed.connect(_on_remove.bind(slot))
	hbox.add_child(remove_btn)

	return panel


func _refresh_install_option(profile: PlayerProfile) -> void:
	var option: OptionButton = $MarginContainer/VBox/InstallOption
	option.clear()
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
		option.add_item(label)
		option.set_item_metadata(option.item_count - 1, id)

	var has_blueprints := profile.saved_blueprints.size() > 0
	$MarginContainer/VBox/InstallLabel.text = (
		"Установить сохранённый чертёж в стойку:" if has_blueprints
		else "Нет сохранённых чертежей — создайте чип в Конструкторе."
	)
	option.disabled = option.item_count == 0 or free_slots <= 0
	$MarginContainer/VBox/InstallBtn.disabled = option.disabled


func _refresh_allocation(profile: PlayerProfile) -> void:
	# Обновляем ползунки из профиля без вызова сигналов изменения
	_updating_sliders = true
	$MarginContainer/VBox/AllocationVBox/FarmSlider.value = profile.allocation_farm
	$MarginContainer/VBox/AllocationVBox/DefenseSlider.value = profile.allocation_defense
	$MarginContainer/VBox/AllocationVBox/AttackSlider.value = profile.allocation_attack
	_updating_sliders = false

	# Обновляем текстовые метки ползунков
	$MarginContainer/VBox/AllocationVBox/FarmLabel.text = "🌾 Фарм: %d%%" % profile.allocation_farm
	$MarginContainer/VBox/AllocationVBox/DefenseLabel.text = "🛡️ Защита: %d%%" % profile.allocation_defense
	$MarginContainer/VBox/AllocationVBox/AttackLabel.text = "⚔️ Атака: %d%%" % profile.allocation_attack

	# Обновляем сумму
	var total := profile.allocation_farm + profile.allocation_defense + profile.allocation_attack
	$MarginContainer/VBox/AllocationVBox/AllocationSummary.text = (
		"Сумма: %d%% (должно быть 100%%)" % total
	)

	# Запоминаем для проверки изменений
	_prev_allocation_farm = profile.allocation_farm
	_prev_allocation_defense = profile.allocation_defense
	_prev_allocation_attack = profile.allocation_attack


# --- Взаимозависимые ползунки ---

func _on_farm_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true

	var new_farm := int(value)
	var defense := int($MarginContainer/VBox/AllocationVBox/DefenseSlider.value)
	var attack := int($MarginContainer/VBox/AllocationVBox/AttackSlider.value)

	var remaining := 100 - new_farm
	if remaining < 0:
		remaining = 0

	if defense + attack > 0:
		var ratio := float(defense) / float(defense + attack)
		var new_defense := int(round(remaining * ratio))
		var new_attack := remaining - new_defense
		$MarginContainer/VBox/AllocationVBox/DefenseSlider.value = new_defense
		$MarginContainer/VBox/AllocationVBox/AttackSlider.value = new_attack
	else:
		$MarginContainer/VBox/AllocationVBox/DefenseSlider.value = remaining
		$MarginContainer/VBox/AllocationVBox/AttackSlider.value = 0

	_updating_sliders = false
	_update_allocation_labels()


func _on_defense_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true

	var new_defense := int(value)
	var farm := int($MarginContainer/VBox/AllocationVBox/FarmSlider.value)
	var attack := int($MarginContainer/VBox/AllocationVBox/AttackSlider.value)

	var remaining := 100 - new_defense
	if remaining < 0:
		remaining = 0

	if farm + attack > 0:
		var ratio := float(farm) / float(farm + attack)
		var new_farm := int(round(remaining * ratio))
		var new_attack := remaining - new_farm
		$MarginContainer/VBox/AllocationVBox/FarmSlider.value = new_farm
		$MarginContainer/VBox/AllocationVBox/AttackSlider.value = new_attack
	else:
		$MarginContainer/VBox/AllocationVBox/FarmSlider.value = remaining
		$MarginContainer/VBox/AllocationVBox/AttackSlider.value = 0

	_updating_sliders = false
	_update_allocation_labels()


func _on_attack_slider_changed(value: float) -> void:
	if _updating_sliders:
		return
	_updating_sliders = true

	var new_attack := int(value)
	var farm := int($MarginContainer/VBox/AllocationVBox/FarmSlider.value)
	var defense := int($MarginContainer/VBox/AllocationVBox/DefenseSlider.value)

	var remaining := 100 - new_attack
	if remaining < 0:
		remaining = 0

	if farm + defense > 0:
		var ratio := float(farm) / float(farm + defense)
		var new_farm := int(round(remaining * ratio))
		var new_defense := remaining - new_farm
		$MarginContainer/VBox/AllocationVBox/FarmSlider.value = new_farm
		$MarginContainer/VBox/AllocationVBox/DefenseSlider.value = new_defense
	else:
		$MarginContainer/VBox/AllocationVBox/FarmSlider.value = remaining
		$MarginContainer/VBox/AllocationVBox/DefenseSlider.value = 0

	_updating_sliders = false
	_update_allocation_labels()


func _update_allocation_labels() -> void:
	$MarginContainer/VBox/AllocationVBox/FarmLabel.text = "🌾 Фарм: %d%%" % int($MarginContainer/VBox/AllocationVBox/FarmSlider.value)
	$MarginContainer/VBox/AllocationVBox/DefenseLabel.text = "🛡️ Защита: %d%%" % int($MarginContainer/VBox/AllocationVBox/DefenseSlider.value)
	$MarginContainer/VBox/AllocationVBox/AttackLabel.text = "⚔️ Атака: %d%%" % int($MarginContainer/VBox/AllocationVBox/AttackSlider.value)
	var total := int($MarginContainer/VBox/AllocationVBox/FarmSlider.value) + int($MarginContainer/VBox/AllocationVBox/DefenseSlider.value) + int($MarginContainer/VBox/AllocationVBox/AttackSlider.value)
	$MarginContainer/VBox/AllocationVBox/AllocationSummary.text = "Сумма: %d%%" % total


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
	var option: OptionButton = $MarginContainer/VBox/InstallOption
	var idx := option.selected
	if idx < 0:
		return
	var blueprint_id: String = str(option.get_item_metadata(idx))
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


func _on_remove(slot: int) -> void:
	var profile = GameState.profile
	if profile.installed_chips.has(slot):
		profile.installed_chips.erase(slot)
	EventBus.datacenter_updated.emit()
	_set_status("🗑️ Чип извлечён из стойки")
	_refresh()


func _on_upgrade_power() -> void:
	var res := Backend.upgrade_power(Backend.new_request_id())
	if res.get("ok", false):
		_set_status("🔌 Энергосеть улучшена")
	else:
		_set_status("Недостаточно денег")
	_refresh()


func _on_upgrade_cooling() -> void:
	var res := Backend.upgrade_cooling(Backend.new_request_id())
	if res.get("ok", false):
		_set_status("❄️ Охлаждение улучшено")
	else:
		_set_status("Недостаточно денег")
	_refresh()


func _on_apply_allocation() -> void:
	var farm: int = int($MarginContainer/VBox/AllocationVBox/FarmSlider.value)
	var defense: int = int($MarginContainer/VBox/AllocationVBox/DefenseSlider.value)
	var attack: int = int($MarginContainer/VBox/AllocationVBox/AttackSlider.value)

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
		var remaining: int = int(res.get("remaining", 0))
		_set_status("⏳ Кулдаун: %d сек" % remaining)
	else:
		_set_status("Некорректное распределение")
	_refresh()


func _set_status(msg: String) -> void:
	$MarginContainer/VBox/StatusLabel.text = msg
