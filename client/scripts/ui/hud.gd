extends Control
## HUD — общая верхняя панель, показываемая во всех меню.
## Содержит заготовку меню аккаунта (левый верхний угол) и значения
## денег, кристаллов и дохода в минуту (правая часть).

const MarketServiceScript = preload("res://scripts/services/market_service.gd")
const DatacenterServiceScript = preload("res://scripts/services/datacenter_service.gd")

var _account_btn: Button
var _money_label: Label
var _crystals_label: Label
var _income_label: Label
var _popup: PopupPanel


func _ready() -> void:
	# Верхняя полоса фиксированной высоты на всю ширину экрана.
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_top = 0
	offset_bottom = 96
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar := HBoxContainer.new()
	bar.name = "Bar"
	bar.add_theme_constant_override("separation", 16)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 8
	bar.offset_bottom = -8
	add_child(bar)

	# Заготовка меню аккаунта в левом верхнем углу.
	_account_btn = Button.new()
	_account_btn.name = "AccountBtn"
	_account_btn.text = "👤 %s" % GameState.profile.nickname
	_account_btn.pressed.connect(_open_account_menu)
	bar.add_child(_account_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	_money_label = Label.new()
	_money_label.name = "MoneyLabel"
	bar.add_child(_money_label)

	_crystals_label = Label.new()
	_crystals_label.name = "CrystalsLabel"
	bar.add_child(_crystals_label)

	_income_label = Label.new()
	_income_label.name = "IncomeLabel"
	bar.add_child(_income_label)

	_popup = _build_account_popup()
	add_child(_popup)

	_refresh()
	EventBus.money_changed.connect(_refresh)
	EventBus.crystals_changed.connect(_refresh)

	# Доход/мин обновляется раз в секунду.
	var timer := Timer.new()
	timer.name = "RefreshTimer"
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_refresh)
	add_child(timer)


func _refresh(_value: int = 0) -> void:
	var p = GameState.profile
	_money_label.text = "💰 %d" % p.money
	_crystals_label.text = "💎 %d" % p.crystals
	_income_label.text = "📈 %+.1f/мин" % _income_per_min(p)


func _income_per_min(profile) -> float:
	var total := MarketServiceScript.total_income_per_min(profile)
	total += float(DatacenterServiceScript.economy_per_min(profile).get("net", 0.0))
	return total


func _build_account_popup() -> PopupPanel:
	var popup := PopupPanel.new()
	popup.name = "AccountPopup"

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	popup.add_child(vbox)

	var title := Label.new()
	title.text = "Меню аккаунта (заготовка)"
	vbox.add_child(title)

	var nick := Label.new()
	nick.text = "Ник: %s" % GameState.profile.nickname
	vbox.add_child(nick)

	var pid := Label.new()
	pid.text = "ID: %s" % GameState.profile.player_id
	vbox.add_child(pid)

	return popup


func _open_account_menu() -> void:
	var pos := _account_btn.global_position + Vector2(0, _account_btn.size.y)
	_popup.popup(Rect2(pos, Vector2(440, 260)))
