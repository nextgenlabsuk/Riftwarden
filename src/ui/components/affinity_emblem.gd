class_name AffinityEmblem
extends Control
## Draws a simple original emblem for an affinity (flame, snowflake, bolt,
## leaf, sun, void ring) over a glowing gradient. Used as the card portrait
## until illustrated Warden portraits arrive.

var affinity: AffinityDefinition


func _init(p_affinity: AffinityDefinition) -> void:
	affinity = p_affinity
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var color := affinity.color
	var rect := Rect2(Vector2.ZERO, size)
	# Radial glow: concentric circles from dark rim to bright centre.
	draw_rect(rect, color.darkened(0.65))
	var center := size * 0.5
	var reach := size.length() * 0.5
	for i in 10:
		var t := 1.0 - float(i) / 10.0
		draw_circle(center, reach * t, color.darkened(0.6 - 0.45 * (1.0 - t)).lerp(color.lightened(0.2), (1.0 - t) * 0.6))
	var s := minf(size.x, size.y) * 0.36
	var ink := Color(1.0, 0.97, 0.88)
	var shadow := Color(0.1, 0.05, 0.02, 0.45)
	for pass_index in 2:
		var offset := Vector2(2, 3) if pass_index == 0 else Vector2.ZERO
		var c := shadow if pass_index == 0 else ink
		_draw_symbol(center + offset, s, c)


func _draw_symbol(c: Vector2, s: float, ink: Color) -> void:
	match affinity.id:
		&"flame":
			var outer := PackedVector2Array([
				c + Vector2(0, -s), c + Vector2(s * 0.45, -s * 0.2), c + Vector2(s * 0.55, s * 0.35),
				c + Vector2(0, s * 0.8), c + Vector2(-s * 0.55, s * 0.35), c + Vector2(-s * 0.3, -s * 0.15),
				c + Vector2(-s * 0.1, s * 0.05)])
			draw_colored_polygon(outer, ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.15), c + Vector2(s * 0.25, s * 0.35), c + Vector2(0, s * 0.6), c + Vector2(-s * 0.25, s * 0.35)]), affinity.color)
		&"frost":
			for i in 6:
				var dir := Vector2.from_angle(TAU * i / 6.0 - PI / 2.0)
				draw_line(c, c + dir * s, ink, s * 0.12)
				var mid := c + dir * s * 0.6
				draw_line(mid, mid + dir.rotated(0.7) * s * 0.3, ink, s * 0.08)
				draw_line(mid, mid + dir.rotated(-0.7) * s * 0.3, ink, s * 0.08)
		&"storm":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.15, -s), c + Vector2(-s * 0.45, s * 0.1), c + Vector2(-s * 0.02, s * 0.1),
				c + Vector2(-s * 0.2, s), c + Vector2(s * 0.45, -s * 0.15), c + Vector2(s * 0.03, -s * 0.15)]), ink)
		&"nature":
			var leaf := PackedVector2Array()
			for i in 24:
				var t := float(i) / 23.0
				var y := lerpf(-s, s, t)
				var w := sin(t * PI) * s * 0.55
				leaf.append(c + Vector2(w, y))
			for i in range(23, -1, -1):
				var t := float(i) / 23.0
				leaf.append(c + Vector2(-sin(t * PI) * s * 0.55, lerpf(-s, s, t)))
			draw_colored_polygon(leaf, ink)
			draw_line(c + Vector2(0, -s * 0.8), c + Vector2(0, s * 1.05), affinity.color.darkened(0.3), s * 0.08)
		&"light":
			draw_circle(c, s * 0.42, ink)
			for i in 12:
				var dir := Vector2.from_angle(TAU * i / 12.0)
				draw_line(c + dir * s * 0.55, c + dir * s * (0.95 if i % 2 == 0 else 0.78), ink, s * 0.1)
		_:
			draw_arc(c, s * 0.75, 0.0, TAU, 40, ink, s * 0.16)
			draw_circle(c, s * 0.25, ink)
