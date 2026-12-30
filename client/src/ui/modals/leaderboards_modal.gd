class_name LeaderboardsModal
extends ModalFrame
## Модальное окно Таблиц лидеров: 4 глобальных рейтинга из GDD + закреплённая строка позиции игрока.

const BOARD_TABS: Array[Dictionary] = [
	{"id": "best_chip", "label": "ЧИПЫ"},
	{"id": "dc_power", "label": "МОЩЬ ЦОД"},
	{"id": "hack_rating", "label": "ВЗЛОМЫ"},
	{"id": "clan_power", "label": "КЛАНЫ"},
]

var _tabs: SegmentedTabs
var _board_caption: Label
var _rows_vbox: VBoxContainer
var _pinned_holder: VBoxContainer
var _current_board: String = "best_chip"


func _init() -> void:
	super._init("РЕЙТИНГИ", "МИРОВЫЕ ТАБЛИЦЫ ЛИДЕРОВ · ТОП ИГРОКОВ И КЛАНОВ", false)
	_build_leaderboards_ui()


func _ready() -> void:
	load_board(_current_board)


func load_board(board_type: String) -> void:
	_current_board = board_type
	var resp := GameState.fetch_leaderboard(board_type)
	if not resp.get("ok", false):
		return
	var data: Dictionary = resp.get("data", {})
	_board_caption.text = str(data.get("title", "РЕЙТИНГ"))
	var is_int := bool(data.get("is_integer_score", false))

	for child in _rows_vbox.get_children():
		child.queue_free()
	for child in _pinned_holder.get_children():
		child.queue_free()

	var entries: Array = data.get("entries", [])
	for raw_entry in entries:
		if typeof(raw_entry) == TYPE_DICTIONARY:
			_rows_vbox.add_child(_build_entry_row(raw_entry, is_int, false))

	var player_entry: Dictionary = data.get("player_entry", {})
	if not player_entry.is_empty():
		_pinned_holder.add_child(_build_entry_row(player_entry, is_int, true))


func _build_leaderboards_ui() -> void:
	_tabs = SegmentedTabs.new(BOARD_TABS, 0)
	_tabs.tab_selected.connect(func(tab_id: String, _idx: int): load_board(tab_id))
	content_vbox.add_child(_tabs)

	_board_caption = Label.new()
	_board_caption.add_theme_font_override("font", FontRegistry.get_bold())
	_board_caption.add_theme_font_size_override("font_size", 21)
	_board_caption.add_theme_color_override("font_color", UiPalette.ACCENT_CYAN)
	content_vbox.add_child(_board_caption)

	_rows_vbox = VBoxContainer.new()
	_rows_vbox.add_theme_constant_override("separation", 12)
	content_vbox.add_child(_rows_vbox)

	# Закреплённый футер с личной позицией игрока
	footer_vbox.visible = true
	var pin_cap := Label.new()
	pin_cap.text = "ТВОЯ ПОЗИЦИЯ В МИРОВОМ РЕЙТИНГЕ"
	pin_cap.add_theme_font_size_override("font_size", 18)
	pin_cap.add_theme_color_override("font_color", UiPalette.TEXT_MUTED)
	footer_vbox.add_child(pin_cap)

	_pinned_holder = VBoxContainer.new()
	footer_vbox.add_child(_pinned_holder)


func _build_entry_row(entry: Dictionary, is_int_score: bool, is_pinned: bool) -> PanelContainer:
	var rank := int(entry.get("rank", 1))
	var bg := UiPalette.SURFACE_CARD
	var border := UiPalette.BORDER_STANDARD
	var rank_color := UiPalette.TEXT_SECONDARY

	if is_pinned:
		bg = UiPalette.ACCENT_CYAN_DIM
		border = UiPalette.ACCENT_CYAN
		rank_color = UiPalette.ACCENT_CYAN
	elif rank == 1:
		border = UiPalette.ACCENT_AMBER
		rank_color = UiPalette.ACCENT_AMBER
	elif rank == 2:
		border = UiPalette.BORDER_HOVER
		rank_color = UiPalette.TEXT_PRIMARY
	elif rank == 3:
		border = UiPalette.BORDER_AMBER
		rank_color = UiPalette.ACCENT_AMBER_CORE

	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", ThemeApplier.make_panel(bg, border, 18, 2, 22, 16))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row_panel.add_child(row)

	var rank_lbl := Label.new()
	rank_lbl.custom_minimum_size = Vector2(130, 0)
	rank_lbl.text = "#" + NumberFormatter.format_grouped_int(rank)
	rank_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	rank_lbl.add_theme_font_size_override("font_size", 26)
	rank_lbl.add_theme_color_override("font_color", rank_color)
	row.add_child(rank_lbl)

	var name_lbl := Label.new()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text = str(entry.get("display_name", "Player"))
	name_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	name_lbl.add_theme_font_size_override("font_size", 25)
	name_lbl.add_theme_color_override("font_color", UiPalette.TEXT_PRIMARY)
	row.add_child(name_lbl)

	var tag := str(entry.get("clan_tag", ""))
	if not tag.is_empty():
		var tag_lbl := Label.new()
		tag_lbl.text = "[%s]" % tag
		tag_lbl.add_theme_font_size_override("font_size", 22)
		tag_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_PURPLE_LIGHT)
		row.add_child(tag_lbl)

	var raw_score := float(entry.get("score", 0.0))
	var score_lbl := Label.new()
	score_lbl.custom_minimum_size = Vector2(150, 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_lbl.text = NumberFormatter.format_grouped_int(int(roundf(raw_score))) if is_int_score else NumberFormatter.format_compact(raw_score)
	score_lbl.add_theme_font_override("font", FontRegistry.get_bold())
	score_lbl.add_theme_font_size_override("font_size", 27)
	score_lbl.add_theme_color_override("font_color", UiPalette.ACCENT_EMERALD if is_pinned else UiPalette.ACCENT_AMBER)
	row.add_child(score_lbl)

	return row_panel
