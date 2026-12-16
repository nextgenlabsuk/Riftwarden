class_name ArenaIcon
extends Control
## Drawn icons for the arena HUD (skull, clock, plus, pause, play, fast
## forward, mana crystal), drawn as
## shapes because the web build's font has no symbol glyphs.

var kind: String = "mana"
var color: Color = Color.WHITE


func _init(icon_kind: String = "mana", icon_color: Color = Color.WHITE, size_px: float = 22.0) -> void:
	kind = icon_kind
	color = icon_color
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.45
	var outline := Color(0.1, 0.05, 0.03, 0.9)
	match kind:
		"skull":
			draw_circle(c + Vector2(0, -r * 0.15), r * 0.72, outline)
			draw_circle(c + Vector2(0, -r * 0.15), r * 0.62, color)
			draw_rect(Rect2(c + Vector2(-r * 0.4, r * 0.2), Vector2(r * 0.8, r * 0.55)), color)
			for x: float in [-0.27, 0.27]:
				draw_circle(c + Vector2(r * x, -r * 0.15), r * 0.18, outline)
			for x: float in [-0.2, 0.0, 0.2]:
				draw_line(c + Vector2(r * x, r * 0.45), c + Vector2(r * x, r * 0.75), outline, maxf(r * 0.08, 1.0))
			# Little horns, for the boss.
			for side: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(side * r * 0.45, -r * 0.6), c + Vector2(side * r * 0.95, -r * 1.0),
					c + Vector2(side * r * 0.7, -r * 0.35)]), color)
		"clock":
			draw_circle(c, r, outline)
			draw_circle(c, r * 0.8, color)
			draw_line(c, c + Vector2(0, -r * 0.55), outline, maxf(r * 0.14, 1.5))
			draw_line(c, c + Vector2(r * 0.4, r * 0.1), outline, maxf(r * 0.14, 1.5))
		"plus":
			draw_circle(c, r, color.darkened(0.35))
			draw_circle(c, r * 0.85, color)
			draw_line(c + Vector2(-r * 0.5, 0), c + Vector2(r * 0.5, 0), Color.WHITE, maxf(r * 0.28, 2.0))
			draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 0.5), Color.WHITE, maxf(r * 0.28, 2.0))
		"pause":
			for x: float in [-0.32, 0.32]:
				var bar := Rect2(c + Vector2(r * x - r * 0.17, -r * 0.62), Vector2(r * 0.34, r * 1.24))
				draw_rect(bar.grow(1.5), outline)
				draw_rect(bar, color)
		"play", "fast":
			var tips := PackedFloat32Array([0.0]) if kind == "play" else PackedFloat32Array([-0.42, 0.42])
			for x: float in tips:
				var o := c + Vector2(r * x, 0)
				var w := r * (0.9 if kind == "play" else 0.62)
				var tri := PackedVector2Array([o + Vector2(-w * 0.55, -w * 0.8), o + Vector2(w * 0.75, 0), o + Vector2(-w * 0.55, w * 0.8)])
				draw_colored_polygon(tri, color)
				draw_polyline(tri + PackedVector2Array([tri[0]]), outline, maxf(r * 0.08, 1.2), true)
		_:  # mana crystal
			var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, -r * 0.35), c + Vector2(r * 0.5, r * 0.55),
				c + Vector2(0, r), c + Vector2(-r * 0.5, r * 0.55), c + Vector2(-r * 0.62, -r * 0.35)])
			draw_colored_polygon(outer, color.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.62, -r * 0.35), c + Vector2(0, r * 0.1),
				c + Vector2(-r * 0.62, -r * 0.35)]), color.lightened(0.35))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.1), c + Vector2(r * 0.5, r * 0.55), c + Vector2(0, r)]), color)
			draw_polyline(outer + PackedVector2Array([outer[0]]), Color(1, 1, 1, 0.6), maxf(r * 0.08, 1.0), true)
