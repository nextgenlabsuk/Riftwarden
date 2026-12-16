class_name BattlefieldView
extends Node3D
## Builds the battlefield from a BattlefieldLayout as a floating-island
## diorama: a mossy island adrift in a starry twilight sky, a cobblestone
## path wrapping round a gilded stone deployment board, stone-arch Rift
## portals, the Rift Core orb on its pedestal, standing stones, crystals and
## floating rocks. Presentation only.
##
## Original interim environment art: primitive shapes with procedural
## textures (EnvironmentMaterials). Production environment art replaces it
## in Stage 9. Props stay outside the gameplay bounds so they never hide the
## grid, path or enemies.

const ROUTE_HEIGHT: float = 0.06
const PLATFORM_MARGIN: float = 0.5
const RIM_WIDTH: float = 0.35

const RIFT_COLOR: Color = Color(0.72, 0.3, 1.0)
const CORE_COLOR: Color = Color(0.35, 0.9, 0.95)
const CRYSTAL_COLOR: Color = Color(0.62, 0.35, 1.0)
const HEALTH_BAR_SHADER: Shader = preload("res://src/vfx/health_bar.gdshader")
const PORTAL_SHADER: Shader = preload("res://src/vfx/portal_swirl.gdshader")

## Island top outline: an ellipse with gentle noise.
const ISLAND_RADII: Vector2 = Vector2(18.5, 13.5)
const ISLAND_SEGMENTS: int = 72

var layout: BattlefieldLayout
var core_light: OmniLight3D

var _geometry: GridGeometry
var _core_bar_material: ShaderMaterial
var _core_ring: Node3D
var _rng := RandomNumberGenerator.new()


func build(p_layout: BattlefieldLayout, geometry: GridGeometry) -> void:
	layout = p_layout
	_geometry = geometry
	_rng.seed = 2468
	for child in get_children():
		child.queue_free()
	_build_island()
	_build_platform(geometry)
	for route in layout.routes:
		_build_route(route)
		_build_portal(route)
	_build_core()
	_build_set_dressing()
	_build_grass_tufts()
	_build_floating_rocks()
	_build_motes()


func _process(delta: float) -> void:
	if _core_ring != null:
		_core_ring.rotate_y(delta * 0.8)


## Shows the Rift Core's health on the bar under its orb (0..1).
func set_core_health(fraction: float) -> void:
	if _core_bar_material != null:
		_core_bar_material.set_shader_parameter("fill", clampf(fraction, 0.0, 1.0))


func get_core_health_fill() -> float:
	return float(_core_bar_material.get_shader_parameter("fill"))


# --- Island ------------------------------------------------------------------

func _island_radius(angle: float) -> float:
	# Ellipse radius in this direction, roughened by a few sine waves.
	var c := cos(angle)
	var s := sin(angle)
	var r := 1.0 / sqrt(c * c / (ISLAND_RADII.x * ISLAND_RADII.x) + s * s / (ISLAND_RADII.y * ISLAND_RADII.y))
	return r * (1.0 + 0.035 * sin(angle * 5.0 + 1.3) + 0.025 * sin(angle * 11.0 + 0.4))


func _build_island() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = []
	for i in ISLAND_SEGMENTS:
		var angle := TAU * i / ISLAND_SEGMENTS
		var r := _island_radius(angle)
		rim.append(Vector3(cos(angle) * r, 0.0, sin(angle) * r))
	for i in ISLAND_SEGMENTS:
		var a := rim[i]
		var b := rim[(i + 1) % ISLAND_SEGMENTS]
		for v: Vector3 in [Vector3.ZERO, a, b]:
			top.set_normal(Vector3.UP)
			top.add_vertex(v)
	_add_mesh("IslandTop", top.commit(), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.GRASS, Color.WHITE, 0.2, true))

	# The cliff underneath narrows in rough rings down to a jagged point.
	var rings: Array[Vector2] = [  # radius factor, depth
		Vector2(1.0, 0.0), Vector2(0.97, -0.6), Vector2(0.86, -2.2), Vector2(0.64, -5.0), Vector2(0.36, -8.0), Vector2(0.1, -11.0),
	]
	var cliff := SurfaceTool.new()
	cliff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous: Array[Vector3] = rim
	for k in range(1, rings.size()):
		var ring: Array[Vector3] = []
		for i in ISLAND_SEGMENTS:
			var jitter := 1.0 + _rng.randf_range(-0.08, 0.08) * k * 0.6
			var p := rim[i] * rings[k].x * jitter
			p.y = rings[k].y + _rng.randf_range(-0.4, 0.4) * (k - 1)
			ring.append(p)
		for i in ISLAND_SEGMENTS:
			var j := (i + 1) % ISLAND_SEGMENTS
			for v: Vector3 in [previous[i], ring[i], previous[j], previous[j], ring[i], ring[j]]:
				cliff.add_vertex(v)
		previous = ring
	cliff.generate_normals()
	_add_mesh("IslandCliff", cliff.commit(), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color.WHITE, 0.25, true))


# --- Board ---------------------------------------------------------------------

func _build_platform(geometry: GridGeometry) -> void:
	var footprint := geometry.footprint()
	var height := layout.grid_center.y
	var gold := EnvironmentMaterials.make(EnvironmentMaterials.Surface.GOLD_STONE, Color.WHITE, 0.55, true)
	var box := BoxMesh.new()
	box.size = Vector3(footprint.x + PLATFORM_MARGIN * 2.0, height, footprint.y + PLATFORM_MARGIN * 2.0)
	var pos := Vector3(layout.grid_center.x, height * 0.5, layout.grid_center.z)
	_add_mesh("GridPlatform", box, pos, gold)
	# A raised carved rim framing the board.
	var outer := Vector2(box.size.x, box.size.z)
	var rim_height := 0.22
	var y := height + rim_height * 0.5
	for side: Vector4 in [
		Vector4(0.0, -(outer.y - RIM_WIDTH) * 0.5, outer.x, RIM_WIDTH), Vector4(0.0, (outer.y - RIM_WIDTH) * 0.5, outer.x, RIM_WIDTH),
		Vector4(-(outer.x - RIM_WIDTH) * 0.5, 0.0, RIM_WIDTH, outer.y), Vector4((outer.x - RIM_WIDTH) * 0.5, 0.0, RIM_WIDTH, outer.y),
	]:
		var bar := BoxMesh.new()
		bar.size = Vector3(side.z, rim_height, side.w)
		_add_mesh("BoardRim", bar, pos + Vector3(side.x, y - pos.y, side.y), gold)
	# Gilded finials at the corners.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var finial := CylinderMesh.new()
		finial.top_radius = 0.05
		finial.bottom_radius = 0.28
		finial.height = 0.7
		finial.radial_segments = 8
		var at := pos + Vector3(corner.x * (outer.x * 0.5 - RIM_WIDTH * 0.5), height * 0.5 + 0.35, corner.y * (outer.y * 0.5 - RIM_WIDTH * 0.5))
		_add_mesh("Finial", finial, at, EnvironmentMaterials.glow(Color(1.0, 0.78, 0.35), 0.6))


# --- Path ----------------------------------------------------------------------

func _build_route(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	var cobble := EnvironmentMaterials.make(EnvironmentMaterials.Surface.COBBLE, Color.WHITE, 0.55, true)
	var curb := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.75, 0.65, 0.55), 0.6, true)
	_add_mesh("RouteEdge", _strip(points, layout.route_width * 0.5 + 0.22, ROUTE_HEIGHT - 0.02), Vector3.ZERO, curb)
	_add_mesh("Route", _strip(points, layout.route_width * 0.5, ROUTE_HEIGHT), Vector3.ZERO, cobble)
	# Round every bend so the path reads as one curving road.
	for i in range(1, points.size() - 1):
		for spec: Array in [[layout.route_width * 0.5 + 0.22, ROUTE_HEIGHT - 0.019, curb], [layout.route_width * 0.5, ROUTE_HEIGHT + 0.001, cobble]]:
			var disc := CylinderMesh.new()
			disc.top_radius = spec[0]
			disc.bottom_radius = spec[0]
			disc.height = 0.02
			disc.radial_segments = 28
			_add_mesh("RouteBend", disc, Vector3(points[i].x, float(spec[1]) - 0.01, points[i].z), spec[2])


func _strip(points: PackedVector3Array, half: float, y_offset: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var dir := (b - a)
		dir.y = 0.0
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x) * half
		var y := Vector3(0.0, y_offset, 0.0)
		var v := [a - side + y, a + side + y, b - side + y, b + side + y]
		for index: int in [0, 2, 1, 1, 2, 3]:
			surface.add_vertex(v[index])
	return surface.commit()


# --- Rift portals ---------------------------------------------------------------

func _build_portal(route: PackedVector3Array) -> void:
	if route.size() < 2:
		return
	var rift := Node3D.new()
	rift.name = "Rift"
	add_child(rift)
	rift.position = route[0]
	# Face the arch mostly toward the camera (+Z), turned a little along the
	# path, so the portal is never seen edge-on.
	var forward := route[1] - route[0]
	forward.y = 0.0
	var facing := (forward.normalized() * 0.35 + Vector3(0, 0, 1)).normalized()
	rift.look_at(rift.position - facing, Vector3.UP)

	var stone := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.95, 0.9, 0.95), 0.9)
	var span := 1.55
	var pillar_height := 2.3
	for x: float in [-span, span]:
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.55, pillar_height, 0.6)
		_add_mesh("ArchPillar", pillar, Vector3(x, pillar_height * 0.5, 0), stone, rift)
		var foot := BoxMesh.new()
		foot.size = Vector3(0.8, 0.3, 0.85)
		_add_mesh("ArchFoot", foot, Vector3(x, 0.15, 0), stone, rift)
	# Voussoir blocks around a semicircle.
	var blocks := 9
	for i in blocks:
		var t := PI * (i + 0.5) / blocks
		var block := BoxMesh.new()
		block.size = Vector3(0.58, 0.5, 0.6)
		var at := Vector3(cos(t) * span, pillar_height + sin(t) * span, 0)
		var piece := _add_mesh("ArchStone", block, at, stone, rift)
		piece.rotation = Vector3(0, 0, t - PI * 0.5)
	var key := BoxMesh.new()
	key.size = Vector3(0.45, 0.6, 0.66)
	_add_mesh("ArchKeystone", key, Vector3(0, pillar_height + span + 0.05, 0), EnvironmentMaterials.glow(RIFT_COLOR, 1.5), rift)

	var swirl := ShaderMaterial.new()
	swirl.shader = PORTAL_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2(span * 2.0 - 0.3, span * 2.0 - 0.3)
	_add_mesh("PortalSwirl", quad, Vector3(0, pillar_height, 0), swirl, rift)
	var lower := QuadMesh.new()
	lower.size = Vector2(span * 2.0 - 0.5, pillar_height)
	var lower_material := StandardMaterial3D.new()
	lower_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lower_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lower_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lower_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	lower_material.albedo_color = Color(0.55, 0.2, 0.9, 0.45)
	_add_mesh("PortalVeil", lower, Vector3(0, pillar_height * 0.5, 0), lower_material, rift)

	var light := OmniLight3D.new()
	light.light_color = RIFT_COLOR
	light.light_energy = 2.0
	light.omni_range = 6.0
	light.position = Vector3(0, 2.0, 0.6)
	rift.add_child(light)


# --- Rift Core -------------------------------------------------------------------

func _build_core() -> void:
	var core := Node3D.new()
	core.name = "RiftCore"
	add_child(core)
	core.position = layout.rift_core_position
	var gold := EnvironmentMaterials.make(EnvironmentMaterials.Surface.GOLD_STONE, Color.WHITE, 0.9)
	var stone := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.9, 0.88, 0.95), 1.0)
	for tier: Vector3 in [Vector3(1.9, 0.35, 0.175), Vector3(1.5, 0.35, 0.525)]:  # radius, height, y
		var step := CylinderMesh.new()
		step.top_radius = tier.x
		step.bottom_radius = tier.x + 0.1
		step.height = tier.y
		step.radial_segments = 8
		_add_mesh("CorePedestal", step, Vector3(0, tier.z, 0), gold, core)
	for i in 4:
		var angle := TAU * i / 4.0 + PI / 4.0
		var post := CylinderMesh.new()
		post.top_radius = 0.13
		post.bottom_radius = 0.17
		post.height = 2.2
		post.radial_segments = 8
		var at := Vector3(cos(angle) * 1.1, 1.8, sin(angle) * 1.1)
		_add_mesh("CoreContainmentPost", post, at, stone, core)
		var cap := SphereMesh.new()
		cap.radius = 0.16
		cap.height = 0.32
		_add_mesh("CorePostCap", cap, at + Vector3(0, 1.15, 0), EnvironmentMaterials.glow(CORE_COLOR, 2.0), core)
	var band := TorusMesh.new()
	band.inner_radius = 1.0
	band.outer_radius = 1.2
	band.rings = 32
	band.ring_segments = 8
	_add_mesh("CoreBand", band, Vector3(0, 2.85, 0), gold, core)

	var orb := SphereMesh.new()
	orb.radius = 0.7
	orb.height = 1.4
	_add_mesh("CoreOrb", orb, Vector3(0, 2.0, 0), EnvironmentMaterials.glow(CORE_COLOR, 3.0), core)
	var shell := SphereMesh.new()
	shell.radius = 0.92
	shell.height = 1.84
	var shell_material := StandardMaterial3D.new()
	shell_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shell_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shell_material.albedo_color = Color(CORE_COLOR, 0.25)
	_add_mesh("CoreShell", shell, Vector3(0, 2.0, 0), shell_material, core)
	_core_ring = Node3D.new()
	_core_ring.position = Vector3(0, 2.0, 0)
	core.add_child(_core_ring)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.05
	ring.outer_radius = 1.12
	ring.rings = 40
	ring.ring_segments = 6
	var ring_instance := _add_mesh("CoreRing", ring, Vector3.ZERO, EnvironmentMaterials.glow(CORE_COLOR, 2.0), _core_ring)
	ring_instance.rotation_degrees = Vector3(25, 0, 0)

	# Health bar under the orb, facing the camera.
	_core_bar_material = ShaderMaterial.new()
	_core_bar_material.shader = HEALTH_BAR_SHADER
	_core_bar_material.set_shader_parameter("fill_color", Color(0.35, 0.92, 0.98))
	_core_bar_material.set_shader_parameter("fill", 1.0)
	var bar := QuadMesh.new()
	bar.size = Vector2(2.4, 0.26)
	var bar_instance := _add_mesh("CoreHealthBar", bar, Vector3(0, 0.95, 1.9), _core_bar_material, core)
	bar_instance.sorting_offset = 1.0

	var light := OmniLight3D.new()
	light.name = "CoreLight"
	light.light_color = CORE_COLOR
	light.light_energy = 2.2
	light.omni_range = 7.5
	light.position = Vector3(0, 2.2, 0)
	core.add_child(light)
	core_light = light


# --- Props -----------------------------------------------------------------------

## Standing stones and crystal spires on the island, outside the gameplay
## bounds.
func _build_set_dressing() -> void:
	var b := layout.gameplay_bounds
	var back := b.position.z - 1.4
	var front := b.end.z + 1.2
	var left := b.position.x - 1.6
	var right := b.end.x + 1.6
	for spot: Vector4 in [  # x, z, height, yaw
		Vector4(-8.5, back - 0.6, 3.2, 10.0), Vector4(-3.0, back - 1.6, 2.4, -15.0), Vector4(3.5, back - 1.0, 3.6, 25.0),
		Vector4(9.0, back - 2.0, 2.8, -5.0), Vector4(left - 0.8, -4.0, 2.6, 40.0), Vector4(left - 1.2, 4.5, 3.0, -30.0),
		Vector4(right + 1.0, 0.0, 3.4, 15.0), Vector4(-5.5, front + 1.0, 1.6, 20.0), Vector4(6.0, front + 1.3, 1.9, -10.0),
	]:
		_standing_stone(Vector3(spot.x, 0, spot.y), spot.z, spot.w)
	for spot: Vector3 in [  # x, z, scale
		Vector3(-6.0, back - 2.2, 1.2), Vector3(0.5, back - 0.5, 0.8), Vector3(7.0, back - 0.9, 1.0), Vector3(left - 2.4, 0.5, 1.3),
		Vector3(right + 2.6, -4.5, 1.1), Vector3(right + 2.2, 4.6, 0.9), Vector3(-1.5, front + 1.6, 0.8), Vector3(10.5, front + 0.8, 0.9),
		Vector3(-11.5, front + 0.4, 1.0), Vector3(-12.0, back + 0.2, 0.9),
	]:
		_crystals(Vector3(spot.x, 0, spot.y), spot.z)


func _standing_stone(at: Vector3, height: float, yaw: float) -> void:
	var group := _group("StandingStone", at, yaw)
	var stone := BoxMesh.new()
	stone.size = Vector3(0.8, height, 0.5)
	var piece := _add_mesh("Stone", stone, Vector3(0, height * 0.5 - 0.1, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.85, 0.85, 0.9), 0.7), group)
	piece.rotation_degrees = Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-8, 8))
	var cap := BoxMesh.new()
	cap.size = Vector3(0.55, 0.3, 0.42)
	var cap_piece := _add_mesh("StoneCap", cap, Vector3(0, height, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.8, 0.8, 0.85), 0.7), group)
	cap_piece.rotation_degrees = piece.rotation_degrees + Vector3(0, 0, 12)
	# A faint glowing rune line carved into the face.
	var rune := BoxMesh.new()
	rune.size = Vector3(0.08, height * 0.5, 0.52)
	_add_mesh("Rune", rune, Vector3(0, height * 0.5, 0), EnvironmentMaterials.glow(Color(0.5, 0.9, 1.0), 1.4), group).rotation_degrees = piece.rotation_degrees


func _crystals(at: Vector3, size: float) -> void:
	var group := _group("Crystals", at, _rng.randf_range(0.0, 360.0))
	var count := 3 + _rng.randi_range(0, 2)
	for i in count:
		var shard := PrismMesh.new()
		var h := size * _rng.randf_range(0.6, 1.6)
		shard.size = Vector3(0.28 * size, h, 0.28 * size)
		var piece := _add_mesh("Crystal", shard, Vector3(_rng.randf_range(-0.35, 0.35) * size, h * 0.45, _rng.randf_range(-0.35, 0.35) * size),
			EnvironmentMaterials.glow(CRYSTAL_COLOR.lerp(Color(1.0, 0.45, 0.85), _rng.randf() * 0.4).darkened(0.25), 0.8), group)
		piece.rotation_degrees = Vector3(_rng.randf_range(-20, 20), _rng.randf_range(0, 90), _rng.randf_range(-20, 20))
	var light := OmniLight3D.new()
	light.light_color = CRYSTAL_COLOR
	light.light_energy = 0.7
	light.omni_range = 2.5
	light.position = Vector3(0, 0.8, 0)
	group.add_child(light)


## Grass tufts scattered over the island, kept off the path, board and
## landmarks.
func _build_grass_tufts() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.55)
	quad.center_offset = Vector3(0, 0.27, 0)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	var transforms: Array[Transform3D] = []
	var footprint := _geometry.footprint() * 0.5 + Vector2(PLATFORM_MARGIN + 0.5, PLATFORM_MARGIN + 0.5)
	var tries := 0
	while transforms.size() < 700 and tries < 6000:
		tries += 1
		var angle := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * _island_radius(angle) * 0.95
		var p := Vector3(cos(angle) * r, 0.0, sin(angle) * r)
		if absf(p.x - layout.grid_center.x) < footprint.x and absf(p.z - layout.grid_center.z) < footprint.y:
			continue
		if p.distance_to(layout.rift_core_position) < 2.6 or _near_route(p, layout.route_width * 0.5 + 0.5):
			continue
		var scale := _rng.randf_range(0.6, 1.3)
		for cross in 2:
			var basis := Basis(Vector3.UP, _rng.randf() * PI + cross * PI * 0.5).scaled(Vector3.ONE * scale)
			transforms.append(Transform3D(basis, p))
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var tufts := MultiMeshInstance3D.new()
	tufts.name = "GrassTufts"
	tufts.multimesh = multimesh
	tufts.material_override = EnvironmentMaterials.grass_tuft()
	tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tufts)


func _near_route(p: Vector3, margin: float) -> bool:
	for route in layout.routes:
		for i in range(route.size() - 1):
			var closest := Geometry3D.get_closest_point_to_segment(p, Vector3(route[i].x, 0, route[i].z), Vector3(route[i + 1].x, 0, route[i + 1].z))
			if closest.distance_to(p) < margin:
				return true
		# Portals stand at the start of each route.
		if p.distance_to(Vector3(route[0].x, 0, route[0].z)) < 2.8:
			return true
	return false


## Small rocks drifting in the sky around the island.
func _build_floating_rocks() -> void:
	var spots: Array[Vector4] = [  # angle (deg), distance factor, height, size
		Vector4(15, 1.25, 1.5, 1.4), Vector4(60, 1.35, -2.0, 1.0), Vector4(110, 1.3, 0.8, 1.6), Vector4(160, 1.2, -1.2, 1.1),
		Vector4(205, 1.3, 2.0, 1.3), Vector4(250, 1.4, -0.5, 1.7), Vector4(300, 1.25, 1.0, 1.0), Vector4(335, 1.35, -2.5, 1.2),
	]
	for spot in spots:
		var angle := deg_to_rad(spot.x)
		var r := _island_radius(angle) * spot.y
		var group := _group("FloatingRock", Vector3(cos(angle) * r, spot.z, sin(angle) * r), spot.x)
		var underside := CylinderMesh.new()
		underside.top_radius = spot.w
		underside.bottom_radius = 0.05
		underside.height = spot.w * 1.8
		underside.radial_segments = 7
		_add_mesh("RockBody", underside, Vector3(0, -spot.w * 0.9, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color.WHITE, 0.5), group)
		var top := CylinderMesh.new()
		top.top_radius = spot.w * 0.95
		top.bottom_radius = spot.w
		top.height = 0.15
		top.radial_segments = 7
		_add_mesh("RockGrass", top, Vector3(0, 0.05, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.GRASS, Color.WHITE, 0.5), group)
		if int(spot.x) % 2 == 0:
			_crystals_on(group, spot.w * 0.6)
		var bob := group.create_tween().set_loops()
		bob.tween_property(group, "position:y", spot.z + 0.25, 2.5 + spot.w).set_trans(Tween.TRANS_SINE)
		bob.tween_property(group, "position:y", spot.z - 0.25, 2.5 + spot.w).set_trans(Tween.TRANS_SINE)


func _crystals_on(parent: Node3D, size: float) -> void:
	for i in 3:
		var shard := PrismMesh.new()
		var h := size * (0.8 + 0.3 * i)
		shard.size = Vector3(0.25 * size, h, 0.25 * size)
		var piece := _add_mesh("Crystal", shard, Vector3((i - 1) * 0.25 * size, h * 0.45 + 0.1, 0), EnvironmentMaterials.glow(CRYSTAL_COLOR.darkened(0.25), 0.8), parent)
		piece.rotation_degrees = Vector3(0, 0, (i - 1) * 15.0)


## Slowly drifting motes of light over the island.
func _build_motes() -> void:
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 70
	motes.lifetime = 8.0
	motes.preprocess = 8.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(17.0, 1.5, 12.0)
	motes.position = Vector3(0, 1.5, 0)
	motes.direction = Vector3(0, 1, 0)
	motes.spread = 60.0
	motes.gravity = Vector3(0, 0.05, 0)
	motes.initial_velocity_min = 0.1
	motes.initial_velocity_max = 0.35
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.2
	var dot := QuadMesh.new()
	dot.size = Vector2(0.08, 0.08)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.85, 0.7, 1.0, 0.8)
	dot.material = material
	motes.mesh = dot
	add_child(motes)


func _group(node_name: String, at: Vector3, yaw: float) -> Node3D:
	var group := Node3D.new()
	group.name = node_name
	# Siblings with the same name get auto names, so keep the kind as meta.
	group.set_meta("kind", node_name)
	add_child(group)
	group.position = at
	group.rotation_degrees = Vector3(0, yaw, 0)
	return group


func _add_mesh(node_name: String, mesh: Mesh, pos: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	parent.add_child(instance)
	return instance
