class_name OrnateStyle
extends StyleBox
## The menus' panel and button look (bright arena palette): a rounded body with a vertical gradient,
## a dark outer rim, a metallic gold border with a light top edge and a darker
## bottom edge (so it reads as bevelled), an inner highlight line, an optional
## coloured glow and a soft drop shadow.
##
## Drawn with RenderingServer polygons, so it works on the Compatibility
## renderer and the web build. Use it anywhere a StyleBox goes.

var top_color: Color = Color("f7e7c0")
var bottom_color: Color = Color("e9cf98")
var border_color: Color = Color("f0a92e")
var border_width: float = 2.0
## The crisp dark-ink outline around everything.
var rim_color: Color = Color("2b241b")
var rim_width: float = 2.5
var radius: float = 14.0
## Inner highlight along the top (0 hides it).
var shine: float = 0.18
var glow_color: Color = Color(0, 0, 0, 0)
var glow_size: float = 0.0
var shadow_size: float = 6.0
var shadow_offset: Vector2 = Vector2(0, 4)


static func make(top: Color, bottom: Color, border: Color, width: float = 2.0, corner: float = 14.0) -> OrnateStyle:
	var style := OrnateStyle.new()
	style.top_color = top
	style.bottom_color = bottom
	style.border_color = border
	style.border_width = width
	style.radius = corner
	style.set_content_margin_all(14)
	return style


func with_glow(color: Color, size: float) -> OrnateStyle:
	glow_color = color
	glow_size = size
	return self


func with_margins(horizontal: float, vertical: float) -> OrnateStyle:
	content_margin_left = horizontal
	content_margin_right = horizontal
	content_margin_top = vertical
	content_margin_bottom = vertical
	return self


func copy() -> OrnateStyle:
	var style := OrnateStyle.new()
	style.top_color = top_color
	style.bottom_color = bottom_color
	style.border_color = border_color
	style.border_width = border_width
	style.rim_color = rim_color
	style.rim_width = rim_width
	style.radius = radius
	style.shine = shine
	style.glow_color = glow_color
	style.glow_size = glow_size
	style.shadow_size = shadow_size
	style.shadow_offset = shadow_offset
	style.content_margin_left = content_margin_left
	style.content_margin_right = content_margin_right
	style.content_margin_top = content_margin_top
	style.content_margin_bottom = content_margin_bottom
	return style


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var ci := to_canvas_item
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	# Shadow and glow: a few soft, widening layers.
	if shadow_size > 0.0:
		for i in 3:
			var grow := shadow_size * (i + 1) / 3.0
			_fill(ci, rect.grow(grow * 0.5).grow_individual(0, 0, 0, 0), r + grow * 0.5, Color(0, 0, 0, 0.16 / (i + 1)), shadow_offset)
	if glow_size > 0.0 and glow_color.a > 0.0:
		for i in 4:
			var grow := glow_size * (i + 1) / 4.0
			_fill(ci, rect.grow(grow), r + grow, Color(glow_color, glow_color.a * 0.32 / (i + 1)))
	# Dark rim, then the gold border as a gradient (light top, dark bottom).
	_fill(ci, rect, r, rim_color)
	var gold := rect.grow(-rim_width)
	if border_width > 0.0:
		_gradient(ci, gold, r - rim_width, border_color.lightened(0.35), border_color.darkened(0.2))
	var body := gold.grow(-border_width)
	_gradient(ci, body, maxf(r - rim_width - border_width, 0.0), top_color, bottom_color)
	if shine > 0.0 and body.size.y > 12.0:
		var band := Rect2(body.position + Vector2(2, 2), Vector2(body.size.x - 4, minf(body.size.y * 0.42, 40.0)))
		_gradient(ci, band, maxf(r - border_width - 3.0, 0.0), Color(1, 1, 1, shine), Color(1, 1, 1, 0.0))


func _get_draw_rect(rect: Rect2) -> Rect2:
	return rect.grow(maxf(glow_size, shadow_size + shadow_offset.length()))


static func _rounded_points(rect: Rect2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	r = clampf(r, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var steps := 6 if r > 1.0 else 1
	var corners := [
		[rect.position + Vector2(r, r), PI],
		[Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5],
		[rect.end - Vector2(r, r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
	]
	for corner: Array in corners:
		var center: Vector2 = corner[0]
		var start: float = corner[1]
		for i in steps + 1:
			var a := start + PI * 0.5 * i / steps
			points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


static func _fill(ci: RID, rect: Rect2, r: float, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points := _rounded_points(Rect2(rect.position + offset, rect.size), r)
	RenderingServer.canvas_item_add_polygon(ci, points, PackedColorArray([color]))


static func _gradient(ci: RID, rect: Rect2, r: float, top: Color, bottom: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var points := _rounded_points(rect, r)
	var colors := PackedColorArray()
	for p in points:
		colors.append(top.lerp(bottom, clampf((p.y - rect.position.y) / rect.size.y, 0.0, 1.0)))
	RenderingServer.canvas_item_add_polygon(ci, points, colors)
