class_name ArenaSlot
extends Area2D
## One interactive tile of the player's 5×3 grid on ArenaMap.
##
## The slot is centred on its JSON coordinates. It draws a placeholder stone
## pad until ArenaMap hands it textures, and reports taps through `pressed`.
## A unit node can be parked on it with place_unit(); merging and summoning
## rules live in the card engine, not here.

signal pressed(slot: ArenaSlot)

var slot_id: String = ""
var row: int = 0
var col: int = 0
var tile_size: float = 112.0
var empty_texture: Texture2D = null
var selected_texture: Texture2D = null
var show_label: bool = true
var occupant: Node2D = null

var selected: bool = false:
	set(value):
		if selected == value:
			return
		selected = value
		queue_redraw()

var hovered: bool = false:
	set(value):
		if hovered == value:
			return
		hovered = value
		queue_redraw()

var _shape: CollisionShape2D = null


## Sets up the slot from one entry of grid_config.slots.
func configure(data: Dictionary, size_px: float) -> void:
	slot_id = str(data.get("id", ""))
	row = int(data.get("row", 0))
	col = int(data.get("col", 0))
	tile_size = size_px
	position = Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0)))
	name = slot_id if not slot_id.is_empty() else "slot_%d_%d" % [row, col]
	input_pickable = true
	if _shape == null:
		_shape = CollisionShape2D.new()
		_shape.name = "Shape"
		add_child(_shape)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(tile_size, tile_size)
	_shape.shape = rect
	queue_redraw()


func _ready() -> void:
	mouse_entered.connect(func() -> void: hovered = true)
	mouse_exited.connect(func() -> void: hovered = false)


func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		press()
		get_viewport().set_input_as_handled()


## Emits `pressed`, as a tap on the slot would.
func press() -> void:
	pressed.emit(self)


## The slot's area in the parent's (map) coordinates.
func get_rect() -> Rect2:
	return Rect2(position - Vector2(tile_size, tile_size) * 0.5, Vector2(tile_size, tile_size))


func is_empty() -> bool:
	return occupant == null or not is_instance_valid(occupant)


## Parks a unit node on the slot's centre. Returns false if it is taken.
func place_unit(unit: Node2D) -> bool:
	if not is_empty():
		return false
	occupant = unit
	if unit.get_parent() != null:
		unit.reparent(self, false)
	else:
		add_child(unit)
	unit.position = Vector2.ZERO
	return true


## Removes and returns the parked unit (still alive; the caller decides).
func take_unit() -> Node2D:
	var unit := occupant
	occupant = null
	if unit != null and is_instance_valid(unit) and unit.get_parent() == self:
		remove_child(unit)
	return unit


func _draw() -> void:
	var half := tile_size * 0.5
	var rect := Rect2(-half, -half, tile_size, tile_size)
	var texture: Texture2D = selected_texture if selected and selected_texture != null else empty_texture
	if texture != null:
		draw_texture_rect(texture, rect, false)
		if selected and selected_texture == null:
			_draw_selection_ring(rect)
	else:
		_draw_placeholder(rect)
	if hovered and not selected:
		draw_rect(rect.grow(-4.0), Color(1, 1, 1, 0.18), true)
	if show_label:
		var font := ThemeDB.fallback_font
		var text := "%d,%d" % [row, col]
		draw_string(font, Vector2(-half, half - 10.0), text, HORIZONTAL_ALIGNMENT_CENTER, tile_size, 16, Color(0.17, 0.14, 0.11, 0.55))


func _draw_placeholder(rect: Rect2) -> void:
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color("#a39a8a")
	outer.set_corner_radius_all(14)
	outer.border_color = Color("#2b241b")
	outer.set_border_width_all(3)
	outer.draw(get_canvas_item(), rect.grow(-3.0))
	var inner := StyleBoxFlat.new()
	inner.bg_color = Color("#8ac946") if not selected else Color("#a7e3f5")
	inner.set_corner_radius_all(8)
	inner.draw(get_canvas_item(), rect.grow(-16.0))
	if selected:
		_draw_selection_ring(rect)


func _draw_selection_ring(rect: Rect2) -> void:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color("#57c4e5")
	ring.set_border_width_all(5)
	ring.set_corner_radius_all(14)
	ring.draw(get_canvas_item(), rect.grow(1.0))
