class_name FactionEmblem
extends Control
## Draws a simple original emblem for each faction: a gear (Iron & Gear), a
## leaf (Verdant Wilds), a bell (Abyssal Choir) and a sun (Sunforged).

var faction: String = "":
	set(value):
		faction = value
		queue_redraw()
var tint: Color = Color.WHITE:
	set(value):
		tint = value
		queue_redraw()


func _init(faction_name: String = "", size_px: float = 48.0) -> void:
	faction = faction_name
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint = MenuTheme.faction_color(faction_name).lightened(0.25)


func _draw() -> void:
	var art := UiKit.emblem(faction)
	if art != null:
		draw_texture_rect(art, UiKit.fit(art, Rect2(Vector2.ZERO, size)), false, Color(1, 1, 1, tint.a))
		return
	var center := size * 0.5
	var r := minf(size.x, size.y) * 0.42
	match faction:
		"Iron & Gear":
			_draw_gear(center, r)
		"Verdant Wilds":
			_draw_leaf(center, r)
		"Abyssal Choir":
			_draw_bell(center, r)
		"Sunforged":
			_draw_sun(center, r)
		_:
			draw_circle(center, r * 0.6, tint)


func _draw_gear(c: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	var teeth := 8
	for i in teeth * 4:
		var angle := TAU * i / (teeth * 4.0)
		var outer := (i % 4) < 2
		points.append(c + Vector2.from_angle(angle) * (r if outer else r * 0.78))
	draw_colored_polygon(points, tint)
	draw_circle(c, r * 0.34, Color(0.1, 0.1, 0.12))


func _draw_leaf(c: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		points.append(c + Vector2(sin(t * PI) * r * 0.62, lerpf(-r, r, t)))
	for i in range(23, 0, -1):
		var t := i / 24.0
		points.append(c + Vector2(-sin(t * PI) * r * 0.62, lerpf(-r, r, t)))
	draw_colored_polygon(points, tint)
	draw_line(c + Vector2(0, -r * 0.85), c + Vector2(0, r * 1.05), Color(0.08, 0.2, 0.1), 2.0)


func _draw_bell(c: Vector2, r: float) -> void:
	var points := PackedVector2Array([
		c + Vector2(-r * 0.35, -r * 0.75), c + Vector2(r * 0.35, -r * 0.75),
		c + Vector2(r * 0.55, -r * 0.1), c + Vector2(r * 0.6, r * 0.45),
		c + Vector2(r * 0.9, r * 0.65), c + Vector2(-r * 0.9, r * 0.65),
		c + Vector2(-r * 0.6, r * 0.45), c + Vector2(-r * 0.55, -r * 0.1),
	])
	draw_colored_polygon(points, tint)
	draw_circle(c + Vector2(0, -r * 0.85), r * 0.14, tint)
	draw_circle(c + Vector2(0, r * 0.82), r * 0.17, tint.darkened(0.3))


func _draw_sun(c: Vector2, r: float) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var tip := c + Vector2.from_angle(a) * r
		var left := c + Vector2.from_angle(a - 0.16) * r * 0.55
		var right := c + Vector2.from_angle(a + 0.16) * r * 0.55
		draw_colored_polygon(PackedVector2Array([left, tip, right]), tint)
	draw_circle(c, r * 0.48, tint)
	draw_circle(c, r * 0.3, tint.lightened(0.4))
