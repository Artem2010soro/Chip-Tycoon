class_name VectorIcon
extends Control
## Процедурная векторная отрисовка хай-тек иконок HUD и нижней навигации через _draw().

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
			var highlight := stroke_color.lightened(0.32)
			draw_line(pts[4], pts[2], highlight, 1.8, true)

		Kind.TECH_POINT:
			draw_arc(c, r * 0.82, 0.0, TAU, 24, stroke_color, stroke_width, true)
			# Буква P внутри круга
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
			var bag := Rect2(c.x - r * 0.65, c.y - r * 0.30, r * 1.30, r * 1.12)
			draw_rect(bag, stroke_color, false, stroke_width)
			draw_arc(Vector2(c.x, c.y - r * 0.30), r * 0.36, PI, TAU, 16, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.30, c.y + r * 0.26), Vector2(c.x + r * 0.30, c.y + r * 0.26), stroke_color, stroke_width * 0.8, true)

		Kind.TAB_CHIP:
			var body := Rect2(c.x - r * 0.52, c.y - r * 0.52, r * 1.04, r * 1.04)
			draw_rect(body, stroke_color, false, stroke_width)
			var core := Rect2(c.x - r * 0.22, c.y - r * 0.22, r * 0.44, r * 0.44)
			draw_rect(core, stroke_color, false, stroke_width * 0.85)
			for offset in [-0.28, 0.28]:
				var off: float = float(offset) * r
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
			var top_y := c.y - r * 0.78
			var mid_y := c.y - r * 0.22
			var bot_y := c.y + r * 0.78
			draw_line(Vector2(c.x - r * 0.34, top_y), Vector2(c.x + r * 0.34, top_y), stroke_color, stroke_width, true)
			var flask := PackedVector2Array([
				Vector2(neck_l, top_y),
				Vector2(neck_l, mid_y),
				Vector2(c.x - r * 0.74, bot_y),
				Vector2(c.x + r * 0.74, bot_y),
				Vector2(neck_r, mid_y),
				Vector2(neck_r, top_y),
			])
			draw_polyline(flask, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.46, c.y + r * 0.34), Vector2(c.x + r * 0.46, c.y + r * 0.34), stroke_color, stroke_width * 0.75, true)

		Kind.TAB_PVP:
			var bolt := PackedVector2Array([
				Vector2(c.x + r * 0.14, c.y - r * 0.86),
				Vector2(c.x - r * 0.56, c.y + r * 0.08),
				Vector2(c.x + r * 0.02, c.y + r * 0.08),
				Vector2(c.x - r * 0.16, c.y + r * 0.86),
				Vector2(c.x + r * 0.58, c.y - r * 0.08),
				Vector2(c.x + r * 0.00, c.y - r * 0.08),
				Vector2(c.x + r * 0.14, c.y - r * 0.86),
			])
			draw_polyline(bolt, stroke_color, stroke_width, true)

		Kind.TAB_CLANS:
			draw_arc(c, r * 0.80, 0.0, TAU, 28, stroke_color, stroke_width, true)
			draw_line(Vector2(c.x - r * 0.80, c.y), Vector2(c.x + r * 0.80, c.y), stroke_color, stroke_width * 0.75, true)
			draw_line(Vector2(c.x, c.y - r * 0.80), Vector2(c.x, c.y + r * 0.80), stroke_color, stroke_width * 0.75, true)
			draw_arc(Vector2(c.x - r * 0.62, c.y), r * 1.02, -0.82, 0.82, 18, stroke_color, stroke_width * 0.75, true)
			draw_arc(Vector2(c.x + r * 0.62, c.y), r * 1.02, PI - 0.82, PI + 0.82, 18, stroke_color, stroke_width * 0.75, true)
