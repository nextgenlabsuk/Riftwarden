class_name CardTile
extends Control
## A card in the collection, deck or shop: rarity border, faction portrait
## placeholder with emblem and monogram, name and rarity strip.
## Legendary and Epic borders glow; locked cards are dimmed with a lock tag.

signal pressed(card_id: String)

var card_id: String = ""
var card: Dictionary = {}
var locked: bool = false:
	set(value):
		locked = value
		queue_redraw()
var highlighted: bool = false:
	set(value):
		highlighted = value
		queue_redraw()
## Optional text drawn in a gold tag at the top (for example "Rank 1" or a
## deck slot number).
var tag: String = ""
var _pulse: float = 0.0


func setup(card_data: Dictionary, tile_size: Vector2 = Vector2(150, 200)) -> CardTile:
	card = card_data
	card_id = str(card_data.get("id", ""))
	custom_minimum_size = tile_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = str(card.get("name", ""))
	var emblem := FactionEmblem.new(str(card.get("faction", "")), tile_size.x * 0.3)
	emblem.name = "Emblem"
	add_child(emblem)
	resized.connect(_layout)
	_layout()
	return self


func _layout() -> void:
	var emblem := get_node_or_null("Emblem") as Control
	if emblem != null:
		var s := size.x * 0.26
		emblem.size = Vector2(s, s)
		emblem.position = Vector2(size.x - s - 8, 8)


func _process(delta: float) -> void:
	if highlighted:
		_pulse += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var released := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		released = mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed
	elif event is InputEventScreenTouch:
		released = not (event as InputEventScreenTouch).pressed
	if released:
		pressed.emit(card_id)
		accept_event()


func _draw() -> void:
	var rarity := str(card.get("rarity", ""))
	var faction := str(card.get("faction", ""))
	var rarity_color := MenuTheme.rarity_color(rarity)
	var faction_color := MenuTheme.faction_color(faction)
	var rect := Rect2(Vector2.ZERO, size)
	var font := get_theme_default_font()

	# Glow behind Epic and Legendary borders.
	if rarity == "Legendary" or rarity == "Epic" or highlighted:
		var glow := rarity_color if not highlighted else MenuTheme.GOLD_LIGHT
		var strength := 0.35 + (0.25 * sin(_pulse * 5.0) if highlighted else 0.0)
		for i in 3:
			_rounded(rect.grow(2.0 + i * 2.0), Color(glow, strength / (i + 1)), 14.0 + i * 2.0)
	_rounded(rect, rarity_color.darkened(0.15), 12.0)
	var inner := rect.grow(-(5.0 if rarity == "Legendary" else 4.0 if rarity == "Epic" else 3.0))
	_rounded(inner, MenuTheme.PANEL_DARK, 9.0)

	# Portrait placeholder: faction gradient, light rays and a monogram.
	var portrait := Rect2(inner.position + Vector2(4, 4), Vector2(inner.size.x - 8, inner.size.y * 0.66))
	var top := faction_color.darkened(0.15)
	var bottom := faction_color.darkened(0.7)
	var steps := 12
	for i in steps:
		var band := Rect2(portrait.position + Vector2(0, portrait.size.y * i / steps),
			Vector2(portrait.size.x, portrait.size.y / steps + 1))
		draw_rect(band, top.lerp(bottom, float(i) / steps))
	var center := portrait.get_center() + Vector2(0, 6)
	draw_circle(center, portrait.size.x * 0.32, Color(faction_color.lightened(0.3), 0.18))
	var monogram := _monogram(str(card.get("name", "")))
	var mono_size := int(portrait.size.x * 0.3)
	var mono_width := font.get_string_size(monogram, HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size).x
	draw_string_outline(font, center + Vector2(-mono_width * 0.5, mono_size * 0.35), monogram,
		HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size, 6, Color(0, 0, 0, 0.5))
	draw_string(font, center + Vector2(-mono_width * 0.5, mono_size * 0.35), monogram,
		HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size, Color(1, 1, 1, 0.92))

	# Name and rarity strip.
	var name_size := MenuTheme.FONT_SMALL if size.x >= 130 else 13
	var card_name := str(card.get("name", ""))
	while name_size > 10 and font.get_string_size(card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > inner.size.x - 8:
		name_size -= 1
	var name_y := portrait.end.y + name_size + 6
	draw_string(font, Vector2(inner.position.x, name_y), str(card.get("name", "")),
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, name_size, MenuTheme.TEXT)
	var strip := Rect2(inner.position.x + 10, inner.end.y - 14, inner.size.x - 20, 6)
	_rounded(strip, rarity_color, 3.0)
	draw_string(font, Vector2(inner.position.x, strip.position.y - 4), rarity.to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 11, Color(rarity_color.lightened(0.3), 0.9))

	if not tag.is_empty():
		var tag_width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
		var tag_rect := Rect2(inner.position + Vector2(6, 6), Vector2(tag_width, 20))
		_rounded(tag_rect, Color(0.08, 0.07, 0.05, 0.85), 8.0)
		draw_string(font, tag_rect.position + Vector2(7, 15), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MenuTheme.GOLD_LIGHT)

	if locked:
		_rounded(rect, Color(0.02, 0.02, 0.03, 0.62), 12.0)
		var pill := Rect2(size.x * 0.5 - 38, portrait.get_center().y - 13, 76, 26)
		_rounded(pill, Color(0.05, 0.05, 0.07, 0.95), 13.0)
		draw_string(font, Vector2(pill.position.x, pill.position.y + 18), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 13, MenuTheme.TEXT_DIM)


func _rounded(rect: Rect2, color: Color, radius: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(radius))
	style.anti_aliasing = true
	draw_style_box(style, rect)


static func _monogram(card_name: String) -> String:
	var parts := card_name.split(" ", false)
	if parts.size() >= 2:
		return (parts[0].left(1) + parts[1].left(1)).to_upper()
	return card_name.left(2).to_upper()
