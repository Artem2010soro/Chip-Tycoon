class_name LeaderboardsModal
extends ModalFrame
## Модальное окно Таблиц лидеров (US-102, US-602): 4 мировых рейтинга + пул строк и оконный рендер видимой страницы (client-perf-audit).

const BOARD_TABS: Array[Dictionary] = [
	{"id": "best_chip", "label": "ЧИПЫ"},
	{"id": "dc_power", "label": "МОЩЬ ЦОД"},
	{"id": "hack_rating", "label": "ВЗЛОМЫ"},
	{"id": "clan_power", "label": "КЛАНЫ"},
]
const PAGE_WINDOW_SIZE := 15

var _tabs: SegmentedTabs
var _board_caption: Label
var _pager_row: HBoxContainer
var _prev_btn: Button
var _page_lbl: Label
var _next_btn: Button
var _rows_vbox: VBoxContainer
var _pinned_row: Dictionary = {}
var _row_pool: Array[Dictionary] = []

var _current_board: String = "best_chip"
var _cached_entries: Array = []
var _is_int_board: bool = false
var _page_offset: int = 0

var _sb_pinned: StyleBoxFlat
var _sb_gold: StyleBoxFlat
var _sb_silver: StyleBoxFlat
var _sb_bronze: StyleBoxFlat
var _sb_regular: StyleBoxFlat


func _init() -> void:
	super._init("РЕЙТИНГИ", "МИРОВЫЕ ТАБЛИЦЫ ЛИДЕРОВ · ТОП ИГРОКОВ И КЛАНОВ", false)
	_init_row_styles()
	_build_leaderboards_ui()


func _ready() -> void:
	load_board(_current_board)


func _init_row_styles() -> void:
	_sb_pinned = ThemeApplier.make_panel(UiPalette.ACCENT_CYAN_DIM, UiPalette.ACCENT_CYAN, 18, 2, 22, 16)
	_sb_gold = ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.ACCENT_AMBER, 18, 2, 22, 16)
	_sb_silver = ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_HOVER, 18, 2, 22, 16)
	_sb_bronze = ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_AMBER, 18, 2, 22, 16)
	_sb_regular = ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 18, 2, 22, 16)


func load_board(board_type: String) -> void:
	_current_board = board_type
	_page_offset = 0
	var resp := GameState.fetch_leaderboard(board_type)
	if not resp.get("ok", false):
		return
	var data: Dictionary = resp.get("data", {})
	_board_caption.text = str(data.get("title", "РЕЙТИНГ"))
	_is_int_board = bool(data.get("is_integer_score", false))
	_cached_entries = data.get("entries", [])
	_render_visible_window()

	var player_entry: Dictionary = data.get("player_entry", {})
	_pinned_row["panel"].visible = not player_entry.is_empty()
	if not player_entry.is_empty():
		_bind_row_slot(_pinned_row, player_entry, _is_int_board, true)


## Позволяет протестировать оконный пул строк на списке Топ-100 без создания 100 Control-нод.
func set_entries_for_window_audit(entries: Array, is_int: bool = false) -> void:
	_cached_entries = entries
	_is_int_board = is_int
	_page_offset = 0
	_render_visible_window()


func get_active_pooled_row_count() -> int:
	return _row_pool.size()


func _render_visible_window() -> void:
	var total := _cached_entries.size()
	var end_idx := mini(total, _page_offset + PAGE_WINDOW_SIZE)
	var visible_count := maxi(0, end_idx - _page_offset)

	for i in range(_row_pool.size()):
		var slot := _row_pool[i]
		if i < visible_count and typeof(_cached_entries[_page_offset + i]) == TYPE_DICTIONARY:
			slot["panel"].visible = true
			_bind_row_slot(slot, _cached_entries[_page_offset + i], _is_int_board, false)
		else:
			slot["panel"].visible = false

	_pager_row.visible = (total > PAGE_WINDOW_SIZE)
	if _pager_row.visible:
		_prev_btn.disabled = (_page_offset <= 0)
		_next_btn.disabled = (end_idx >= total)
		_page_lbl.text = "#%d–#%d ИЗ %d" % [_page_offset + 1, end_idx, total]


func _build_leaderboards_ui() -> void:
	_tabs = SegmentedTabs.new(BOARD_TABS, 0)
	_tabs.tab_selected.connect(func(tab_id: String, _idx: int): load_board(tab_id))
	content_vbox.add_child(_tabs)

	var hdr := HBoxContainer.new()
	content_vbox.add_child(hdr)

	_board_caption = Label.new()
	_board_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_caption.add_theme_font_override("font", FontRegistry.get_bold())
	_board_caption.add_theme_font_size_override("font_size", 21)
	_board_caption.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	hdr.add_child(_board_caption)

	_pager_row = HBoxContainer.new()
	_pager_row.add_theme_constant_override("separation", 8)
	_pager_row.visible = false
	hdr.add_child(_pager_row)

	_prev_btn = Button.new()
	_prev_btn.text = "◀"
	_prev_btn.custom_minimum_size = Vector2(56, 44)
	_prev_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		_page_offset = maxi(0, _page_offset - PAGE_WINDOW_SIZE)
		_render_visible_window()
	)
	_pager_row.add_child(_prev_btn)

	_page_lbl = Label.new()
	_page_lbl.add_theme_font_size_override("font_size", 18)
	_page_lbl.add_theme_color_override("font_color", UiPalette.TEXT_SECONDARY)
	_pager_row.add_child(_page_lbl)

	_next_btn = Button.new()
	_next_btn.text = "▶"
	_next_btn.custom_minimum_size = Vector2(56, 44)
	_next_btn.pressed.connect(func():
		AudioHaptics.tap_feedback()
		if _page_offset + PAGE_WINDOW_SIZE < _cached_entries.size():
			_page_offset += PAGE_WINDOW_SIZE
			_render_visible_window()
	)
	_pager_row.add_child(_next_btn)

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 12)
	content_vbox.add_child(_rows_vbox)

	for _i in range(PAGE_WINDOW_SIZE):
		var slot := _create_pooled_row_slot()
		slot["panel"].visible = false
		_rows_vbox.add_child(slot["panel"])
		_row_pool.append(slot)

	footer_vbox.visible = true
	var pin_cap := Label.new()
	pin_cap.text = "ТВОЯ ПОЗИЦИЯ В МИРОВОМ РЕЙТИНГЕ"
	pin_cap.add_theme_font_size_override("font_size", 18)
	pin_cap.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	footer_vbox.add_child(pin_cap)

	_pinned_row = _create_pooled_row_slot()
	_pinned_row["panel"].visible = false
	footer_vbox.add_child(_pinned_row["panel"])


func _create_pooled_row_slot() -> Dictionary:
	var row_panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row_panel.add_child(row)

	var rank_lbl := Label.new()
	rank_lbl.custom_minimum_size = Vector2(130, 0)
	rank_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	rank_lbl.add_theme_font_size_override("font_size", 26)
	row.add_child(rank_lbl)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	name_lbl.add_theme_font_size_override("font_size", 25)
	name_lbl.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	row.add_child(name_lbl)

	var tag_lbl := Label.new()
	tag_lbl.add_theme_font_size_override("font_size", 22)
	tag_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_PURPLE_LIGHT)
	row.add_child(tag_lbl)

	var score_lbl := Label.new()
	score_lbl.custom_minimum_size = Vector2(150, 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	score_lbl.add_theme_font_size_override("font_size", 27)
	row.add_child(score_lbl)

	return {"panel": row_panel, "rank": rank_lbl, "name": name_lbl, "tag": tag_lbl, "score": score_lbl}


func _bind_row_slot(slot: Dictionary, entry: Dictionary, is_int_score: bool, is_pinned: bool) -> void:
	var rank := int(entry.get("rank", 1))
	var sb := _sb_regular
	var rank_color := UiPalette.TEXT_SECONDARY
	if is_pinned:
		sb = _sb_pinned
		rank_color = UiPalette.ACCENT_CYAN
	elif rank == 1:
		sb = _sb_gold
		rank_color = UiPalette.ACCENT_AMBER
	elif rank == 2:
		sb = _sb_silver
		rank_color = UiPalette.TEXT_PRIMARY
	elif rank == 3:
		sb = _sb_bronze
		rank_color = UiPalette.ACCENT_AMBER_CORE

	var panel: PanelContainer = slot["panel"]
	panel.add_theme_stylebox_override("panel", sb)

	var rank_lbl: Label = slot["rank"]
	rank_lbl.text = "#" + NumberFormatter.format_grouped_int(rank)
	rank_lbl.add_theme_color_override("font_color", rank_color)

	var name_lbl: Label = slot["name"]
	name_lbl.text = str(entry.get("display_name", "Player"))

	var tag := str(entry.get("clan_tag", ""))
	var tag_lbl: Label = slot["tag"]
	tag_lbl.visible = not tag.is_empty()
	tag_lbl.text = ("[%s]" % tag) if not tag.is_empty() else ""

	var raw_score := float(entry.get("score", 0.0))
	var score_lbl: Label = slot["score"]
	score_lbl.text = NumberFormatter.format_grouped_int(int(roundf(raw_score))) if is_int_score else NumberFormatter.format_compact(raw_score)
	score_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD if is_pinned else UiPalette.ACCENT_AMBER)
