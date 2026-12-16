class_name CardTile
extends Control
## A card in the collection, deck or shop: rarity border, the character's
## portrait (CardPortraits; a monogram when none) over a faction backdrop with
## its emblem, name and rarity strip.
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
## Collection level shown as a "Lv N" pill; 0 hides it.
var level: int = 0
## Spare copies and copies needed for the next level; needed 0 means max.
var copies: int = 0
var needed: int = 0
## True when the level up is affordable now (copies and gold).
var upgradable: bool = false
## Small strip tiles: no name line, a taller portrait.
var compact: bool = false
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


## Shows the level pill and the copies bar ("12/20") instead of the rarity strip.
func set_level(card_level: int, spare: int, to_next: int, can_upgrade: bool = false) -> CardTile:
	level = card_level
	copies = spare
	needed = to_next
	upgradable = can_upgrade
	queue_redraw()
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
	var frame := OrnateStyle.make(rarity_color.lightened(0.18), rarity_color.darkened(0.55), MenuTheme.GOLD if rarity == "Legendary" else MenuTheme.GOLD_DARK, 1.5, 12.0)
	frame.shadow_size = 4.0
	frame.shine = 0.25
	draw_style_box(frame, rect)
	var inner := rect.grow(-(5.0 if rarity == "Legendary" else 4.0 if rarity == "Epic" else 3.0))
	_rounded(inner, MenuTheme.PANEL_DARK, 9.0)

	# Portrait placeholder: faction gradient, light rays and a monogram.
	var portrait := Rect2(inner.position + Vector2(4, 4), Vector2(inner.size.x - 8, inner.size.y * (0.76 if compact else 0.66)))
	var top := faction_color.darkened(0.15)
	var bottom := faction_color.darkened(0.7)
	var steps := 12
	for i in steps:
		var band := Rect2(portrait.position + Vector2(0, portrait.size.y * i / steps),
			Vector2(portrait.size.x, portrait.size.y / steps + 1))
		draw_rect(band, top.lerp(bottom, float(i) / steps))
	var center := portrait.get_center() + Vector2(0, 6)
	draw_circle(center, portrait.size.x * 0.32, Color(faction_color.lightened(0.3), 0.18))
	var picture := CardPortraits.get_portrait(card_id)
	if picture != null:
		_draw_picture(picture, portrait)
		_draw_after_portrait(font, rect, inner, portrait, rarity, rarity_color)
		return
	var monogram := _monogram(str(card.get("name", "")))
	var mono_size := int(portrait.size.x * 0.3)
	var mono_width := font.get_string_size(monogram, HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size).x
	draw_string_outline(font, center + Vector2(-mono_width * 0.5, mono_size * 0.35), monogram,
		HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size, 6, Color(0, 0, 0, 0.5))
	draw_string(font, center + Vector2(-mono_width * 0.5, mono_size * 0.35), monogram,
		HORIZONTAL_ALIGNMENT_LEFT, -1, mono_size, Color(1, 1, 1, 0.92))

	_draw_after_portrait(font, rect, inner, portrait, rarity, rarity_color)


## The character picture, scaled to fill the portrait's width and anchored
## at the top (head and shoulders), cropped at the bottom.
func _draw_picture(picture: Texture2D, portrait: Rect2) -> void:
	var tex_size := picture.get_size()
	var scale_factor := maxf(portrait.size.x / tex_size.x, portrait.size.y / tex_size.y)
	var shown := portrait.size / scale_factor
	var source := Rect2(Vector2((tex_size.x - shown.x) * 0.5, 0.0), shown)
	draw_texture_rect_region(picture, portrait, source, Color(0.55, 0.55, 0.6, 1.0) if locked else Color.WHITE)


func _draw_after_portrait(font: Font, rect: Rect2, inner: Rect2, portrait: Rect2, rarity: String, rarity_color: Color) -> void:
	# Name and rarity strip (skipped on tiny tiles, where they can't fit).
	if size.x < 90.0 and not compact:
		_draw_overlays(font, rect, inner, portrait)
		return
	var name_size := MenuTheme.FONT_SMALL if size.x >= 130 else 13
	var card_name := str(card.get("name", ""))
	while name_size > 10 and font.get_string_size(card_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > inner.size.x - 8:
		name_size -= 1
	var name_y := portrait.end.y + name_size + 6
	if not compact:
		draw_string(font, Vector2(inner.position.x, name_y), str(card.get("name", "")),
			HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, name_size, MenuTheme.TEXT)
	if level > 0 and not locked:
		_draw_progress(font, inner, rarity_color)
	else:
		var strip := Rect2(inner.position.x + 10, inner.end.y - 14, inner.size.x - 20, 6)
		_rounded(strip, rarity_color, 3.0)
		draw_string(font, Vector2(inner.position.x, strip.position.y - 4), rarity.to_upper(),
			HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 11, Color(rarity_color.lightened(0.3), 0.9))
	if level > 0 and not locked:
		var lv := "Lv %d" % level
		var lv_size := 14 if size.x >= 120 else 12
		var lv_width := font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, lv_size).x + 14
		var lv_rect := Rect2(Vector2(portrait.position.x + 2, portrait.end.y - 24), Vector2(lv_width, 22))
		_rounded(lv_rect, Color(rarity_color.darkened(0.55), 0.95), 8.0)
		draw_string(font, lv_rect.position + Vector2(7, 16), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, lv_size, Color.WHITE)

	_draw_overlays(font, rect, inner, portrait)


func _draw_overlays(font: Font, rect: Rect2, inner: Rect2, portrait: Rect2) -> void:
	# Rarity gem where the portrait meets the name plate.
	if size.x >= 90.0:
		var g := Vector2(portrait.get_center().x, portrait.end.y)
		var gem_color := MenuTheme.rarity_color(str(card.get("rarity", "")))
		var r := 7.0
		draw_colored_polygon(PackedVector2Array([g + Vector2(0, -r - 2), g + Vector2(r + 2, 0), g + Vector2(0, r + 2), g + Vector2(-r - 2, 0)]), MenuTheme.GOLD_DARK)
		draw_colored_polygon(PackedVector2Array([g + Vector2(0, -r), g + Vector2(r, 0), g + Vector2(0, r), g + Vector2(-r, 0)]), gem_color)
		draw_colored_polygon(PackedVector2Array([g + Vector2(0, -r), g + Vector2(r * 0.5, -r * 0.2), g + Vector2(-r * 0.5, -r * 0.2)]), gem_color.lightened(0.55))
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


## Copies bar along the bottom: "12/20", green with an arrow when the level up
## is affordable, "MAX" at the cap.
func _draw_progress(font: Font, inner: Rect2, rarity_color: Color) -> void:
	var bar := Rect2(inner.position.x + 8, inner.end.y - 22, inner.size.x - 16, 16)
	_rounded(bar, Color(0, 0, 0, 0.55), 6.0)
	var ratio := 1.0 if needed <= 0 else clampf(float(copies) / needed, 0.0, 1.0)
	var fill_color := MenuTheme.GOOD if upgradable else (MenuTheme.GOLD if needed > 0 else rarity_color)
	if ratio > 0.0:
		_rounded(Rect2(bar.position, Vector2(maxf(bar.size.x * ratio, 10.0), bar.size.y)), fill_color.darkened(0.15), 6.0)
	var text := "MAX" if needed <= 0 else "%d/%d" % [copies, needed]
	var text_size := 12
	draw_string_outline(font, Vector2(bar.position.x, bar.position.y + 12.5), text, HORIZONTAL_ALIGNMENT_CENTER,
		bar.size.x, text_size, 3, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(bar.position.x, bar.position.y + 12.5), text, HORIZONTAL_ALIGNMENT_CENTER,
		bar.size.x, text_size, Color.WHITE)
	if upgradable:
		# Up arrow at the bar's left end.
		var a := bar.position + Vector2(9, 3)
		draw_colored_polygon(PackedVector2Array([a, a + Vector2(6, 6), a + Vector2(-6, 6)]), Color.WHITE)
		draw_rect(Rect2(a + Vector2(-2, 6), Vector2(4, 5)), Color.WHITE)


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
