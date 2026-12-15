class_name PlayerAvatar
extends Control
## The player's portrait in the arena's top bar: a gold-framed tile with a
## drawn hooded warden and a blue level shield. Original drawn art.

var level: int = 1:
	set(value):
		level = value
		if _level_label != null:
			_level_label.text = str(value)

var _level_label: Label


func _init(size_px: float = 76.0) -> void:
	name = "PlayerAvatar"
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label = UiTheme.make_label("1", 16, Color.WHITE)
	_level_label.name = "Level"
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_level_label)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _level_label != null:
		var s := size.x * 0.34
		_level_label.size = Vector2(s, s)
		_level_label.position = Vector2(size.x - s * 0.85, size.y - s * 0.95)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	_round_rect(rect, Color(0.42, 0.26, 0.1))
	_round_rect(rect.grow(-3), Color(0.98, 0.78, 0.32))
	_round_rect(rect.grow(-7), Color(0.33, 0.58, 0.86))
	var c := size * Vector2(0.5, 0.56)
	var r := size.x * 0.5
	# Shoulders and cloak.
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, r * 0.85), c + Vector2(-r * 0.6, r * 0.25), c + Vector2(0, r * 0.05),
		c + Vector2(r * 0.6, r * 0.25), c + Vector2(r * 0.75, r * 0.85)]), Color(0.22, 0.42, 0.3))
	# Hood, face and eyes.
	draw_circle(c + Vector2(0, -r * 0.2), r * 0.42, Color(0.22, 0.42, 0.3))
	draw_circle(c + Vector2(0, -r * 0.12), r * 0.28, Color(0.98, 0.8, 0.62))
	draw_rect(Rect2(c + Vector2(-r * 0.3, -r * 0.5), Vector2(r * 0.6, r * 0.2)), Color(0.22, 0.42, 0.3))
	for x: float in [-0.11, 0.11]:
		draw_circle(c + Vector2(r * x, -r * 0.12), r * 0.045, Color(0.15, 0.1, 0.08))
	# Gold clasp.
	draw_circle(c + Vector2(0, r * 0.25), r * 0.08, Color(1.0, 0.8, 0.3))
	var frame := ArenaSkin.texture("avatar_frame")
	if frame != null:
		draw_texture_rect(frame, Rect2(Vector2.ZERO, size), false)
	# Level shield in the corner.
	var s := size.x * 0.34
	var o := Vector2(size.x - s * 0.85, size.y - s * 0.95)
	var shield := PackedVector2Array([o, o + Vector2(s, 0), o + Vector2(s, s * 0.6), o + Vector2(s * 0.5, s), o + Vector2(0, s * 0.6)])
	draw_colored_polygon(shield, Color(0.16, 0.36, 0.72))
	draw_polyline(shield + PackedVector2Array([shield[0]]), Color(0.98, 0.82, 0.4), 2.0, true)


func _round_rect(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(rect.size.x * 0.18))
	style.anti_aliasing = true
	draw_style_box(style, rect)
