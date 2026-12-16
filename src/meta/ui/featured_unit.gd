class_name FeaturedUnit
extends Control
## The lobby's hero display: one of the player's deck units, large, standing
## on a glowing rune circle with a gentle idle breath. Painted art
## (UnitArt "down" view) when the unit has it, otherwise its card portrait.
## Arrows step through the deck; tapping the unit emits `pressed`.

signal pressed(card_id: String)

var registry: CardRegistry
var deck: PackedStringArray = []
var index: int = 0
var still: bool = false
var _time: float = 0.0
var _plate: Label
var _rarity: Label


func setup(card_registry: CardRegistry, deck_ids: PackedStringArray, reduce_motion: bool) -> FeaturedUnit:
	registry = card_registry
	deck = deck_ids
	still = reduce_motion
	name = "FeaturedUnit"
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(300, 330)
	for side: String in ["left", "right"]:
		var arrow := Button.new()
		arrow.name = "Prev" if side == "left" else "Next"
		arrow.custom_minimum_size = Vector2(52, 52)
		arrow.tooltip_text = "Previous unit" if side == "left" else "Next unit"
		MenuTheme.style_button(arrow, MenuTheme.PANEL_LIGHT)
		var icon := MenuIcon.new(side, MenuTheme.GOLD_LIGHT, 24)
		arrow.add_child(icon)
		MenuTheme.center(icon)
		arrow.pressed.connect(step.bind(-1 if side == "left" else 1))
		add_child(arrow)
	_plate = MenuTheme.title("", MenuTheme.FONT_TITLE)
	_plate.name = "UnitName"
	_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate)
	_rarity = MenuTheme.label("", MenuTheme.FONT_SMALL - 2)
	_rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rarity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rarity)
	resized.connect(_layout)
	_refresh()
	return self


func card_id() -> String:
	return deck[index] if index < deck.size() else ""


func step(direction: int) -> void:
	if deck.is_empty():
		return
	index = posmod(index + direction, deck.size())
	_refresh()
	if not still:
		modulate.a = 0.3
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _refresh() -> void:
	var card := registry.get_card(card_id())
	_plate.text = str(card.get("name", ""))
	var rarity := str(card.get("rarity", ""))
	_rarity.text = "%s  ·  %s" % [rarity.to_upper(), str(card.get("faction", "")).to_upper()]
	_rarity.add_theme_color_override("font_color", Color.WHITE)
	_rarity.add_theme_constant_override("outline_size", 5)
	_rarity.add_theme_color_override("font_outline_color", MenuTheme.INK)
	queue_redraw()


func _layout() -> void:
	var prev := get_node("Prev") as Control
	var next := get_node("Next") as Control
	prev.position = Vector2(0, size.y * 0.45)
	next.position = Vector2(size.x - next.size.x, size.y * 0.45)
	_plate.size = Vector2(size.x, 34)
	_plate.position = Vector2(0, size.y - 52)
	_rarity.size = Vector2(size.x, 20)
	_rarity.position = Vector2(0, size.y - 20)


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed():
		pressed.emit(card_id())
		accept_event()


func _draw() -> void:
	var id := card_id()
	if id.is_empty():
		return
	var faction_color := MenuTheme.faction_color(str(registry.get_card(id).get("faction", "")))
	var feet := Vector2(size.x * 0.5, size.y - 66)
	# Rune circle: glow, two rings and a slowly turning dashed ring.
	for i in 4:
		_ellipse(feet, Vector2(120 + i * 12, 30 + i * 4), Color(faction_color.lightened(0.3), 0.1 - i * 0.02))
	_ellipse(feet, Vector2(108, 26), Color(MenuTheme.INK, 0.35))
	_ring(feet, Vector2(108, 26), Color(MenuTheme.GOLD_LIGHT, 0.85), 2.5, 0.0, 1)
	_ring(feet, Vector2(86, 20), Color(faction_color.lightened(0.4), 0.8), 2.0, _time * 0.4, 12)
	# Light column behind the figure.
	var column := PackedVector2Array([feet + Vector2(-70, 0), feet + Vector2(70, 0), feet + Vector2(30, -260), feet + Vector2(-30, -260)])
	draw_polygon(column, PackedColorArray([Color(faction_color, 0.22), Color(faction_color, 0.22), Color(faction_color, 0.0), Color(faction_color, 0.0)]))
	var breath := 0.0 if still else sin(_time * 2.2)
	if UnitArt.has_art(id):
		var texture := UnitArt.texture(id, "down")
		# The art's feet sit at BASELINE on a CANVAS square.
		var h := 300.0 * (1.0 + breath * 0.012)
		var w := 300.0 * (1.0 - breath * 0.006)
		var scale_factor := h / UnitArt.CANVAS
		var origin := feet - Vector2(w * 0.5, UnitArt.BASELINE * scale_factor) + Vector2(0, -2)
		_ellipse(feet + Vector2(0, -1), Vector2(46, 10), Color(0, 0, 0, 0.45))
		draw_texture_rect(texture, Rect2(origin, Vector2(w, h)), false)
	else:
		var picture := CardPortraits.get_portrait(id)
		if picture != null:
			var side := 230.0
			var bob := breath * 4.0
			var rect := Rect2(feet - Vector2(side * 0.5, side + 12 + bob), Vector2(side, side))
			draw_circle(rect.get_center(), side * 0.48, Color(faction_color.darkened(0.6), 0.6))
			draw_texture_rect(picture, rect, false)


func _ellipse(c: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)


func _ring(c: Vector2, radii: Vector2, color: Color, width: float, turn: float, dashes: int) -> void:
	var segments := 48
	for i in segments:
		if dashes > 1 and (i * dashes / segments) % 2 == 1:
			continue
		var a0 := turn + TAU * i / segments
		var a1 := turn + TAU * (i + 1) / segments
		draw_line(c + Vector2(cos(a0) * radii.x, sin(a0) * radii.y), c + Vector2(cos(a1) * radii.x, sin(a1) * radii.y), color, width, true)
