class_name KitButton
extends Button
## A button that is one painted kit sprite (the chunky gold PLAY or BATTLE
## plate, its label painted in). It breathes a soft glow, dips on press and
## grows a little on hover. Use KitButton.make(), which falls back to a
## GlowButton when the art is missing.

var art: Texture2D
var still: bool = false
var _time: float = 0.0


static func make(art_name: String, label_text: String, face: Color, font_size: int, reduce_motion: bool) -> Button:
	var texture := UiKit.texture(art_name)
	if texture == null:
		return GlowButton.new().setup(label_text, face, font_size, reduce_motion)
	var button := KitButton.new()
	button.art = texture
	button.still = reduce_motion
	button.tooltip_text = label_text.capitalize()
	return button


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, empty)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if art == null:
		return
	var box := UiKit.fit(art, Rect2(Vector2.ZERO, size))
	var grow := 1.0
	if is_pressed():
		grow = 0.95
	elif is_hovered():
		grow = 1.03
	box = box.grow_individual(box.size.x * (grow - 1.0) * 0.5, box.size.y * (grow - 1.0) * 0.5, box.size.x * (grow - 1.0) * 0.5, box.size.y * (grow - 1.0) * 0.5)
	var glow := 0.25 if still else 0.22 + 0.12 * sin(_time * 2.4)
	var c := box.get_center()
	for i in 3:
		var r := Vector2(box.size.x * (0.42 + i * 0.05), box.size.y * (0.42 + i * 0.07))
		_ellipse(c, r, Color(1.0, 0.85, 0.35, glow * (0.4 - i * 0.12)))
	draw_texture_rect(art, box, false)


func _ellipse(c: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 36:
		var a := TAU * i / 36.0
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)
