class_name ShopQuestsModal
extends ModalFrame
## Модальное окно Магазина и Заданий: пакеты кристаллов/валюты, бусты, скины чипов/стоек и ежедневные задания.

var _tabs: SegmentedTabs
var _list_vbox: VBoxContainer
var _active_section: String = "offers"


func _init(initial_section: String = "offers") -> void:
	_active_section = initial_section
	super._init("МАГАЗИН И ЗАДАНИЯ", "ВАЛЮТА · КОСМЕТИЧЕСКИЕ СКИНЫ · ЕЖЕДНЕВНЫЕ КОНТРАКТЫ", false)
	_build_shop_ui()


func _ready() -> void:
	EventBus.currencies_updated.connect(func(_c: Dictionary): refresh_view())
	EventBus.shop_updated.connect(func(_s: Dictionary): refresh_view())
	refresh_view()


func refresh_view() -> void:
	var c := GameState.currencies
	set_titles(
		"МАГАЗИН И ЗАДАНИЯ",
		"БАЛАНС: %s   ·   💎 %s   ·   Ⓟ %s" % [
			NumberFormatter.format_money(float(c.get("money", 0.0))),
			NumberFormatter.format_compact(float(c.get("crystals", 0))),
			NumberFormatter.format_compact(float(c.get("tech_points", 0))),
		]
	)
	_tabs.set_tab_dot("quests", "emerald" if GameState.has_claimable_quests() else "")

	for child in _list_vbox.get_children():
		child.queue_free()

	match _active_section:
		"cosmetics":
			_render_cosmetics()
		"quests":
			_render_quests()
		_:
			_render_offers()


func _build_shop_ui() -> void:
	var initial_idx := 0
	if _active_section == "cosmetics":
		initial_idx = 1
	elif _active_section == "quests":
		initial_idx = 2

	var tab_defs: Array[Dictionary] = [
		{"id": "offers", "label": "ВАЛЮТА И БУСТЫ"},
		{"id": "cosmetics", "label": "СКИНЫ"},
		{"id": "quests", "label": "ЗАДАНИЯ", "dot": "emerald" if GameState.has_claimable_quests() else ""},
	]
	_tabs = SegmentedTabs.new(tab_defs, initial_idx)
	_tabs.tab_selected.connect(func(tab_id: String, _idx: int):
		_active_section = tab_id
		refresh_view()
	)
	content_vbox.add_child(_tabs)

	_list_vbox = VBoxContainer.new()
	_list_vbox.add_theme_constant_override("separation", 16)
	content_vbox.add_child(_list_vbox)


func _render_offers() -> void:
	var crystals := int(GameState.currencies.get("crystals", 0))
	var boost_left := int(GameState.economy.get("boost_seconds_left", 0))
	var offers: Array = GameState.shop.get("offers", [])

	for raw in offers:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var offer: Dictionary = raw
		var cost := int(offer.get("cost_crystals", 0))
		var affordable := (crystals >= cost)
		var meta := ""
		if str(offer.get("kind", "")) == "ad_boost" and boost_left > 0:
			meta = "АКТИВЕН: " + NumberFormatter.format_duration(boost_left)

		var card := UpgradeCard.new(str(offer.get("id", "")))
		card.configure({
			"id": str(offer.get("id", "")),
			"title": str(offer.get("title", "")),
			"level_text": "МАГАЗИН РЕСУРСОВ",
			"meta_text": meta,
			"current_value": "",
			"next_value": str(offer.get("reward_text", "")),
			"description": str(offer.get("subtitle", "")),
			"button_text": str(offer.get("price_label", "ПОЛУЧИТЬ")),
			"state": UpgradeCard.ActionState.AVAILABLE if affordable else UpgradeCard.ActionState.UNAFFORDABLE,
		})
		var offer_kind := str(offer.get("kind", ""))
		card.action_pressed.connect(func(oid: String):
			if oid == "ad_boost_x2":
				RewardedAdsService.show_rewarded_ad(RewardedAdsService.Placement.PROFIT_BOOST_X2)
			elif offer_kind in ["iap", "iap_mock"]:
				MobileSdkBridge.purchase_iap(oid)
			else:
				var r := GameState.purchase_shop_offer(oid)
				AudioHaptics.play_sfx("upgrade" if r.get("ok", false) else "alert", 14)
		)
		_list_vbox.add_child(card)


func _render_cosmetics() -> void:
	var crystals := int(GameState.currencies.get("crystals", 0))
	var eq_chip := str(GameState.shop.get("equipped_chip_skin", "skin_chip_default"))
	var eq_rack := str(GameState.shop.get("equipped_rack_skin", "skin_rack_default"))
	var skins: Array = GameState.shop.get("cosmetics", [])

	for raw in skins:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var skin: Dictionary = raw
		var sid := str(skin.get("id", ""))
		var slot := str(skin.get("slot", "chip"))
		var owned := bool(skin.get("owned", false))
		var equipped := (sid == eq_chip) if slot == "chip" else (sid == eq_rack)
		var cost := int(skin.get("cost_crystals", 0))

		var state := UpgradeCard.ActionState.AVAILABLE
		var btn_label := "КУПИТЬ · 💎 %d" % cost
		if equipped:
			state = UpgradeCard.ActionState.MAXED
			btn_label = "✓ УСТАНОВЛЕНО"
		elif owned:
			state = UpgradeCard.ActionState.EQUIP_READY
			btn_label = "ПРИМЕНИТЬ СКИН"
		elif crystals < cost:
			state = UpgradeCard.ActionState.UNAFFORDABLE

		var card := UpgradeCard.new(sid)
		card.configure({
			"id": sid,
			"title": str(skin.get("title", "")),
			"level_text": "КОРПУС ЧИПА" if slot == "chip" else "СТОЙКИ ЦОД",
			"meta_text": "В КОЛЛЕКЦИИ" if owned else "РЕДКИЙ СКИН",
			"current_value": "",
			"next_value": "АКТИВЕН" if equipped else "КОСМЕТИКА",
			"description": str(skin.get("subtitle", "")),
			"button_text": btn_label,
			"state": state,
		})
		card.action_pressed.connect(func(cid: String):
			if owned:
				GameState.equip_cosmetic(cid)
			else:
				GameState.purchase_shop_offer(cid)
		)
		_list_vbox.add_child(card)


func _render_quests() -> void:
	var quests: Array = GameState.shop.get("daily_quests", [])
	for raw in quests:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = raw
		var qid := str(q.get("id", ""))
		var prog := int(q.get("progress", 0))
		var target := maxi(1, int(q.get("target", 1)))
		var claimed := bool(q.get("claimed", false))
		var is_claimable := (prog >= target and not claimed)

		var panel := TechPanel.new(
			TechPanel.Tier.CARD,
			str(q.get("title", "")),
			"ПРОГРЕСС %d / %d" % [prog, target],
			UiPalette.BORDER_EMERALD if is_claimable else Color(0, 0, 0, 0)
		)
		var sub := Label.new()
		sub.text = str(q.get("subtitle", ""))
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 21)
		sub.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
		panel.body_vbox.add_child(sub)

		var bar := ProgressBar.new()
		bar.max_value = float(target)
		bar.value = float(mini(prog, target))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 22)
		panel.body_vbox.add_child(bar)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 72)
		var rew_str := "+%d 💎  ·  +%d Ⓟ" % [int(q.get("reward_crystals", 0)), int(q.get("reward_tech_points", 0))]
		if claimed:
			btn.text = "✓ ВЫПОЛНЕНО (%s)" % rew_str
			btn.disabled = true
			ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_DISABLED, UiPalette.BORDER_SUBTLE, UiPalette.TEXT_MUTED, 16, 2)
		elif is_claimable:
			btn.text = "ЗАБРАТЬ НАГРАДУ  ·  " + rew_str
			ThemeApplier.apply_button_styles(btn, UiPalette.ACCENT_EMERALD_BRIGHT, UiPalette.ACCENT_EMERALD, UiPalette.TEXT_ON_EMERALD, 16, 2)
			btn.pressed.connect(func():
				AudioHaptics.tap_feedback()
				GameState.claim_daily_quest(qid)
			)
		else:
			btn.text = "В ПРОЦЕССЕ  ·  " + rew_str
			btn.disabled = true
			ThemeApplier.apply_button_styles(btn, UiPalette.SURFACE_CARD_ALT, UiPalette.BORDER_STANDARD, UiPalette.TEXT_DISABLED, 16, 2)

		panel.body_vbox.add_child(btn)
		_list_vbox.add_child(panel)
