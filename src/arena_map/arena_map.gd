class_name ArenaMap
extends Node2D
## A 2D portrait arena laid out from an arena JSON file (data/arenas/).
##
## At runtime the script reads the JSON and:
##   - builds the EnemyPath (Path2D) curve from enemy_path.waypoints,
##   - spawns one ArenaSlot per entry of grid_config.slots (5×3 = 15),
##   - places SpawnPoint (portal) and GoalPoint (gate) on the path ends,
##   - draws simple placeholder shapes for grass, courtyard, cobble path,
##     stone border, portal, gate, hearts and the UI zones.
## Every placeholder is replaced by the matching texture in the "Art" export
## group as soon as one is assigned, so art can be dropped in from the
## Inspector without code changes. Coordinates are the JSON's pixels, with the
## map's origin at the top-left of the 720×1280 portrait viewport.
##
## Texture orientation: path_straight_texture runs left to right and is tiled
## along each segment (rotated for vertical runs). path_corner_texture is the
## corner that joins the bottom edge to the right edge (a ┌ turn); it is
## rotated for the other corners. border_texture runs left to right too.

signal slot_pressed(slot: ArenaSlot)
signal selection_changed(slot: ArenaSlot)
signal map_loaded

const DEFAULT_MAP: String = "res://data/arenas/enchanted_courtyard.json"
## Directions the corner texture joins before rotation: down and right.
const GRASS_OVERDRAW: float = 2000.0
const CORNER_BASE_DIRS: Array[Vector2] = [Vector2.DOWN, Vector2.RIGHT]

@export_file("*.json") var map_json_path: String = DEFAULT_MAP
## Fit the whole map in the window with the built-in Camera2D. Turn off when
## the map sits inside another scene that has its own camera.
@export var fit_camera: bool = true

@export_group("Art")
## Tiled behind everything (outside the arena), past the viewport's edges.
@export var grass_texture: Texture2D = null:
	set(value):
		grass_texture = value
		_art_changed()
## Tiled inside the arena frame (legend "background_stone").
@export var courtyard_texture: Texture2D = null:
	set(value):
		courtyard_texture = value
		_art_changed()
## Straight cobble road, running left to right; tiled along the path.
@export var path_straight_texture: Texture2D = null:
	set(value):
		path_straight_texture = value
		_art_changed()
## Cobble road corner joining the bottom and right edges (┌).
@export var path_corner_texture: Texture2D = null:
	set(value):
		path_corner_texture = value
		_art_changed()
## Stone border wall, running left to right; tiled around the arena frame.
## Keep its height equal to border_width so the band is not tiled vertically.
@export var border_texture: Texture2D = null:
	set(value):
		border_texture = value
		_art_changed()
@export var portal_texture: Texture2D = null:
	set(value):
		portal_texture = value
		_art_changed()
@export var gate_texture: Texture2D = null:
	set(value):
		gate_texture = value
		_art_changed()
@export var slot_empty_texture: Texture2D = null:
	set(value):
		slot_empty_texture = value
		_art_changed()
@export var slot_selected_texture: Texture2D = null:
	set(value):
		slot_selected_texture = value
		_art_changed()
@export var heart_texture: Texture2D = null:
	set(value):
		heart_texture = value
		_art_changed()

@export_group("Sizes")
@export var border_width: float = 30.0
@export var portal_size: Vector2 = Vector2(110, 110)
@export var gate_size: Vector2 = Vector2(96, 96)
@export var heart_size: float = 26.0

@export_group("Placeholders")
@export var show_ui_zones: bool = true:
	set(value):
		show_ui_zones = value
		queue_redraw()
## Slot "row,col" labels and the Portal / Gate captions.
@export var show_slot_labels: bool = true:
	set(value):
		show_slot_labels = value
		_art_changed()
@export var show_path_debug: bool = false:
	set(value):
		show_path_debug = value
		queue_redraw()

var map_data: Dictionary = {}
var map_size: Vector2 = Vector2(720, 1280)
var tile_size: float = 112.0
var path_width: float = 64.0
var waypoints: PackedVector2Array = PackedVector2Array()
var ui_zones: Dictionary = {}
var slots: Array[ArenaSlot] = []
var selected_slot: ArenaSlot = null
var hearts: int = 3:
	set(value):
		hearts = maxi(value, 0)
		queue_redraw()
var max_hearts: int = 3

@onready var camera: Camera2D = $Camera
@onready var enemy_path: Path2D = $EnemyPath
@onready var slot_layer: Node2D = $Slots
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal_point: Marker2D = $GoalPoint
@onready var portal_sprite: Sprite2D = $SpawnPoint/PortalSprite
@onready var gate_sprite: Sprite2D = $GoalPoint/GateSprite


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	get_viewport().physics_object_picking = true
	load_map(map_json_path)
	get_viewport().size_changed.connect(_fit_camera)


## Reads an arena JSON file and rebuilds the path, slots and markers.
func load_map(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("ArenaMap: map file not found: %s" % path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("ArenaMap: %s is not a JSON object" % path)
		return false
	map_json_path = path
	apply_map_data(parsed as Dictionary)
	return true


## Rebuilds the map from already-parsed arena data.
func apply_map_data(data: Dictionary) -> void:
	map_data = data
	var viewport: Dictionary = data.get("viewport", {})
	map_size = Vector2(float(viewport.get("width", 720)), float(viewport.get("height", 1280)))
	var grid: Dictionary = data.get("grid_config", {})
	tile_size = float(grid.get("tile_size_px", 112))
	var path_data: Dictionary = data.get("enemy_path", {})
	path_width = float(path_data.get("path_width_px", 64))
	ui_zones.clear()
	var zones: Dictionary = data.get("ui_zones", {})
	for key: Variant in zones:
		var zone: Dictionary = zones[key]
		ui_zones[str(key)] = Rect2(float(zone.get("x", 0)), float(zone.get("y", 0)),
			float(zone.get("width", 0)), float(zone.get("height", 0)))
	var rules: Dictionary = data.get("gameplay_rules_metadata", {})
	max_hearts = int(rules.get("starting_hearts", 3))
	hearts = max_hearts
	_build_path(path_data)
	_build_slots(grid.get("slots", []) as Array)
	_art_changed()
	_fit_camera()
	map_loaded.emit()


func _build_path(path_data: Dictionary) -> void:
	var points: Array = (path_data.get("waypoints", []) as Array).duplicate()
	points.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("index", 0)) < int(b.get("index", 0)))
	waypoints = PackedVector2Array()
	var curve := Curve2D.new()
	for point: Dictionary in points:
		var p := Vector2(float(point.get("x", 0)), float(point.get("y", 0)))
		waypoints.append(p)
		curve.add_point(p)
	enemy_path.curve = curve
	var spawn: Vector2 = waypoints[0] if not waypoints.is_empty() else Vector2.ZERO
	var goal: Vector2 = waypoints[waypoints.size() - 1] if not waypoints.is_empty() else Vector2.ZERO
	var spawn_data: Dictionary = path_data.get("spawn_point", {})
	var goal_data: Dictionary = path_data.get("goal_point", {})
	spawn_point.position = Vector2(float(spawn_data.get("x", spawn.x)), float(spawn_data.get("y", spawn.y)))
	goal_point.position = Vector2(float(goal_data.get("x", goal.x)), float(goal_data.get("y", goal.y)))


func _build_slots(slot_list: Array) -> void:
	selected_slot = null
	for old in slots:
		old.queue_free()
	slots.clear()
	for entry: Variant in slot_list:
		var slot := ArenaSlot.new()
		slot.configure(entry as Dictionary, tile_size)
		slot.pressed.connect(_on_slot_pressed)
		slot_layer.add_child(slot)
		slots.append(slot)


func _on_slot_pressed(slot: ArenaSlot) -> void:
	slot_pressed.emit(slot)
	select_slot(null if selected_slot == slot else slot)


## Highlights one slot (or none) with the selected look.
func select_slot(slot: ArenaSlot) -> void:
	if selected_slot == slot:
		return
	if selected_slot != null and is_instance_valid(selected_slot):
		selected_slot.selected = false
	selected_slot = slot
	if slot != null:
		slot.selected = true
	selection_changed.emit(slot)


func get_slot(row: int, col: int) -> ArenaSlot:
	for slot in slots:
		if slot.row == row and slot.col == col:
			return slot
	return null


func get_slot_by_id(id: String) -> ArenaSlot:
	for slot in slots:
		if slot.slot_id == id:
			return slot
	return null


## The slot under a point in map coordinates, or null. Useful for drag-to-merge.
func slot_at(point: Vector2) -> ArenaSlot:
	for slot in slots:
		if slot.get_rect().has_point(point):
			return slot
	return null


func get_empty_slots() -> Array[ArenaSlot]:
	var result: Array[ArenaSlot] = []
	for slot in slots:
		if slot.is_empty():
			result.append(slot)
	return result


func get_ui_zone(zone_name: String) -> Rect2:
	return ui_zones.get(zone_name, Rect2()) as Rect2


func get_path_length() -> float:
	return enemy_path.curve.get_baked_length() if enemy_path.curve != null else 0.0


## Adds a PathFollow2D at the portal; put an enemy under it and raise
## `progress` (pixels) each frame to walk it to the gate.
func spawn_follower() -> PathFollow2D:
	var follower := PathFollow2D.new()
	follower.loop = false
	follower.rotates = false
	enemy_path.add_child(follower)
	return follower


## Rows of the JSON's tilemap_layout_12x16, kept for reference. The drawing
## uses pixel coordinates instead, because the grid does not line up with them.
func get_tile_layout() -> Array:
	return map_data.get("tilemap_layout_12x16", []) as Array


## Bounds of the playing field: the arena frame plus the whole road.
func get_arena_rect() -> Rect2:
	var rect: Rect2 = get_ui_zone("player_arena_frame")
	var half := path_width * 0.5
	for p in waypoints:
		var road := Rect2(p - Vector2(half, half), Vector2(path_width, path_width))
		rect = road if rect.size == Vector2.ZERO else rect.merge(road)
	return rect


func _art_changed() -> void:
	if not is_node_ready():
		return
	for slot in slots:
		slot.empty_texture = slot_empty_texture
		slot.selected_texture = slot_selected_texture
		slot.show_label = show_slot_labels
		slot.queue_redraw()
	_apply_sprite(portal_sprite, portal_texture, portal_size)
	_apply_sprite(gate_sprite, gate_texture, gate_size)
	queue_redraw()


func _apply_sprite(sprite: Sprite2D, texture: Texture2D, size: Vector2) -> void:
	sprite.texture = texture
	sprite.visible = texture != null
	if texture != null:
		var tex_size := Vector2(texture.get_width(), texture.get_height())
		sprite.scale = size / tex_size if tex_size.x > 0.0 and tex_size.y > 0.0 else Vector2.ONE


func _fit_camera() -> void:
	if not is_node_ready():
		return
	camera.enabled = fit_camera
	if not fit_camera:
		return
	var view := get_viewport_rect().size
	var zoom := minf(view.x / map_size.x, view.y / map_size.y)
	camera.zoom = Vector2(zoom, zoom)
	camera.position = map_size * 0.5


# --- Drawing ---------------------------------------------------------------

func _draw() -> void:
	var arena := get_arena_rect()
	# Grass runs well past the map so a zoomed-out camera never sees an edge.
	_draw_area(Rect2(Vector2.ZERO, map_size).grow(GRASS_OVERDRAW), grass_texture, Color("#8ac946"))
	_draw_border(arena)
	_draw_area(arena, courtyard_texture, Color("#9fd45e"))
	_draw_road()
	if portal_texture == null:
		_draw_portal_placeholder(spawn_point.position)
	if gate_texture == null:
		_draw_gate_placeholder(goal_point.position)
	_draw_hearts()
	if show_ui_zones:
		_draw_ui_zones()
	if show_path_debug:
		_draw_path_debug()


func _draw_area(rect: Rect2, texture: Texture2D, fallback: Color) -> void:
	if texture != null:
		draw_texture_rect(texture, rect, true)
	else:
		draw_rect(rect, fallback, true)


func _draw_border(arena: Rect2) -> void:
	var outer := arena.grow(border_width)
	if border_texture == null:
		draw_rect(outer, Color("#2b241b"), true)
		draw_rect(arena.grow(border_width * 0.5), Color("#8f8778"), false, border_width - 4.0)
		return
	# Top, bottom, left, right bands, each tiled along its length.
	var w := border_width
	_draw_band(outer.position, Vector2.RIGHT, outer.size.x, w)
	_draw_band(Vector2(outer.position.x, outer.end.y - w), Vector2.RIGHT, outer.size.x, w)
	_draw_band(Vector2(outer.position.x + w, outer.position.y + w), Vector2.DOWN, outer.size.y - w * 2.0, w)
	_draw_band(Vector2(outer.end.x, outer.position.y + w), Vector2.DOWN, outer.size.y - w * 2.0, w)


## Tiles border_texture along a direction starting at `origin`.
func _draw_band(origin: Vector2, dir: Vector2, length: float, width: float) -> void:
	draw_set_transform(origin, dir.angle())
	draw_texture_rect(border_texture, Rect2(0, 0, length, width), true)
	draw_set_transform(Vector2.ZERO)


func _draw_road() -> void:
	if waypoints.size() < 2:
		return
	var half := path_width * 0.5
	if path_straight_texture == null:
		# Ink edge first, then the cobble fill and direction chevrons on top.
		for i in waypoints.size() - 1:
			draw_rect(_segment_rect(waypoints[i], waypoints[i + 1], half + 3.0), Color("#2b241b"), true)
		for i in waypoints.size() - 1:
			draw_rect(_segment_rect(waypoints[i], waypoints[i + 1], half), Color("#d8b77c"), true)
		_draw_chevrons()
		return
	for i in waypoints.size() - 1:
		var a := waypoints[i]
		var b := waypoints[i + 1]
		var dir := (b - a).normalized()
		# Straights stop short of corners; the road's two ends run under the
		# portal and gate by half a width.
		var start := a - dir * half if i == 0 else a + dir * half
		var end := b + dir * half if i + 1 == waypoints.size() - 1 else b - dir * half
		draw_set_transform(start, dir.angle())
		draw_texture_rect(path_straight_texture, Rect2(0, -half, start.distance_to(end), path_width), true)
	draw_set_transform(Vector2.ZERO)
	for i in range(1, waypoints.size() - 1):
		_draw_corner(waypoints[i], (waypoints[i] - waypoints[i - 1]).normalized(), (waypoints[i + 1] - waypoints[i]).normalized())


## Axis-aligned rectangle covering a segment with square caps.
func _segment_rect(a: Vector2, b: Vector2, half: float) -> Rect2:
	var top_left := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(half, half)
	var bottom_right := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(half, half)
	return Rect2(top_left, bottom_right - top_left)


func _draw_corner(at: Vector2, dir_in: Vector2, dir_out: Vector2) -> void:
	var texture: Texture2D = path_corner_texture if path_corner_texture != null else path_straight_texture
	var half := path_width * 0.5
	var angle := 0.0
	if path_corner_texture != null:
		angle = corner_rotation(dir_in, dir_out)
	draw_set_transform(at, angle)
	draw_texture_rect(texture, Rect2(-half, -half, path_width, path_width), path_corner_texture == null)
	draw_set_transform(Vector2.ZERO)


## Rotation (radians, quarter turns) that makes the ┌ corner texture join
## the incoming road (from -dir_in) to the outgoing road (dir_out).
static func corner_rotation(dir_in: Vector2, dir_out: Vector2) -> float:
	var wanted: Array[Vector2] = [(-dir_in).round(), dir_out.round()]
	for quarter in 4:
		var angle := quarter * PI * 0.5
		var a := CORNER_BASE_DIRS[0].rotated(angle).round()
		var b := CORNER_BASE_DIRS[1].rotated(angle).round()
		if (a == wanted[0] and b == wanted[1]) or (a == wanted[1] and b == wanted[0]):
			return angle
	return 0.0


func _draw_chevrons() -> void:
	var spacing := 90.0
	var ink := Color(0.17, 0.14, 0.11, 0.35)
	for i in waypoints.size() - 1:
		var a := waypoints[i]
		var b := waypoints[i + 1]
		var dir := (b - a).normalized()
		var side := dir.orthogonal()
		var length := a.distance_to(b)
		var d := spacing * 0.75
		while d < length - spacing * 0.5:
			var tip := a + dir * (d + 9.0)
			var back := a + dir * (d - 9.0)
			draw_polyline(PackedVector2Array([back + side * 13.0, tip, back - side * 13.0]), ink, 5.0)
			d += spacing


func _draw_portal_placeholder(at: Vector2) -> void:
	var radius := portal_size.x * 0.5
	draw_circle(at, radius, Color("#2b241b"))
	draw_circle(at, radius - 4.0, Color("#8f8778"))
	draw_circle(at, radius - 14.0, Color("#6a2fb8"))
	draw_circle(at, radius - 24.0, Color("#b45cff"))
	draw_circle(at, radius - 36.0, Color("#e9d2ff"))
	if show_slot_labels:
		_draw_caption("Portal", at + Vector2(0, radius + 4.0))


func _draw_gate_placeholder(at: Vector2) -> void:
	var rect := Rect2(at - gate_size * 0.5, gate_size)
	draw_rect(rect, Color("#2b241b"), true)
	draw_rect(rect.grow(-4.0), Color("#8f8778"), true)
	var door_w := gate_size.x * 0.44
	var door := Rect2(at.x - door_w * 0.5, at.y - gate_size.y * 0.05, door_w, gate_size.y * 0.55 - 4.0)
	draw_rect(door, Color("#5a3a22"), true)
	draw_circle(Vector2(at.x, door.position.y), door_w * 0.5, Color("#5a3a22"))
	for i in 4:
		var x := rect.position.x + 4.0 + i * (gate_size.x - 8.0) / 3.5
		draw_rect(Rect2(x, rect.position.y - 10.0, 14.0, 14.0), Color("#8f8778"), true)
	if show_slot_labels:
		_draw_caption("Gate", at + Vector2(0, gate_size.y * 0.5 + 4.0))


## The gate's hearts, in a row just inside the arena to the gate's left.
func _draw_hearts() -> void:
	var at := goal_point.position + Vector2(-gate_size.x * 0.5 - 24.0 - heart_size * 1.2 * (max_hearts - 1), 0)
	for i in max_hearts:
		var centre := at + Vector2(i * heart_size * 1.2, 0)
		var full := i < hearts
		if heart_texture != null:
			var rect := Rect2(centre - Vector2(heart_size, heart_size) * 0.5, Vector2(heart_size, heart_size))
			draw_texture_rect(heart_texture, rect, false, Color.WHITE if full else Color(0.3, 0.3, 0.3, 0.6))
		else:
			_draw_heart_shape(centre, heart_size, Color("#e5484d") if full else Color("#6b625a"))


func _draw_heart_shape(centre: Vector2, size: float, fill: Color) -> void:
	var r := size * 0.27
	var lobes := [centre + Vector2(-r, -r * 0.4), centre + Vector2(r, -r * 0.4)]
	var tip := centre + Vector2(0, size * 0.5)
	var outline := Color("#2b241b")
	for lobe: Vector2 in lobes:
		draw_circle(lobe, r + 2.0, outline)
	draw_colored_polygon(PackedVector2Array([centre + Vector2(-r * 2.0 - 2.0, -r * 0.2), centre + Vector2(r * 2.0 + 2.0, -r * 0.2), tip + Vector2(0, 3.0)]), outline)
	for lobe: Vector2 in lobes:
		draw_circle(lobe, r, fill)
	draw_colored_polygon(PackedVector2Array([centre + Vector2(-r * 2.0, -r * 0.2), centre + Vector2(r * 2.0, -r * 0.2), tip]), fill)


func _draw_ui_zones() -> void:
	var colour := Color(1, 1, 1, 0.75)
	for zone_name: String in ui_zones:
		if zone_name == "player_arena_frame":
			continue
		var rect: Rect2 = ui_zones[zone_name]
		draw_rect(rect, Color(0.17, 0.14, 0.11, 0.22), true)
		draw_dashed_line(rect.position, Vector2(rect.end.x, rect.position.y), colour, 2.0, 10.0)
		draw_dashed_line(Vector2(rect.end.x, rect.position.y), rect.end, colour, 2.0, 10.0)
		draw_dashed_line(rect.end, Vector2(rect.position.x, rect.end.y), colour, 2.0, 10.0)
		draw_dashed_line(Vector2(rect.position.x, rect.end.y), rect.position, colour, 2.0, 10.0)
		var label := zone_name.capitalize()
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, rect.size.y * 0.5 + 8.0), label,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 22, colour)


func _draw_path_debug() -> void:
	draw_polyline(waypoints, Color.WHITE, 2.0)
	for p in waypoints:
		draw_circle(p, 6.0, Color.WHITE)


func _draw_caption(text: String, top_centre: Vector2) -> void:
	draw_string(ThemeDB.fallback_font, top_centre + Vector2(-60, 14), text, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color("#2b241b"))
