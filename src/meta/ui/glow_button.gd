class_name GlowButton
extends Button
## A large call-to-action button (PLAY, BATTLE): an ornate gold face with a
## pulsing glow and a light sweep that crosses it every few seconds. With
## reduce motion the glow is steady and the sweep is off.

var color: Color = MenuTheme.TROPHY
var still: bool = false
var _time: float = 0.0
var _normal: OrnateStyle
var _hover: OrnateStyle


func setup(label_text: String, face: Color = MenuTheme.TROPHY, font_size: int = MenuTheme.FONT_HUGE + 6, reduce_motion: bool = false) -> GlowButton:
	text = label_text
	color = face
	still = reduce_motion
	add_theme_font_size_override("font_size", font_size)
	var dark_text := face.get_luminance() > 0.55
	MenuTheme.style_button(self, face, Color(0.2, 0.1, 0.02) if dark_text else Color.WHITE, MenuTheme.GOLD_LIGHT)
	_normal = MenuTheme.button_ornate(face, false, MenuTheme.GOLD_LIGHT)
	_normal.border_width = 4.0
	_normal.radius = 18.0
	_normal.shine = 0.35
	_normal.with_glow(Color(face.lightened(0.3), 0.9), 14.0)
	_hover = _normal.copy()
	_hover.top_color = _hover.top_color.lightened(0.12)
	add_theme_stylebox_override("normal", _normal)
	add_theme_stylebox_override("hover", _hover)
	var down := _normal.copy()
	down.shine = 0.1
	down.shadow_size = 2.0
	down.top_color = face.darkened(0.05)
	add_theme_stylebox_override("pressed", down)
	if dark_text:
		add_theme_constant_override("outline_size", 0)
	else:
		add_theme_constant_override("outline_size", 8)
		add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.0, 0.9))
	return self


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	var pulse := 0.55 + 0.45 * (0.5 + 0.5 * sin(_time * 2.6))
	_normal.glow_color.a = pulse
	_hover.glow_color.a = pulse
	queue_redraw()


func _draw() -> void:
	if still:
		return
	# A slanted light band sweeping left to right every 3.5 s.
	var cycle := fmod(_time, 3.5) / 1.1
	if cycle > 1.0:
		return
	var rect := Rect2(Vector2(6, 6), size - Vector2(12, 12))
	var x := lerpf(-size.y, size.x + size.y, cycle)
	var w := size.y * 0.45
	var band := PackedVector2Array([Vector2(x, rect.position.y), Vector2(x + w, rect.position.y),
		Vector2(x + w - size.y * 0.5, rect.end.y), Vector2(x - size.y * 0.5, rect.end.y)])
	var clip := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for poly in Geometry2D.intersect_polygons(band, clip):
		draw_colored_polygon(poly, Color(1, 1, 0.9, 0.28))
