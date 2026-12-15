class_name GridView
extends Node3D
## Draws the 15 deployment tiles and their highlight states. Presentation only.

enum TileState { NORMAL, VALID, HOVER, HOVER_VALID, SELECTED }

const TILE_THICKNESS: float = 0.12
const OVERLAY_INSET: float = 0.9
const FLASH_DURATION: float = 0.4

const TILE_COLOR: Color = Color(1.0, 0.95, 0.9)
const OVERLAY_COLORS: Dictionary = {
	TileState.VALID: Color(0.35, 0.9, 0.95, 0.32),
	TileState.HOVER: Color(1.0, 1.0, 1.0, 0.3),
	TileState.HOVER_VALID: Color(0.35, 0.95, 1.0, 0.65),
	TileState.SELECTED: Color(1.0, 0.85, 0.35, 0.5),
}
const INVALID_COLOR: Color = Color(1.0, 0.25, 0.2, 0.7)

var geometry: GridGeometry

var _tiles: Dictionary = {}  # Vector2i -> MeshInstance3D
var _overlays: Dictionary = {}  # Vector2i -> MeshInstance3D
var _states: Dictionary = {}  # Vector2i -> TileState
var _overlay_materials: Dictionary = {}  # TileState -> Material
var _invalid_material: Material
var _cell_labels: Array[Label3D] = []


func build(p_geometry: GridGeometry) -> void:
	geometry = p_geometry
	for child in get_children():
		child.queue_free()
	_tiles.clear()
	_overlays.clear()
	_states.clear()
	for state: int in OVERLAY_COLORS:
		_overlay_materials[state] = PlaceholderMaterials.make_overlay(OVERLAY_COLORS[state])
	_invalid_material = PlaceholderMaterials.make_overlay(INVALID_COLOR)

	var size := geometry.layout.tile_size
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(size, TILE_THICKNESS, size)
	var overlay_mesh := PlaneMesh.new()
	overlay_mesh.size = Vector2(size * OVERLAY_INSET, size * OVERLAY_INSET)
	# One marble tile per cell (the texture holds a single bevelled tile).
	var tile_material := EnvironmentMaterials.make(EnvironmentMaterials.Surface.MARBLE, TILE_COLOR, 1.0 / size, false)
	tile_material.uv1_offset = Vector3(0.5, 0.5, 0.5)

	for cell in GridModel.all_cells():
		var tile := MeshInstance3D.new()
		tile.name = "Tile_%d_%d" % [cell.x, cell.y]
		tile.mesh = tile_mesh
		tile.material_override = tile_material
		tile.position = geometry.cell_to_world(cell) + Vector3(0.0, TILE_THICKNESS * 0.5, 0.0)
		add_child(tile)
		_tiles[cell] = tile

		var overlay := MeshInstance3D.new()
		overlay.name = "Highlight"
		overlay.mesh = overlay_mesh
		overlay.position = Vector3(0.0, TILE_THICKNESS * 0.5 + 0.01, 0.0)
		overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		overlay.visible = false
		tile.add_child(overlay)
		_overlays[cell] = overlay
		_states[cell] = TileState.NORMAL


## Height of the tile tops, where Wardens stand and taps are projected.
func surface_height() -> float:
	return geometry.layout.grid_center.y + TILE_THICKNESS


func set_tile_state(cell: Vector2i, state: TileState) -> void:
	if not _overlays.has(cell):
		return
	_states[cell] = state
	var overlay: MeshInstance3D = _overlays[cell]
	overlay.visible = state != TileState.NORMAL
	if overlay.visible:
		overlay.material_override = _overlay_materials[state]


func get_tile_state(cell: Vector2i) -> TileState:
	return _states.get(cell, TileState.NORMAL)


## Red flash and small shake on a tile that rejected an action.
func flash_invalid(cell: Vector2i) -> void:
	if not _tiles.has(cell):
		return
	var tile: MeshInstance3D = _tiles[cell]
	var overlay: MeshInstance3D = _overlays[cell]
	overlay.visible = true
	overlay.material_override = _invalid_material
	var rest := geometry.cell_to_world(cell) + Vector3(0.0, TILE_THICKNESS * 0.5, 0.0)
	var tween := create_tween()
	for offset in [0.12, -0.1, 0.06, 0.0]:
		tween.tween_property(tile, "position", rest + Vector3(offset, 0.0, 0.0), FLASH_DURATION / 4.0)
	tween.tween_callback(func() -> void: set_tile_state(cell, get_tile_state(cell)))


## Debug aid: shows "col,row" above each tile.
func set_cell_labels_visible(labels_visible: bool) -> void:
	if labels_visible and _cell_labels.is_empty():
		for cell in GridModel.all_cells():
			var label := Label3D.new()
			label.text = "%d,%d" % [cell.x, cell.y]
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.font_size = 64
			label.position = geometry.cell_to_world(cell) + Vector3(0.0, 0.5, 0.0)
			label.no_depth_test = true
			add_child(label)
			_cell_labels.append(label)
	for label in _cell_labels:
		label.visible = labels_visible
