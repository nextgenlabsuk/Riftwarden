class_name ChestView
extends Control
## A drawn chest (original art): Bronze, Gold, or a faction chest in its
## faction colours with the faction emblem on the lid. `open` draws the lid
## raised with light spilling out.

var chest_type: String = ChestSystem.BRONZE
var open: bool = false:
	set(value):
		open = value
		queue_redraw()


func _init(type: String = ChestSystem.BRONZE, size_px: float = 96.0) -> void:
	chest_type = type
	custom_minimum_size = Vector2(size_px, size_px * 0.85)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var faction := ChestSystem.faction_of(chest_type)
	if not faction.is_empty() and UiKit.chest(chest_type) == null:
		var emblem := FactionEmblem.new(faction, custom_minimum_size.x * 0.3)
		emblem.name = "Emblem"
		add_child(emblem)
		resized.connect(_place_emblem)
		_place_emblem.call_deferred()


func _place_emblem() -> void:
	var emblem := get_node_or_null("Emblem") as Control
	if emblem == null:
		return
	var w := maxf(size.x, custom_minimum_size.x)
	var h := maxf(size.y, custom_minimum_size.y)
	var s := w * 0.3
	emblem.size = Vector2(s, s)
	emblem.position = Vector2(w * 0.5 - s * 0.5, h * (0.0 if open else 0.2))


static func chest_color(type: String) -> Color:
	match type:
		ChestSystem.BRONZE:
			return Color(0.78, 0.5, 0.26)
		ChestSystem.GOLD:
			return Color(1.0, 0.8, 0.3)
	return MenuTheme.faction_color(ChestSystem.faction_of(type))


func _draw() -> void:
	var art := UiKit.chest(chest_type)
	if art != null and not open:
		draw_texture_rect(art, UiKit.fit(art, Rect2(Vector2.ZERO, size)), false)
		return
	var w := size.x
	var h := size.y
	var color := chest_color(chest_type)
	var trim := MenuTheme.GOLD_LIGHT if chest_type != ChestSystem.BRONZE else Color(0.9, 0.7, 0.45)
	var body := Rect2(w * 0.1, h * 0.45, w * 0.8, h * 0.5)
	if open:
		# Light from inside.
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.18, h * 0.47), Vector2(w * 0.82, h * 0.47),
			Vector2(w, 0), Vector2(0, 0)]), Color(1.0, 0.92, 0.6, 0.35))
	draw_rect(Rect2(body.position + Vector2(3, 4), body.size), Color(0, 0, 0, 0.35))
	draw_rect(body, color.darkened(0.25))
	draw_rect(Rect2(body.position, Vector2(body.size.x, body.size.y * 0.18)), color.darkened(0.45))
	for x: float in [0.25, 0.75]:
		draw_rect(Rect2(w * 0.1 + body.size.x * x - w * 0.035, body.position.y, w * 0.07, body.size.y), trim.darkened(0.15))
	var lid_y := h * (0.12 if open else 0.2)
	var lid := Rect2(w * 0.08, lid_y, w * 0.84, h * 0.3)
	if open:
		lid = Rect2(w * 0.1, h * 0.02, w * 0.8, h * 0.22)
	draw_rect(lid, color)
	draw_rect(Rect2(lid.position.x, lid.end.y - lid.size.y * 0.2, lid.size.x, lid.size.y * 0.2), color.darkened(0.3))
	for x: float in [0.25, 0.75]:
		draw_rect(Rect2(lid.position.x + lid.size.x * x - w * 0.035, lid.position.y, w * 0.07, lid.size.y), trim)
	if not open:
		var latch := Rect2(w * 0.44, h * 0.42, w * 0.12, h * 0.16)
		draw_rect(latch, trim)
		draw_rect(latch.grow(-w * 0.025), color.darkened(0.5))
