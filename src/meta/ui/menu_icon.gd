class_name MenuIcon
extends Control
## Small drawn icons for the menus (trophy, gold, gem, gear, tabs, close).
## Drawn with shapes instead of font symbols, which the web build's font
## doesn't include.

const KINDS: Array[String] = ["trophy", "gold", "gem", "gear", "battle", "deck", "shop", "quests", "events", "clan", "chest", "card", "lock", "close", "bullet", "home", "left", "right", "play", "sound", "eye", "person", "help", "exit", "road", "ranks", "xp", "chests"]

var kind: String = "gold"
var color: Color = Color.WHITE


## Kit-only kinds fall back to the closest drawn icon.
func _drawn_kind() -> String:
	match kind:
		"road":
			return "trophy"
		"ranks":
			return "clan"
		"xp":
			return "events"
		"chests":
			return "chest"
	return kind


func _init(icon_kind: String = "gold", icon_color: Color = Color.WHITE, size_px: float = 22.0) -> void:
	kind = icon_kind
	color = icon_color
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var art := UiKit.icon(kind)
	if art != null:
		# Painted kit icon. A near-black colour (drop shadows) draws its silhouette.
		var shade := Color(0, 0, 0, color.a) if color.get_luminance() < 0.08 else Color.WHITE
		draw_texture_rect(art, UiKit.fit(art, Rect2(Vector2.ZERO, size)), false, shade)
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.45
	match _drawn_kind():
		"trophy":
			_poly([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.55, r * 0.05),
				c + Vector2(r * 0.15, r * 0.3), c + Vector2(-r * 0.15, r * 0.3), c + Vector2(-r * 0.55, r * 0.05)])
			draw_rect(Rect2(c + Vector2(-r * 0.12, r * 0.25), Vector2(r * 0.24, r * 0.45)), color)
			draw_rect(Rect2(c + Vector2(-r * 0.5, r * 0.68), Vector2(r, r * 0.22)), color)
			draw_arc(c + Vector2(-r * 0.78, -r * 0.4), r * 0.3, PI * 0.5, PI * 1.5, 10, color, maxf(r * 0.14, 1.5))
			draw_arc(c + Vector2(r * 0.78, -r * 0.4), r * 0.3, -PI * 0.5, PI * 0.5, 10, color, maxf(r * 0.14, 1.5))
		"gold":
			draw_circle(c, r * 0.85, color.darkened(0.25))
			draw_circle(c, r * 0.65, color)
			draw_circle(c + Vector2(-r * 0.2, -r * 0.2), r * 0.18, color.lightened(0.5))
		"gem":
			_poly([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.8, -r * 0.2), c + Vector2(0, r * 0.95), c + Vector2(-r * 0.8, -r * 0.2)])
			_poly([c + Vector2(0, -r * 0.9), c + Vector2(r * 0.35, -r * 0.2), c + Vector2(0, r * 0.2), c + Vector2(-r * 0.35, -r * 0.2)], color.lightened(0.45))
		"gear":
			var points := PackedVector2Array()
			for i in 32:
				var outer := (i % 4) < 2
				points.append(c + Vector2.from_angle(TAU * i / 32.0) * (r if outer else r * 0.74))
			draw_colored_polygon(points, color)
			draw_circle(c, r * 0.32, MenuTheme.PANEL_DARK)
		"battle":
			for side: float in [-1.0, 1.0]:
				var a := c + Vector2(-r * 0.8 * side, r * 0.8)
				var b := c + Vector2(r * 0.75 * side, -r * 0.75)
				draw_line(a, b, color, maxf(r * 0.2, 2.0))
				draw_line(c + Vector2(-r * 0.75 * side, r * 0.35), c + Vector2(-r * 0.35 * side, r * 0.75), color, maxf(r * 0.2, 2.0))
		"deck":
			for i in 3:
				var offset := Vector2((i - 1) * r * 0.45, (i - 1) * -r * 0.12)
				draw_rect(Rect2(c + offset + Vector2(-r * 0.4, -r * 0.6), Vector2(r * 0.8, r * 1.2)), color.darkened(0.15 * (2 - i)))
				draw_rect(Rect2(c + offset + Vector2(-r * 0.4, -r * 0.6), Vector2(r * 0.8, r * 1.2)), MenuTheme.PANEL_DARK, false, 1.5)
		"shop":
			draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.25), Vector2(r * 1.5, r * 1.1)), color)
			draw_arc(c + Vector2(0, -r * 0.25), r * 0.42, PI, TAU, 12, color, maxf(r * 0.16, 1.5))
		"quests":
			draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.85), Vector2(r * 1.4, r * 1.7)), color)
			for i in 3:
				var y := -r * 0.45 + i * r * 0.45
				draw_line(c + Vector2(-r * 0.4, y), c + Vector2(r * 0.4, y), MenuTheme.PANEL_DARK, maxf(r * 0.12, 1.5))
		"events":
			var star := PackedVector2Array()
			for i in 10:
				var radius := r if i % 2 == 0 else r * 0.42
				star.append(c + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * radius)
			draw_colored_polygon(star, color)
		"clan":
			# A pennant shield.
			_poly([c + Vector2(-r * 0.75, -r * 0.85), c + Vector2(r * 0.75, -r * 0.85), c + Vector2(r * 0.75, r * 0.1),
				c + Vector2(0, r * 0.95), c + Vector2(-r * 0.75, r * 0.1)])
			_poly([c + Vector2(-r * 0.2, -r * 0.55), c + Vector2(r * 0.2, -r * 0.55), c + Vector2(r * 0.2, r * 0.15),
				c + Vector2(0, r * 0.45), c + Vector2(-r * 0.2, r * 0.15)], MenuTheme.PANEL_DARK)
		"chest":
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.1), Vector2(r * 1.7, r * 0.9)), color.darkened(0.2))
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.7), Vector2(r * 1.7, r * 0.55)), color)
			draw_rect(Rect2(c + Vector2(-r * 0.85, -r * 0.18), Vector2(r * 1.7, r * 0.14)), MenuTheme.PANEL_DARK)
			draw_rect(Rect2(c + Vector2(-r * 0.16, -r * 0.3), Vector2(r * 0.32, r * 0.4)), color.lightened(0.5))
		"card":
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.85), Vector2(r * 1.2, r * 1.7)), color)
			draw_rect(Rect2(c + Vector2(-r * 0.42, -r * 0.65), Vector2(r * 0.84, r * 0.8)), color.darkened(0.4))
		"lock":
			draw_arc(c + Vector2(0, -r * 0.2), r * 0.42, PI, TAU, 12, color, maxf(r * 0.18, 1.5))
			draw_rect(Rect2(c + Vector2(-r * 0.65, -r * 0.2), Vector2(r * 1.3, r * 1.0)), color)
		"close":
			draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), color, maxf(r * 0.2, 2.0))
			draw_line(c + Vector2(r * 0.6, -r * 0.6), c + Vector2(-r * 0.6, r * 0.6), color, maxf(r * 0.2, 2.0))
		"home":
			# A keep with a pointed roof and a door.
			_poly([c + Vector2(-r * 0.9, -r * 0.05), c + Vector2(0, -r * 0.9), c + Vector2(r * 0.9, -r * 0.05)])
			draw_rect(Rect2(c + Vector2(-r * 0.65, -r * 0.1), Vector2(r * 1.3, r * 0.95)), color)
			draw_rect(Rect2(c + Vector2(-r * 0.2, r * 0.3), Vector2(r * 0.4, r * 0.55)), MenuTheme.PANEL_DARK)
		"left", "right":
			var d := -1.0 if kind == "left" else 1.0
			_poly([c + Vector2(r * 0.55 * d, 0), c + Vector2(-r * 0.4 * d, -r * 0.75), c + Vector2(-r * 0.4 * d, r * 0.75)])
		"play":
			_poly([c + Vector2(-r * 0.55, -r * 0.8), c + Vector2(r * 0.85, 0), c + Vector2(-r * 0.55, r * 0.8)])
		"sound":
			_poly([c + Vector2(-r * 0.85, -r * 0.3), c + Vector2(-r * 0.4, -r * 0.3), c + Vector2(r * 0.15, -r * 0.8),
				c + Vector2(r * 0.15, r * 0.8), c + Vector2(-r * 0.4, r * 0.3), c + Vector2(-r * 0.85, r * 0.3)])
			draw_arc(c + Vector2(r * 0.2, 0), r * 0.45, -0.9, 0.9, 10, color, maxf(r * 0.14, 1.5))
			draw_arc(c + Vector2(r * 0.2, 0), r * 0.75, -0.9, 0.9, 12, color, maxf(r * 0.14, 1.5))
		"eye":
			var lens := PackedVector2Array()
			for i in 24:
				var a := TAU * i / 24.0
				lens.append(c + Vector2(cos(a) * r * 0.9, sin(a) * r * 0.5))
			draw_colored_polygon(lens, color)
			draw_circle(c, r * 0.32, MenuTheme.PANEL_DARK)
			draw_circle(c + Vector2(-r * 0.1, -r * 0.1), r * 0.1, color.lightened(0.5))
		"person":
			draw_circle(c + Vector2(0, -r * 0.4), r * 0.38, color)
			_poly([c + Vector2(-r * 0.75, r * 0.9), c + Vector2(-r * 0.6, r * 0.2), c + Vector2(0, r * 0.02), c + Vector2(r * 0.6, r * 0.2), c + Vector2(r * 0.75, r * 0.9)])
		"help":
			draw_circle(c, r * 0.9, color)
			draw_arc(c + Vector2(0, -r * 0.22), r * 0.3, PI * 1.05, PI * 2.4, 12, MenuTheme.PANEL_DARK, maxf(r * 0.16, 1.5))
			draw_circle(c + Vector2(0, r * 0.5), r * 0.1, MenuTheme.PANEL_DARK)
		"exit":
			draw_rect(Rect2(c + Vector2(-r * 0.8, -r * 0.85), Vector2(r * 0.9, r * 1.7)), color, false, maxf(r * 0.14, 1.5))
			draw_line(c + Vector2(-r * 0.2, 0), c + Vector2(r * 0.85, 0), color, maxf(r * 0.16, 1.5))
			_poly([c + Vector2(r * 0.95, 0), c + Vector2(r * 0.55, -r * 0.35), c + Vector2(r * 0.55, r * 0.35)])
		_:
			_poly([c + Vector2(0, -r * 0.5), c + Vector2(r * 0.5, 0), c + Vector2(0, r * 0.5), c + Vector2(-r * 0.5, 0)])


func _poly(points: Array, fill: Color = color) -> void:
	draw_colored_polygon(PackedVector2Array(points), fill)
