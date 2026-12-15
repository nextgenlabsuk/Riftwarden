class_name CardBoardView
extends GridView
## The card arena's 5×3 board: carved sandstone tiles in a dark wooden frame
## with gold corner brackets and gold side diamonds. Highlight states work as
## in GridView. Original procedural art; painted board_tile.png and
## board_frame.png in res://assets/ui/arena/ replace it when present
## (see ArenaSkin). The board is 3D, so these are material textures rather
## than StyleBoxTextures.

const TILE_SHADER: Shader = preload("res://src/vfx/board_tile.gdshader")
const FRAME_WIDTH: float = 0.7
const FRAME_HEIGHT: float = 0.32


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
	_build_frame()

	var size := geometry.layout.tile_size
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(size, TILE_THICKNESS, size)
	var overlay_mesh := PlaneMesh.new()
	overlay_mesh.size = Vector2(size * OVERLAY_INSET, size * OVERLAY_INSET)
	var materials: Array[Material] = []
	var tile_skin := ArenaSkin.texture("board_tile")
	for alt in 2:
		if tile_skin != null:
			# A painted tile: the box's top face uses one third by one half
			# of its UV atlas, so scale the UVs to fit one tile there.
			var painted := StandardMaterial3D.new()
			painted.albedo_texture = tile_skin
			painted.albedo_color = Color.WHITE.darkened(0.05 * alt)
			painted.uv1_scale = Vector3(3.0, 2.0, 1.0)
			painted.roughness = 0.8
			materials.append(painted)
			continue
		var material := ShaderMaterial.new()
		material.shader = TILE_SHADER
		material.set_shader_parameter("alt", float(alt))
		materials.append(material)

	for cell in GridModel.all_cells():
		var tile := MeshInstance3D.new()
		tile.name = "Tile_%d_%d" % [cell.x, cell.y]
		tile.mesh = tile_mesh
		tile.material_override = materials[(cell.x + cell.y) % 2]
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


func _build_frame() -> void:
	var layout := geometry.layout
	var footprint := geometry.footprint()
	var centre := layout.grid_center
	var top := centre.y
	var wood := StandardMaterial3D.new()
	var frame_skin := ArenaSkin.texture("board_frame")
	wood.albedo_color = Color.WHITE if frame_skin != null else Color(0.5, 0.32, 0.18)
	wood.albedo_texture = frame_skin if frame_skin != null else EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK).albedo_texture
	wood.uv1_triplanar = true
	wood.uv1_world_triplanar = true
	wood.uv1_scale = Vector3(0.25, 1.4, 0.25)
	wood.roughness = 0.85
	var bed := StandardMaterial3D.new()
	bed.albedo_color = Color(0.36, 0.23, 0.13)
	bed.roughness = 0.9
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.77, 0.3)
	gold.metallic = 0.8
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.45, 0.28, 0.05)

	# The bed under the tiles, and the raised frame around it.
	var bed_mesh := BoxMesh.new()
	bed_mesh.size = Vector3(footprint.x + 0.1, top, footprint.y + 0.1)
	_add("BoardBed", bed_mesh, Vector3(centre.x, top * 0.5, centre.z), bed)
	var outer := footprint + Vector2(FRAME_WIDTH * 2.0, FRAME_WIDTH * 2.0)
	var frame_y := (top + FRAME_HEIGHT) * 0.5
	for side: Vector4 in [
		Vector4(0.0, -(outer.y - FRAME_WIDTH) * 0.5, outer.x, FRAME_WIDTH), Vector4(0.0, (outer.y - FRAME_WIDTH) * 0.5, outer.x, FRAME_WIDTH),
		Vector4(-(outer.x - FRAME_WIDTH) * 0.5, 0.0, FRAME_WIDTH, outer.y - FRAME_WIDTH * 2.0), Vector4((outer.x - FRAME_WIDTH) * 0.5, 0.0, FRAME_WIDTH, outer.y - FRAME_WIDTH * 2.0),
	]:
		var bar := BoxMesh.new()
		bar.size = Vector3(side.z, top + FRAME_HEIGHT, side.w)
		_add("BoardFrame", bar, Vector3(centre.x + side.x, frame_y, centre.z + side.y), wood)
		# A thin gold inlay along the inner edge.
		var inlay := BoxMesh.new()
		var along_x := side.z > side.w
		inlay.size = Vector3(side.z - (FRAME_WIDTH * 2.0 if along_x else 0.0), 0.05, 0.08) if along_x else Vector3(0.08, 0.05, side.w)
		var inner_offset := Vector3(0, 0, -signf(side.y) * (FRAME_WIDTH * 0.5 - 0.06)) if along_x else Vector3(-signf(side.x) * (FRAME_WIDTH * 0.5 - 0.06), 0, 0)
		_add("BoardInlay", inlay, Vector3(centre.x + side.x, top + FRAME_HEIGHT + 0.02, centre.z + side.y) + inner_offset, gold)
	# Gold L-brackets on the corners.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at := Vector3(centre.x + corner.x * (outer.x * 0.5 - 0.55), top + FRAME_HEIGHT + 0.05, centre.z + corner.y * (outer.y * 0.5 - 0.55))
		var long_x := BoxMesh.new()
		long_x.size = Vector3(1.3, 0.14, 0.5)
		_add("CornerBracket", long_x, at + Vector3(-corner.x * 0.3, 0, 0.1 * corner.y), gold)
		var long_z := BoxMesh.new()
		long_z.size = Vector3(0.5, 0.14, 1.3)
		_add("CornerBracket", long_z, at + Vector3(0.1 * corner.x, 0, -corner.y * 0.3), gold)
		var stud := SphereMesh.new()
		stud.radius = 0.16
		stud.height = 0.22
		_add("CornerStud", stud, at + Vector3(0.1 * corner.x, 0.08, 0.1 * corner.y), gold)
	# Gold diamonds in the middle of each side.
	for mid: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
		var diamond := BoxMesh.new()
		diamond.size = Vector3(0.62, 0.14, 0.62)
		var at := Vector3(centre.x + mid.x * (outer.x - FRAME_WIDTH) * 0.5, top + FRAME_HEIGHT + 0.05, centre.z + mid.y * (outer.y - FRAME_WIDTH) * 0.5)
		_add("SideDiamond", diamond, at, gold).rotation.y = PI * 0.25


func _add(node_name: String, mesh: Mesh, pos: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = pos
	node.material_override = material
	add_child(node)
	return node
