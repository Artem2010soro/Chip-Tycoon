class_name VectorIcon
extends Control
## Процедурная векторная отрисовка хай-тек иконок HUD, навигации и сервисных модальных окон.

enum Kind {
	AVATAR,
	GAUGE,
	CRYSTAL,
	TECH_POINT,
	CASH_BILL,
	TAB_MARKET,
	TAB_CHIP,
	TAB_DATACENTER,
	TAB_LAB,
	TAB_PVP,
	TAB_CLANS,
	SETTINGS_GEAR,
	CLOSE_X,
	EDIT_PEN,
	TROPHY,
	GLOBE,
	COPY,
	MUSIC,
	SFX,
	VIBRATION,
	BATTERY,
	BELL,
	SHIELD,
	MAIL,
	CHAT,
}

@export var icon_kind: Kind = Kind.TAB_CHIP:
	set(value):
		icon_kind = value
		queue_redraw()

@export var stroke_color: Color = UiPalette.TEXT_SECONDARY:
	set(value):
		stroke_color = value
		queue_redraw()

@export var stroke_width: float = 3.0:
	set(value):
		stroke_width = value
		queue_redraw()


func _init(p_kind: Kind = Kind.TAB_CHIP, p_color: Color = UiPalette.TEXT_SECONDARY, p_width: float = 3.0) -> void:
	icon_kind = p_kind
	stroke_color = p_color
	stroke_width = p_width
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.42

	match icon_kind:
		Kind.AVATAR:
			draw_arc(Vector2(c.x, c.y - r * 0.25), r * 0.30, 0.0, TAU, 24, stroke_color, stroke_width, true)
			draw_arc(Vector2(c.x, c.y + r * 0.62), r * 0.52, PI * 1.12, PI * 1.88, 24, stroke_color, stroke_width, true)
		Kind.GAUGE:
			draw_arc(Vector2(c.x, c.y + r * 0.15), r * 0.80, PI * 0.85, PI * 2.15, 24, stroke_color, stroke_width, true)
			var needle_end := Vector2(c.x, c.y + r * 0.15) + Vector2(cos(-0.65), sin(-0.65)) * (r * 0.58)
			draw_line(Vector2(c.x, c.y + r * 0.15), needle_end, stroke_color, stroke_width, true)
			draw_circle(Vector2(c.x, c.y + r * 0.15), stroke_width * 0.8, stroke_color)
		Kind.CRYSTAL:
			var pts := PackedVector2Array([
				Vector2(c.x - r * 0.52, c.y - r * 0.65),
				Vector2(c.x + r * 0.52, c.y - r * 0.65),
				Vector2(c.x + r * 0.88, c.y - r * 0.15),
				Vector2(c.x, c.y + r * 0.82),
				Vector2(c.x - r * 0.88, c.y - r * 0.15),
			])
			draw_colored_polygon(pts, stroke_color)
			draw_line(pts[4], pts[2], stroke_color.lightened(0.32), 1.8, true)
		Kind.TECH_POINT:
			draw_arc(c, r * 0.82, 0.0, TAU, 24, stroke_color, stroke_width, true)
			var lx := c.x - r * 0.24
			draw_line(Vector2(lx, c.y - r * 0.42), Vector2(lx, c.y + r * 0.45), stroke_color, stroke_width * 0.85, true)
			draw_arc(Vector2(lx + r * 0.12, c.y - r * 0.16), r * 0.26, -PI * 0.5, PI * 0.5, 14, stroke_color, stroke_width * 0.85, true)
		Kind.CASH_BILL:
			var rect := Rect2(c.x - r * 0.95, c.y - r * 0.64, r * 1.90, r * 1.28)
			var sb := StyleBoxFlat.new()
			sb.bg_color = stroke_color
			sb.set_corner_radius_all(8)
			draw_style_box(sb, rect)
			var ink := UiPalette.TEXT_ON_EMERALD
			draw_circle(c, r * 0.26, ink)
			draw_circle(Vector2(c.x - r * 0.58, c.y), r * 0.09, ink)
			draw_circle(Vector2(c.x + r * 0.58, c.y), r * 0.09, ink)
		Kind.TAB_MARKET:
			draw_rect(Rect2(c.x - r * 0.65, c.y - r * 0.30, r * 1.30, r * 1.12), stroke_color, false, stroke_width)
			draw_arc(Vector2(c.x, c.y - r * 0.30), r * 0.36, PI, TAU, 16, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.30, c.y + r * 0.26), Vector2(c.x + r * 0.30, c.y + r * 0.26), stroke_color, stroke_width * 0.8, true)
		Kind.TAB_CHIP:
			draw_rect(Rect2(c.x - r * 0.52, c.y - r * 0.52, r * 1.04, r * 1.04), stroke_color, false, stroke_width)
			draw_rect(Rect2(c.x - r * 0.22, c.y - r * 0.22, r * 0.44, r * 0.44), stroke_color, false, stroke_width * 0.85)
			for offset in [-0.28, 0.28]:
				var off := float(offset) * r
				draw_line(Vector2(c.x + off, c.y - r * 0.88), Vector2(c.x + off, c.y - r * 0.52), stroke_color, stroke_width, true)
				draw_line(Vector2(c.x + off, c.y + r * 0.52), Vector2(c.x + off, c.y + r * 0.88), stroke_color, stroke_width, true)
				draw_line(Vector2(c.x - r * 0.88, c.y + off), Vector2(c.x - r * 0.52, c.y + off), stroke_color, stroke_width, true)
				draw_line(Vector2(c.x + r * 0.52, c.y + off), Vector2(c.x + r * 0.88, c.y + off), stroke_color, stroke_width, true)
		Kind.TAB_DATACENTER:
			var rack := Rect2(c.x - r * 0.66, c.y - r * 0.80, r * 1.32, r * 1.60)
			draw_rect(rack, stroke_color, false, stroke_width)
			draw_line(Vector2(rack.position.x, c.y - r * 0.26), Vector2(rack.end.x, c.y - r * 0.26), stroke_color, stroke_width * 0.85)
			draw_line(Vector2(rack.position.x, c.y + r * 0.26), Vector2(rack.end.x, c.y + r * 0.26), stroke_color, stroke_width * 0.85)
			for row_y in [c.y - r * 0.53, c.y, c.y + r * 0.53]:
				draw_circle(Vector2(c.x - r * 0.36, float(row_y)), stroke_width * 0.65, stroke_color)
				draw_line(Vector2(c.x - r * 0.10, float(row_y)), Vector2(c.x + r * 0.40, float(row_y)), stroke_color, stroke_width * 0.75)
		Kind.TAB_LAB:
			var neck_l := c.x - r * 0.20
			var neck_r := c.x + r * 0.20
			draw_line(Vector2(c.x - r * 0.34, c.y - r * 0.78), Vector2(c.x + r * 0.34, c.y - r * 0.78), stroke_color, stroke_width, true)
			draw_polyline(PackedVector2Array([
				Vector2(neck_l, c.y - r * 0.78), Vector2(neck_l, c.y - r * 0.22),
				Vector2(c.x - r * 0.74, c.y + r * 0.78), Vector2(c.x + r * 0.74, c.y + r * 0.78),
				Vector2(neck_r, c.y - r * 0.22), Vector2(neck_r, c.y - r * 0.78),
			]), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.46, c.y + r * 0.34), Vector2(c.x + r * 0.46, c.y + r * 0.34), stroke_color, stroke_width * 0.75, true)
		Kind.TAB_PVP:
			draw_polyline(PackedVector2Array([
				Vector2(c.x + r * 0.14, c.y - r * 0.86), Vector2(c.x - r * 0.56, c.y + r * 0.08),
				Vector2(c.x + r * 0.02, c.y + r * 0.08), Vector2(c.x - r * 0.16, c.y + r * 0.86),
				Vector2(c.x + r * 0.58, c.y - r * 0.08), Vector2(c.x, c.y - r * 0.08),
				Vector2(c.x + r * 0.14, c.y - r * 0.86),
			]), stroke_color, stroke_width, true)
		Kind.TAB_CLANS, Kind.GLOBE:
			draw_arc(c, r * 0.80, 0.0, TAU, 28, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.80, c.y), Vector2(c.x + r * 0.80, c.y), stroke_color, stroke_width * 0.75, true)
			draw_line(Vector2(c.x, c.y - r * 0.80), Vector2(c.x, c.y + r * 0.80), stroke_color, stroke_width * 0.75, true)
			draw_arc(Vector2(c.x - r * 0.62, c.y), r * 1.02, -0.82, 0.82, 18, stroke_color, stroke_width * 0.75, true)
			draw_arc(Vector2(c.x + r * 0.62, c.y), r * 1.02, PI - 0.82, PI + 0.82, 18, stroke_color, stroke_width * 0.75, true)
		Kind.SETTINGS_GEAR:
			draw_arc(c, r * 0.34, 0.0, TAU, 20, stroke_color, stroke_width, true)
			draw_arc(c, r * 0.64, 0.0, TAU, 24, stroke_color, stroke_width * 0.85, true)
			for i in range(8):
				var a := float(i) * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * (r * 0.64), c + Vector2(cos(a), sin(a)) * (r * 0.88), stroke_color, stroke_width, true)
		Kind.CLOSE_X:
			var d := r * 0.56
			draw_line(c + Vector2(-d, -d), c + Vector2(d, d), stroke_color, stroke_width, true)
			draw_line(c + Vector2(d, -d), c + Vector2(-d, d), stroke_color, stroke_width, true)
		Kind.EDIT_PEN:
			var p1 := c + Vector2(-r * 0.55, r * 0.55)
			var p2 := c + Vector2(r * 0.55, -r * 0.55)
			draw_line(p1, p2, stroke_color, stroke_width * 1.1, true)
			draw_circle(p1, stroke_width * 0.7, stroke_color)
		Kind.TROPHY:
			draw_arc(Vector2(c.x, c.y - r * 0.20), r * 0.48, 0.0, PI, 16, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.48, c.y - r * 0.58), Vector2(c.x + r * 0.48, c.y - r * 0.58), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.48, c.y - r * 0.58), Vector2(c.x - r * 0.48, c.y - r * 0.20), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x + r * 0.48, c.y - r * 0.58), Vector2(c.x + r * 0.48, c.y - r * 0.20), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x, c.y + r * 0.28), Vector2(c.x, c.y + r * 0.68), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.36, c.y + r * 0.68), Vector2(c.x + r * 0.36, c.y + r * 0.68), stroke_color, stroke_width, true)
		Kind.COPY:
			draw_rect(Rect2(c.x - r * 0.58, c.y - r * 0.58, r * 0.90, r * 0.96), stroke_color, false, stroke_width * 0.85)
			draw_rect(Rect2(c.x - r * 0.26, c.y - r * 0.26, r * 0.90, r * 0.96), stroke_color, false, stroke_width * 0.85)
		Kind.MUSIC:
			draw_circle(Vector2(c.x - r * 0.24, c.y + r * 0.46), r * 0.24, stroke_color)
			draw_line(Vector2(c.x, c.y + r * 0.46), Vector2(c.x, c.y - r * 0.62), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x, c.y - r * 0.62), Vector2(c.x + r * 0.48, c.y - r * 0.42), stroke_color, stroke_width, true)
		Kind.SFX:
			draw_polyline(PackedVector2Array([
				Vector2(c.x - r * 0.68, c.y - r * 0.24), Vector2(c.x - r * 0.34, c.y - r * 0.24),
				Vector2(c.x + r * 0.08, c.y - r * 0.64), Vector2(c.x + r * 0.08, c.y + r * 0.64),
				Vector2(c.x - r * 0.34, c.y + r * 0.24), Vector2(c.x - r * 0.68, c.y + r * 0.24),
				Vector2(c.x - r * 0.68, c.y - r * 0.24),
			]), stroke_color, stroke_width * 0.9, true)
			draw_arc(Vector2(c.x + r * 0.14, c.y), r * 0.44, -0.75, 0.75, 12, stroke_color, stroke_width * 0.85, true)
		Kind.VIBRATION:
			draw_rect(Rect2(c.x - r * 0.34, c.y - r * 0.60, r * 0.68, r * 1.20), stroke_color, false, stroke_width * 0.9)
			draw_line(Vector2(c.x - r * 0.68, c.y - r * 0.36), Vector2(c.x - r * 0.68, c.y + r * 0.36), stroke_color, stroke_width * 0.85, true)
			draw_line(Vector2(c.x + r * 0.68, c.y - r * 0.36), Vector2(c.x + r * 0.68, c.y + r * 0.36), stroke_color, stroke_width * 0.85, true)
		Kind.BATTERY:
			draw_rect(Rect2(c.x - r * 0.74, c.y - r * 0.42, r * 1.34, r * 0.84), stroke_color, false, stroke_width * 0.9)
			draw_rect(Rect2(c.x + r * 0.60, c.y - r * 0.18, r * 0.16, r * 0.36), stroke_color, true)
			draw_line(Vector2(c.x - r * 0.18, c.y + r * 0.22), Vector2(c.x + r * 0.08, c.y - r * 0.22), stroke_color, stroke_width * 0.85, true)
		Kind.BELL:
			draw_arc(Vector2(c.x, c.y - r * 0.12), r * 0.50, PI, TAU, 18, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.50, c.y - r * 0.12), Vector2(c.x - r * 0.62, c.y + r * 0.42), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x + r * 0.50, c.y - r * 0.12), Vector2(c.x + r * 0.62, c.y + r * 0.42), stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.68, c.y + r * 0.42), Vector2(c.x + r * 0.68, c.y + r * 0.42), stroke_color, stroke_width, true)
			draw_arc(Vector2(c.x, c.y + r * 0.48), r * 0.18, 0.0, PI, 10, stroke_color, stroke_width * 0.85, true)
		Kind.SHIELD:
			draw_polyline(PackedVector2Array([
				Vector2(c.x, c.y - r * 0.78), Vector2(c.x + r * 0.66, c.y - r * 0.44),
				Vector2(c.x + r * 0.54, c.y + r * 0.28), Vector2(c.x, c.y + r * 0.80),
				Vector2(c.x - r * 0.54, c.y + r * 0.28), Vector2(c.x - r * 0.66, c.y - r * 0.44),
				Vector2(c.x, c.y - r * 0.78),
			]), stroke_color, stroke_width, true)
		Kind.MAIL:
			var m := Rect2(c.x - r * 0.72, c.y - r * 0.48, r * 1.44, r * 0.96)
			draw_rect(m, stroke_color, false, stroke_width * 0.9)
			draw_polyline(PackedVector2Array([m.position, Vector2(c.x, c.y + r * 0.08), Vector2(m.end.x, m.position.y)]), stroke_color, stroke_width * 0.85, true)
		Kind.CHAT:
			draw_arc(Vector2(c.x, c.y - r * 0.06), r * 0.68, 0.0, TAU, 24, stroke_color, stroke_width * 0.9, true)
			draw_circle(Vector2(c.x - r * 0.24, c.y - r * 0.06), r * 0.10, stroke_color)
			draw_circle(Vector2(c.x + r * 0.24, c.y - r * 0.06), r * 0.10, stroke_color)
