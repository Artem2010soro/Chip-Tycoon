class_name DatacenterMnemonicView
extends Control
## Трёхколоночная интерактивная мнемосхема ЦОД: синергия CPU + HBM + PSU слева, 4 стойки с импульсами шин в центре, радиатор и 8 кулеров справа.

signal rack_selected(rack_id: String)

var selected_rack_id: String = "rack_1"
var _dc: Dictionary = {}
var _eco: Dictionary = {}
var _phase: float = 0.0
var _redraw_accum: float = 0.0
var _rack_rects: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size = Vector2(0, 560)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_telemetry(dc_data: Dictionary, eco_data: Dictionary) -> void:
	_dc = dc_data
	_eco = eco_data
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var saver := bool(GameState.settings.get("battery_saver", false))
	var eco_standby := bool(_eco.get("power_saving_active", false))
	var temp_factor := clampf(float(_eco.get("hall_temp_c", 77.0)) / 75.0, 0.5, 1.6)
	var speed := (0.35 if eco_standby else (0.75 if saver else 1.35)) * temp_factor
	var step := 0.066 if saver else 0.016
	_phase = fmod(_phase + delta * speed, 100.0)
	_redraw_accum += delta
	if _redraw_accum >= step:
		_redraw_accum = 0.0
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for item in _rack_rects:
			var rect: Rect2 = item["rect"]
			if rect.has_point(event.position):
				selected_rack_id = str(item["rack_id"])
				AudioHaptics.tap_feedback()
				rack_selected.emit(selected_rack_id)
				queue_redraw()
				accept_event()
				return


func _draw() -> void:
	var w := maxf(920.0, size.x)
	var h := maxf(540.0, size.y)
	var font_b := FontRegistry.get_bold()
	var font_r := FontRegistry.get_regular()

	var left_w := w * 0.19
	var right_w := w * 0.19
	var center_x := left_w + 14.0
	var center_w := w - left_w - right_w - 28.0
	var right_x := w - right_w

	_draw_left_column(Rect2(0, 0, left_w, h), font_b, font_r)
	_draw_center_racks(Rect2(center_x, 0, center_w, h), font_b, font_r)
	_draw_right_cooling(Rect2(right_x, 0, right_w, h), font_b, font_r)


func _draw_left_column(area: Rect2, font_b: Font, font_r: Font) -> void:
	var gap := 12.0
	var h1 := (area.size.y - gap * 2.0) * 0.28
	var h2 := (area.size.y - gap * 2.0) * 0.28
	var h3 := area.size.y - h1 - h2 - gap * 2.0

	# 1. СИНЕРГИЯ CPU + синусоида частоты
	var r_cpu := Rect2(area.position.x, area.position.y, area.size.x, h1)
	var bottleneck := float(_dc.get("cpu_bottleneck_pct", 0.0))
	var cpu_border := UiPalette.ACCENT_RED if bottleneck > 1.0 else UiPalette.BORDER_AMBER
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, cpu_border, 16, 2, 10, 10), r_cpu)
	draw_string(font_r, r_cpu.position + Vector2(14, 26), "ЧАСТОТА CPU", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiPalette.TEXT_MUTED)
	var wave_pts := PackedVector2Array()
	for i in range(22):
		var t := float(i) / 21.0
		var wx := r_cpu.position.x + 14.0 + t * (r_cpu.size.x - 28.0)
		var wy := r_cpu.position.y + h1 * 0.50 + sin(t * TAU * 2.0 + _phase * 3.2) * 14.0
		wave_pts.append(Vector2(wx, wy))
	draw_polyline(wave_pts, UiPalette.ACCENT_AMBER, 3.0, true)
	var ghz_txt := NumberFormatter.format_frequency_ghz(float(_dc.get("cpu_control_ghz", 3.07)))
	draw_string(font_b, r_cpu.position + Vector2(14, h1 - 34), ghz_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiPalette.ACCENT_AMBER)
	var syn_txt := ("БОТТЛНЕК -%d%%" % int(bottleneck)) if bottleneck > 1.0 else "СИНЕРГИЯ 100%"
	var syn_col := UiPalette.ACCENT_RED if bottleneck > 1.0 else UiPalette.ACCENT_EMERALD
	draw_string(font_r, r_cpu.position + Vector2(14, h1 - 12), syn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, syn_col)

	# 2. ПАМЯТЬ HBM
	var r_hbm := Rect2(area.position.x, r_cpu.end.y + gap, area.size.x, h2)
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_PURPLE, 16, 2, 10, 10), r_hbm)
	draw_string(font_r, r_hbm.position + Vector2(14, 26), "ПАМЯТЬ HBM", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiPalette.TEXT_MUTED)
	for b in range(5):
		var by := r_hbm.position.y + 38.0 + float(b) * 12.0
		var active_bar := ((int(_phase * 4.0) + b) % 5) != 0
		var col := UiPalette.ACCENT_EMERALD if active_bar else UiPalette.ACCENT_EMERALD_DIM
		draw_rect(Rect2(r_hbm.position.x + 22, by, r_hbm.size.x - 44, 7), col, true)
	var bw_txt := "%d GB/S" % int(_dc.get("memory_bw_gbps", 325.0))
	draw_string(font_b, r_hbm.position + Vector2(14, h2 - 14), bw_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiPalette.ACCENT_PURPLE_LIGHT)

	# 3. БЛОК PSU (Энергосеть кВт + ячейки подстанций 2x4)
	var r_psu := Rect2(area.position.x, r_hbm.end.y + gap, area.size.x, h3)
	var used_kw := float(_eco.get("power_used_kw", 4.7))
	var lim_kw := maxf(0.1, float(_eco.get("power_limit_kw", 6.7)))
	var psu_overload := used_kw > lim_kw
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.ACCENT_RED if psu_overload else UiPalette.BORDER_AMBER, 16, 2, 10, 10), r_psu)
	draw_string(font_r, r_psu.position + Vector2(14, 24), "⚡ ЭНЕРГОСЕТЬ PSU", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiPalette.ACCENT_AMBER)
	draw_string(font_b, r_psu.position + Vector2(14, 52), NumberFormatter.format_power_kw(used_kw), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiPalette.TEXT_PRIMARY)
	draw_string(font_r, r_psu.position + Vector2(14, 73), "ИЗ %s" % NumberFormatter.format_power_kw(lim_kw), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiPalette.TEXT_MUTED)

	var active_cells := clampi(int(roundf((used_kw / lim_kw) * 8.0)), 1, 8)
	var cell_w := (r_psu.size.x - 34.0) * 0.5
	var cell_h := clampf((h3 - 96.0) / 4.3, 24.0, 38.0)
	for idx in range(8):
		var cx := r_psu.position.x + 12.0 + float(idx % 2) * (cell_w + 10.0)
		var cy := r_psu.position.y + 84.0 + float(int(idx / 2.0)) * (cell_h + 6.0)
		var cell_rect := Rect2(cx, cy, cell_w, cell_h)
		var is_on := idx < active_cells
		var c_col := UiPalette.ACCENT_EMERALD if is_on else UiPalette.BORDER_STANDARD
		draw_rect(cell_rect, UiPalette.ACCENT_EMERALD_DIM if is_on else UiPalette.SURFACE_SLOT, true)
		draw_rect(cell_rect, c_col, false, 2.0)
		draw_arc(cell_rect.get_center(), minf(cell_w, cell_h) * 0.28, 0.0, TAU, 16, c_col, 2.0, true)


func _draw_center_racks(area: Rect2, font_b: Font, font_r: Font) -> void:
	_rack_rects.clear()
	var racks: Array = _dc.get("racks", [])
	var count := maxi(1, racks.size())
	var gap := 12.0
	var rack_w := (area.size.x - gap * float(count - 1)) / float(count)

	# Верхняя магистраль сбора данных
	var bus_y := area.position.y + 18.0
	draw_line(Vector2(area.position.x + 20, bus_y), Vector2(area.end.x - 20, bus_y), UiPalette.ACCENT_EMERALD_GREEN, 4.0, true)
	for p in range(4):
		var px := area.position.x + 20.0 + fmod(_phase * 140.0 + float(p) * 140.0, maxf(40.0, area.size.x - 40.0))
		draw_circle(Vector2(px, bus_y), 5.5, UiPalette.ACCENT_EMERALD_BRIGHT)

	var rack_top := area.position.y + 62.0
	var rack_h := area.size.y - 156.0
	var hub_center := Vector2(area.get_center().x, area.end.y - 38.0)

	for i in range(racks.size()):
		var rack: Dictionary = racks[i]
		var rx := area.position.x + float(i) * (rack_w + gap)
		var r_rect := Rect2(rx, rack_top, rack_w, rack_h)
		var r_id := str(rack.get("rack_id", ""))
		var unlocked := bool(rack.get("unlocked", false))
		_rack_rects.append({"rack_id": r_id, "rect": r_rect})

		var label_txt := "%s  %d%%" % [str(rack.get("label", "C1")), int(rack.get("load_pct", 0))]
		draw_string(font_b, Vector2(rx + 6, rack_top - 12), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiPalette.ACCENT_CYAN if r_id == selected_rack_id else UiPalette.TEXT_SECONDARY)

		# Вертикальная шина к верхнему коллектору
		var mid_x := r_rect.get_center().x
		draw_line(Vector2(mid_x, bus_y), Vector2(mid_x, rack_top), UiPalette.ACCENT_EMERALD_DIM, 3.0)
		if unlocked and int(rack.get("load_pct", 0)) > 0:
			var py := lerpf(rack_top, bus_y, fmod(_phase * 1.1 + float(i) * 0.25, 1.0))
			draw_circle(Vector2(mid_x, py), 4.5, UiPalette.ACCENT_EMERALD)

		var cryo_skin := str(GameState.shop.get("equipped_rack_skin", "skin_rack_default")) == "skin_rack_cryo"
		var border_col := UiPalette.ACCENT_CRYSTAL if (cryo_skin and unlocked) else UiPalette.BORDER_STANDARD
		if r_id == selected_rack_id:
			border_col = UiPalette.ACCENT_CYAN
		elif unlocked and not cryo_skin:
			border_col = UiPalette.BORDER_HOVER
		var rack_bg := UiPalette.ACCENT_CRYSTAL_DIM if (cryo_skin and unlocked) else (UiPalette.SURFACE_CARD_ALT if unlocked else UiPalette.SURFACE_SLOT)
		draw_style_box(ThemeApplier.make_panel(rack_bg, border_col, 18, 2, 8, 8), r_rect)

		var slots: Array = rack.get("slots", [])
		var slot_gap := 8.0
		var slot_h := (rack_h - 24.0 - slot_gap * 3.0) / 4.0
		for s_idx in range(mini(4, slots.size())):
			var slot: Dictionary = slots[s_idx]
			var s_rect := Rect2(rx + 8, rack_top + 12 + float(s_idx) * (slot_h + slot_gap), rack_w - 16, slot_h)
			_draw_rack_slot(s_rect, slot, unlocked, font_b, font_r)

		# Нижний поток импульсов от стойки в вычислительный узел
		draw_line(Vector2(mid_x, r_rect.end.y), hub_center, UiPalette.BORDER_HOVER, 2.5, true)
		if unlocked and int(rack.get("load_pct", 0)) > 0:
			var t_flow := fmod(_phase * 1.3 + float(i) * 0.31, 1.0)
			var flow_pt := Vector2(mid_x, r_rect.end.y).lerp(hub_center, t_flow)
			draw_circle(flow_pt, 5.0, UiPalette.ACCENT_AMBER)

	# Нижний агрегирующий узел ЦОД
	var sys_thr := float(_dc.get("system_throttling_pct", 0.0))
	var hub_col := UiPalette.ACCENT_RED if sys_thr > 1.0 else UiPalette.ACCENT_CYAN
	var hub_rect := Rect2(area.position.x + 16, area.end.y - 68, area.size.x - 32, 58)
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, hub_col, 16, 2, 14, 10), hub_rect)
	var thr_suffix := ("  ·  ТРОТТЛИНГ -%d%%" % int(roundf(sys_thr))) if sys_thr > 1.0 else ("  ·  СТОЙКА %s" % selected_rack_id.to_upper().replace("RACK_", "C"))
	var pwr_txt := "МОЩЬ ЗАЛА: %s%s" % [NumberFormatter.format_compact(float(GameState.profile.get("datacenter_power", 14200.0))), thr_suffix]
	draw_string(font_b, hub_rect.position + Vector2(16, 37), pwr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, hub_col)


func _draw_rack_slot(s_rect: Rect2, slot: Dictionary, rack_unlocked: bool, font_b: Font, font_r: Font) -> void:
	var s_unlocked := rack_unlocked and bool(slot.get("unlocked", false))
	var cid := str(slot.get("chip_id", ""))
	if not s_unlocked:
		draw_rect(s_rect, UiPalette.BG_DEEP, true)
		draw_rect(s_rect, UiPalette.BORDER_SUBTLE, false, 1.5)
		draw_string(font_r, s_rect.position + Vector2(10, s_rect.size.y * 0.58), "🔒 ЗАКР.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiPalette.TEXT_DISABLED)
		return
	if cid.is_empty():
		draw_rect(s_rect, UiPalette.SURFACE_SLOT, true)
		draw_rect(s_rect, UiPalette.BORDER_STANDARD, false, 1.5)
		draw_string(font_r, s_rect.position + Vector2(10, s_rect.size.y * 0.58), "+ СВОБОДНО", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiPalette.TEXT_MUTED)
		return

	var cls := str(slot.get("chip_class", "CPU"))
	var col := UiPalette.ACCENT_CYAN
	var bg := UiPalette.ACCENT_CYAN_DIM
	if cls == "GPU":
		col = UiPalette.ACCENT_EMERALD
		bg = UiPalette.ACCENT_EMERALD_DIM
	elif cls == "TPU":
		col = UiPalette.ACCENT_PURPLE_LIGHT
		bg = UiPalette.ACCENT_PURPLE_DIM

	draw_rect(s_rect, bg, true)
	draw_rect(s_rect, col, false, 2.0)
	draw_string(font_b, s_rect.position + Vector2(8, 24), cls, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
	draw_string(font_r, s_rect.position + Vector2(8, 46), str(slot.get("model_name", "")).substr(0, 8), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiPalette.TEXT_PRIMARY)
	draw_string(font_b, s_rect.position + Vector2(8, s_rect.size.y - 10), NumberFormatter.format_compact(float(slot.get("compute_score", 0.0))), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


func _draw_right_cooling(area: Rect2, font_b: Font, font_r: Font) -> void:
	var gap := 10.0
	var rad_h := area.size.y * 0.48
	var fans_h := area.size.y * 0.36
	var temp_h := area.size.y - rad_h - fans_h - gap * 2.0

	# 1. Медный радиатор ОТВОД ТЕПЛА
	var r_rad := Rect2(area.position.x, area.position.y, area.size.x, rad_h)
	draw_style_box(ThemeApplier.make_panel(UiPalette.ACCENT_AMBER_DIM, UiPalette.ACCENT_AMBER, 16, 2, 10, 10), r_rad)
	draw_string(font_b, r_rad.position + Vector2(12, 24), "ОТВОД ТЕПЛА", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiPalette.ACCENT_AMBER)
	var pipes := 7
	for p in range(pipes):
		var px := r_rad.position.x + 16.0 + float(p) * ((r_rad.size.x - 32.0) / float(pipes - 1))
		draw_line(Vector2(px, r_rad.position.y + 36), Vector2(px, r_rad.end.y - 14), UiPalette.ACCENT_AMBER_CORE, 4.0)
		var dot_y := lerpf(r_rad.end.y - 18.0, r_rad.position.y + 38.0, fmod(_phase * 0.7 + float(p) * 0.17, 1.0))
		draw_circle(Vector2(px, dot_y), 3.2, UiPalette.TEXT_PRIMARY)

	# 2. Блок 8 вращающихся вентиляторов (2x4)
	var r_fans := Rect2(area.position.x, r_rad.end.y + gap, area.size.x, fans_h)
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 16, 2, 8, 8), r_fans)
	var fan_r := minf((r_fans.size.x - 28.0) * 0.22, (r_fans.size.y - 24.0) / 8.8)
	for idx in range(8):
		var col_i := idx % 2
		var row_i := int(idx / 2.0)
		var cx := r_fans.position.x + r_fans.size.x * (0.28 if col_i == 0 else 0.72)
		var cy := r_fans.position.y + 16.0 + fan_r + float(row_i) * ((r_fans.size.y - 24.0) / 4.0)
		var center := Vector2(cx, cy)
		draw_arc(center, fan_r, 0.0, TAU, 18, UiPalette.BORDER_AMBER, 2.0, true)
		for b in range(4):
			var ang := _phase * 5.0 + float(b) * (PI * 0.5) + float(idx) * 0.3
			draw_line(center, center + Vector2(cos(ang), sin(ang)) * (fan_r * 0.82), UiPalette.ACCENT_AMBER, 2.6, true)

	# 3. Шкала ОХЛАЖДЕНИЕ и порог троттлинга
	var r_tmp := Rect2(area.position.x, r_fans.end.y + gap, area.size.x, temp_h)
	var temp_c := float(_eco.get("hall_temp_c", 77.0))
	var thr_c := float(_eco.get("throttle_temp_c", 83.0))
	var t_col := UiPalette.get_temperature_color(temp_c, thr_c)
	draw_style_box(ThemeApplier.make_panel(UiPalette.SURFACE_CARD, UiPalette.BORDER_STANDARD, 14, 2, 10, 8), r_tmp)
	draw_string(font_r, r_tmp.position + Vector2(10, 20), "ОХЛАЖДЕНИЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiPalette.TEXT_MUTED)
	draw_string(font_b, r_tmp.position + Vector2(10, 46), NumberFormatter.format_temperature(temp_c), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, t_col)
	draw_string(font_r, r_tmp.position + Vector2(r_tmp.size.x - 56, 46), "/ %d°" % int(thr_c), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiPalette.ACCENT_RED)
	var bar_w := r_tmp.size.x - 20.0
	var fill := clampf(temp_c / 100.0, 0.1, 1.0)
	draw_rect(Rect2(r_tmp.position.x + 10, r_tmp.end.y - 12, bar_w, 6), UiPalette.SURFACE_SLOT, true)
	draw_rect(Rect2(r_tmp.position.x + 10, r_tmp.end.y - 12, bar_w * fill, 6), t_col, true)
