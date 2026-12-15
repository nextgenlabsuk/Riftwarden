class_name SkyIsleView
extends BattlefieldView
## The card arena's daytime diorama: a green floating island in a bright sky
## with a winding cobblestone path from a violet portal (back right) to the
## golden gate (back left), a castle tower, rune stones and trees by the
## path, smaller islands with waterfalls around it, and drifting clouds.
##
## Original procedural art (primitive meshes, procedural textures and
## shaders). Presentation only: the simulation never reads it.

const GATE_COLOR: Color = Color(1.0, 0.82, 0.35)
const RUNE_COLOR: Color = Color(0.4, 0.95, 1.0)
const GRASS_TINT: Color = Color(0.72, 1.0, 0.5)
const CLIFF_TINT: Color = Color(0.92, 0.68, 0.48)
const PATH_TINT: Color = Color(1.0, 0.93, 0.8)
const FLOWER_COLORS: Array[Color] = [Color(1.0, 0.95, 0.6), Color(1.0, 0.6, 0.7), Color(0.95, 0.95, 1.0), Color(1.0, 0.7, 0.3)]
const WATERFALL_SHADER: Shader = preload("res://src/vfx/waterfall.gdshader")
const CLOUD_SHADER: Shader = preload("res://src/vfx/cloud_puff.gdshader")

## The main island's outline: a rounded superellipse around this centre.
const ISLE_CENTER: Vector2 = Vector2(0.0, -1.2)
const ISLE_RADII: Vector2 = Vector2(12.6, 14.0)
const ISLE_POWER: float = 3.2
const ISLE_SEGMENTS: int = 96

var gate: Node3D
var portal: Node3D

var _gate_glow: StandardMaterial3D
var _clouds: Array[Node3D] = []
var _time: float = 0.0
var _flat_cache: Dictionary = {}


func build(p_layout: BattlefieldLayout, geometry: GridGeometry) -> void:
	layout = p_layout
	_geometry = geometry
	_rng.seed = 1357
	for child in get_children():
		child.queue_free()
	_build_main_island()
	for route in layout.routes:
		_build_route(route)
		_build_portal(route)
		portal = get_child(get_child_count() - 1) as Node3D
	_build_gate()
	_build_tower()
	_build_rune_stones()
	_build_trees()
	_build_scatter()
	_build_side_islands()
	_build_clouds()


func _process(delta: float) -> void:
	_time += delta
	for i in _clouds.size():
		var cloud := _clouds[i]
		cloud.position.x += delta * (0.25 + 0.05 * (i % 3))
		if cloud.position.x > 40.0:
			cloud.position.x = -40.0
	if _gate_glow != null:
		_gate_glow.emission_energy_multiplier = 1.4 + 0.3 * sin(_time * 2.0)


## Dims the gate's glow as hearts are lost (1 = full).
func set_core_health(fraction: float) -> void:
	if _gate_glow != null:
		_gate_glow.albedo_color = GATE_COLOR.lerp(Color(0.85, 0.3, 0.25), 1.0 - clampf(fraction, 0.0, 1.0))
		_gate_glow.emission = _gate_glow.albedo_color


func get_core_health_fill() -> float:
	return 1.0


# --- Island ----------------------------------------------------------------------

func _island_radius(angle: float) -> float:
	var c := absf(cos(angle))
	var s := absf(sin(angle))
	var r := pow(pow(c / ISLE_RADII.x, ISLE_POWER) + pow(s / ISLE_RADII.y, ISLE_POWER), -1.0 / ISLE_POWER)
	return r * (1.0 + 0.025 * sin(angle * 7.0 + 0.8) + 0.015 * sin(angle * 13.0 + 2.1))


func _isle_point(angle: float, factor: float = 1.0) -> Vector3:
	var r := _island_radius(angle) * factor
	return Vector3(ISLE_CENTER.x + cos(angle) * r, 0.0, ISLE_CENTER.y + sin(angle) * r)


func _inside_isle(p: Vector3, margin: float = 0.0) -> bool:
	var local := Vector2(p.x - ISLE_CENTER.x, p.z - ISLE_CENTER.y)
	return local.length() < _island_radius(local.angle()) - margin


func _build_main_island() -> void:
	var rim: Array[Vector3] = []
	for i in ISLE_SEGMENTS:
		rim.append(_isle_point(TAU * i / ISLE_SEGMENTS))
	var centre := Vector3(ISLE_CENTER.x, 0.0, ISLE_CENTER.y)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ISLE_SEGMENTS:
		for v: Vector3 in [centre, rim[i], rim[(i + 1) % ISLE_SEGMENTS]]:
			top.set_normal(Vector3.UP)
			top.add_vertex(v)
	_add_mesh("IslandTop", top.commit(), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.GRASS, GRASS_TINT, 0.18, true))
	# A grassy lip hanging over the cliff edge.
	var lip: Array[Vector3] = []
	for i in ISLE_SEGMENTS:
		var p := _isle_point(TAU * i / ISLE_SEGMENTS, 1.015)
		p.y = -0.55 - _rng.randf() * 0.35
		lip.append(p)
	_add_mesh("IslandLip", _band(rim, lip), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.GRASS, GRASS_TINT.darkened(0.15), 0.3, true))
	_cliff(lip, centre, [Vector2(0.99, -1.0), Vector2(0.95, -2.6), Vector2(0.82, -4.6), Vector2(0.6, -7.2), Vector2(0.34, -10.0), Vector2(0.1, -13.0)], 1.0)


## Rocky underside from a rim down to a point. rings: (radius factor, depth).
func _cliff(rim: Array[Vector3], centre: Vector3, rings: Array[Vector2], size: float, parent: Node3D = self) -> void:
	var previous: Array[Vector3] = rim
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rim.size()
	for k in rings.size():
		var ring: Array[Vector3] = []
		for i in count:
			var flat := Vector3(rim[i].x - centre.x, 0.0, rim[i].z - centre.z)
			var jitter := 1.0 + _rng.randf_range(-0.07, 0.07) * (k + 1) * 0.5
			var p := centre + flat * rings[k].x * jitter
			p.y = rim[i].y + rings[k].y * size + _rng.randf_range(-0.3, 0.3) * k * size
			ring.append(p)
		for i in count:
			var j := (i + 1) % count
			for v: Vector3 in [previous[i], ring[i], previous[j], previous[j], ring[i], ring[j]]:
				surface.add_vertex(v)
		previous = ring
	surface.generate_normals()
	_add_mesh("Cliff", surface.commit(), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, CLIFF_TINT, 0.3, true), parent)


func _band(upper: Array[Vector3], lower: Array[Vector3]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := upper.size()
	for i in count:
		var j := (i + 1) % count
		for v: Vector3 in [upper[i], lower[i], upper[j], upper[j], lower[i], lower[j]]:
			surface.add_vertex(v)
	surface.generate_normals()
	return surface.commit()


# --- Path ------------------------------------------------------------------------

func _build_route(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	var cobble := EnvironmentMaterials.make(EnvironmentMaterials.Surface.COBBLE, PATH_TINT, 0.6, true)
	var curb := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.82, 0.74, 0.62), 0.7, true)
	_add_mesh("RouteEdge", _strip(points, layout.route_width * 0.5 + 0.28, ROUTE_HEIGHT), Vector3.ZERO, curb)
	_add_mesh("Route", _strip(points, layout.route_width * 0.5, ROUTE_HEIGHT + 0.02), Vector3.ZERO, cobble)
	# Kerb stones along both edges.
	var stone := BoxMesh.new()
	stone.size = Vector3(0.36, 0.16, 0.5)
	var route := RoutePath.new(points)
	var d := 0.4
	while d < route.length - 0.4:
		var at := route.sample(d)
		var dir := route.direction_at(d)
		var side := Vector3(-dir.z, 0.0, dir.x)
		for sign_value: float in [-1.0, 1.0]:
			var kerb := _add_mesh("Kerb", stone, at + side * sign_value * (layout.route_width * 0.5 + 0.12) + Vector3(0, 0.08, 0), curb)
			kerb.rotation.y = atan2(dir.x, dir.z) + _rng.randf_range(-0.15, 0.15)
		d += 0.55


# --- Gate, tower and walls -----------------------------------------------------------

func _build_gate() -> void:
	var end := layout.routes[0][layout.routes[0].size() - 1] if not layout.routes.is_empty() else layout.rift_core_position
	gate = _group("Gate", layout.rift_core_position, 0.0)
	var facing := Vector3(end.x - layout.rift_core_position.x, 0.0, end.z - layout.rift_core_position.z)
	gate.rotation.y = atan2(facing.x, facing.z) if facing.length() > 0.1 else 0.0
	var stone := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.95, 0.9, 0.82), 0.8)
	var gold := _gold_material()
	_gate_glow = StandardMaterial3D.new()
	_gate_glow.albedo_color = GATE_COLOR
	_gate_glow.emission_enabled = true
	_gate_glow.emission = GATE_COLOR
	_gate_glow.emission_energy_multiplier = 1.4
	var span := 1.45
	var height := 2.6
	for x: float in [-span, span]:
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.7, height, 0.7)
		_add_mesh("GatePillar", pillar, Vector3(x, height * 0.5, 0), stone, gate)
		var cap := PrismMesh.new()
		cap.size = Vector3(0.8, 0.6, 0.8)
		_add_mesh("GateCap", cap, Vector3(x, height + 0.3, 0), gold, gate)
		var trim := BoxMesh.new()
		trim.size = Vector3(0.78, 0.18, 0.78)
		_add_mesh("GateTrim", trim, Vector3(x, height - 0.05, 0), gold, gate)
		var gem := SphereMesh.new()
		gem.radius = 0.16
		gem.height = 0.32
		_add_mesh("GateGem", gem, Vector3(x, height * 0.55, 0.37), _gate_glow, gate)
	# Golden arch.
	var arch := TorusMesh.new()
	arch.inner_radius = span - 0.25
	arch.outer_radius = span + 0.15
	arch.rings = 24
	arch.ring_segments = 8
	var arch_node := _add_mesh("GateArch", arch, Vector3(0, height - 0.2, 0), gold, gate)
	arch_node.rotation_degrees = Vector3(90, 0, 0)
	# Portcullis bars and the glow behind them.
	for i in 7:
		var bar := CylinderMesh.new()
		bar.top_radius = 0.05
		bar.bottom_radius = 0.05
		bar.height = height + 0.6
		bar.radial_segments = 6
		_add_mesh("GateBar", bar, Vector3(-span + 0.45 + i * (span * 2.0 - 0.9) / 6.0, (height + 0.6) * 0.5, 0.05), gold, gate)
	for y: float in [0.8, 1.8]:
		var rail := BoxMesh.new()
		rail.size = Vector3(span * 2.0 - 0.6, 0.1, 0.1)
		_add_mesh("GateRail", rail, Vector3(0, y, 0.05), gold, gate)
	var veil := QuadMesh.new()
	veil.size = Vector2(span * 2.0 - 0.6, height + 1.0)
	var veil_material := StandardMaterial3D.new()
	veil_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	veil_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil_material.albedo_color = Color(1.0, 0.85, 0.45, 0.55)
	_add_mesh("GateLight", veil, Vector3(0, (height + 1.0) * 0.5 - 0.2, -0.1), veil_material, gate)
	var light := OmniLight3D.new()
	light.light_color = GATE_COLOR
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position = Vector3(0, 1.6, 1.0)
	gate.add_child(light)
	core_light = light
	# Stone walls running off to each side of the gate.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var block := BoxMesh.new()
			block.size = Vector3(1.6, 1.3, 0.7)
			_add_mesh("Wall", block, Vector3(side * (span + 1.15 + k * 1.6), 0.65, -0.1), stone, gate)
			for m in 2:
				var merlon := BoxMesh.new()
				merlon.size = Vector3(0.5, 0.4, 0.7)
				_add_mesh("Merlon", merlon, Vector3(side * (span + 0.75 + k * 1.6 + m * 0.8), 1.5, -0.1), stone, gate)


func _build_tower() -> void:
	var at := layout.rift_core_position + Vector3(4.2, 0, -0.6)
	var tower := _group("Tower", at, 15.0)
	var stone := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.92, 0.88, 0.82), 0.7)
	var body := CylinderMesh.new()
	body.top_radius = 1.15
	body.bottom_radius = 1.35
	body.height = 4.6
	body.radial_segments = 14
	_add_mesh("TowerBody", body, Vector3(0, 2.3, 0), stone, tower)
	var crown := CylinderMesh.new()
	crown.top_radius = 1.45
	crown.bottom_radius = 1.3
	crown.height = 0.5
	crown.radial_segments = 14
	_add_mesh("TowerCrown", crown, Vector3(0, 4.85, 0), stone, tower)
	for i in 8:
		var angle := TAU * i / 8.0
		var merlon := BoxMesh.new()
		merlon.size = Vector3(0.5, 0.5, 0.35)
		var m := _add_mesh("Merlon", merlon, Vector3(cos(angle) * 1.3, 5.35, sin(angle) * 1.3), stone, tower)
		m.rotation.y = -angle + PI * 0.5
	var door := BoxMesh.new()
	door.size = Vector3(0.7, 1.1, 0.2)
	_add_mesh("TowerDoor", door, Vector3(0, 0.55, 1.3), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.45, 0.3, 0.2), 1.0), tower)
	var window := BoxMesh.new()
	window.size = Vector3(0.3, 0.5, 0.2)
	_add_mesh("TowerWindow", window, Vector3(0, 3.2, 1.22), EnvironmentMaterials.glow(Color(1.0, 0.8, 0.4), 0.8), tower)
	var flag_pole := CylinderMesh.new()
	flag_pole.top_radius = 0.04
	flag_pole.bottom_radius = 0.04
	flag_pole.height = 1.6
	_add_mesh("FlagPole", flag_pole, Vector3(0, 5.9, 0), _gold_material(), tower)
	var flag := BoxMesh.new()
	flag.size = Vector3(0.7, 0.42, 0.03)
	var flag_material := StandardMaterial3D.new()
	flag_material.albedo_color = Color(0.85, 0.2, 0.2)
	_add_mesh("Flag", flag, Vector3(0.38, 6.45, 0), flag_material, tower)


func _gold_material() -> StandardMaterial3D:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.76, 0.3)
	gold.metallic = 0.75
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = Color(0.4, 0.25, 0.05)
	return gold


# --- Rune stones, trees and scatter ------------------------------------------------------

func _build_rune_stones() -> void:
	for spot: Vector3 in [  # x, z, scale
		Vector3(-3.4, -4.6, 1.0), Vector3(3.6, -4.2, 1.0), Vector3(-10.3, -5.0, 0.9), Vector3(10.2, -3.0, 0.9),
		Vector3(0.0, -8.6, 0.8), Vector3(-10.0, 0.6, 0.8),
	]:
		var group := _group("RuneStone", Vector3(spot.x, 0, spot.y), _rng.randf_range(-25, 25))
		var rock := SphereMesh.new()
		rock.radius = 0.85 * spot.z
		rock.height = 1.2 * spot.z
		rock.radial_segments = 9
		rock.rings = 5
		var body := _add_mesh("Stone", rock, Vector3(0, 0.38 * spot.z, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.78, 0.8, 0.84), 0.9), group)
		body.scale = Vector3(1.0, 1.0, 0.85)
		var rune := BoxMesh.new()
		rune.size = Vector3(0.12, 0.5, 0.06)
		for k in 2:
			var stroke := _add_mesh("Rune", rune, Vector3(-0.12 + k * 0.24, 0.55 * spot.z, 0.66 * spot.z), EnvironmentMaterials.glow(RUNE_COLOR, 2.2), group)
			stroke.rotation_degrees = Vector3(-30, 0, 25 - k * 50)
		var light := OmniLight3D.new()
		light.light_color = RUNE_COLOR
		light.light_energy = 0.6
		light.omni_range = 2.2
		light.position = Vector3(0, 0.8, 0.9)
		group.add_child(light)


func _build_trees() -> void:
	# Pines inside the path's bend and round trees at the island's edges.
	for spot: Vector3 in [Vector3(0.6, -5.4, 1.25), Vector3(-4.4, -9.8, 0.9), Vector3(4.6, -10.6, 1.0), Vector3(10.6, -9.6, 0.9)]:
		_pine(Vector3(spot.x, 0, spot.y), spot.z)
	for spot: Vector3 in [Vector3(-10.6, 7.6, 1.2), Vector3(10.7, 7.2, 1.3), Vector3(-11.2, -10.2, 1.0), Vector3(11.4, 2.0, 0.9), Vector3(-2.2, -12.6, 0.8)]:
		_round_tree(Vector3(spot.x, 0, spot.y), spot.z)


func _pine(at: Vector3, size: float, parent: Node3D = self) -> void:
	var group := Node3D.new()
	group.name = "Pine"
	group.position = at
	parent.add_child(group)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12 * size
	trunk.bottom_radius = 0.18 * size
	trunk.height = 0.9 * size
	_add_mesh("Trunk", trunk, Vector3(0, 0.45 * size, 0), _flat(Color(0.45, 0.3, 0.18)), group)
	for k in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = (1.0 - k * 0.22) * size
		cone.height = 1.3 * size
		cone.radial_segments = 9
		_add_mesh("Needles", cone, Vector3(0, (1.1 + k * 0.7) * size, 0), _flat(Color(0.18, 0.5, 0.25).lightened(k * 0.06)), group)


func _round_tree(at: Vector3, size: float, parent: Node3D = self) -> void:
	var group := Node3D.new()
	group.name = "Tree"
	group.position = at
	parent.add_child(group)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16 * size
	trunk.bottom_radius = 0.26 * size
	trunk.height = 1.6 * size
	_add_mesh("Trunk", trunk, Vector3(0, 0.8 * size, 0), _flat(Color(0.48, 0.32, 0.2)), group)
	for offset: Vector4 in [Vector4(0, 2.1, 0, 1.0), Vector4(-0.55, 1.8, 0.2, 0.75), Vector4(0.6, 1.85, -0.1, 0.8), Vector4(0.1, 2.6, -0.2, 0.7)]:
		var crown := SphereMesh.new()
		crown.radius = offset.w * size
		crown.height = offset.w * size * 1.8
		crown.radial_segments = 10
		crown.rings = 6
		_add_mesh("Leaves", crown, Vector3(offset.x, offset.y, offset.z) * size, _flat(Color(0.32, 0.62, 0.22).lightened(offset.y * 0.05)), group)


func _flat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _flat_cache.has(key):
		return _flat_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	_flat_cache[key] = material
	return material


## Grass tufts, flowers and pebbles, kept off the path and the board.
func _build_scatter() -> void:
	var footprint := _geometry.footprint() * 0.5 + Vector2(1.0, 1.0)
	var tufts: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var flower_colors: Array[Color] = []
	var tries := 0
	while tufts.size() < 900 and tries < 8000:
		tries += 1
		var angle := _rng.randf() * TAU
		var p := _isle_point(angle, sqrt(_rng.randf()) * 0.96)
		if absf(p.x - layout.grid_center.x) < footprint.x and absf(p.z - layout.grid_center.z) < footprint.y:
			continue
		if _near_path(p, layout.route_width * 0.5 + 0.45) or p.distance_to(layout.rift_core_position) < 3.0:
			continue
		var scale := _rng.randf_range(0.6, 1.2)
		if _rng.randf() < 0.12:
			flowers.append(Transform3D(Basis().scaled(Vector3.ONE * scale), p + Vector3(0, 0.12, 0)))
			flower_colors.append(FLOWER_COLORS[_rng.randi() % FLOWER_COLORS.size()])
			continue
		for cross in 2:
			tufts.append(Transform3D(Basis(Vector3.UP, _rng.randf() * PI + cross * PI * 0.5).scaled(Vector3.ONE * scale), p))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.6, 0.45)
	quad.center_offset = Vector3(0, 0.22, 0)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = tufts.size()
	for i in tufts.size():
		multimesh.set_instance_transform(i, tufts[i])
	var tuft_node := MultiMeshInstance3D.new()
	tuft_node.name = "GrassTufts"
	tuft_node.multimesh = multimesh
	var tuft_material := EnvironmentMaterials.grass_tuft().duplicate() as StandardMaterial3D
	tuft_material.albedo_color = GRASS_TINT
	tuft_node.material_override = tuft_material
	tuft_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tuft_node)
	var bloom := SphereMesh.new()
	bloom.radius = 0.11
	bloom.height = 0.16
	bloom.radial_segments = 6
	bloom.rings = 3
	var flower_mesh := MultiMesh.new()
	flower_mesh.transform_format = MultiMesh.TRANSFORM_3D
	flower_mesh.use_colors = true
	flower_mesh.mesh = bloom
	flower_mesh.instance_count = flowers.size()
	for i in flowers.size():
		flower_mesh.set_instance_transform(i, flowers[i])
		flower_mesh.set_instance_color(i, flower_colors[i])
	var flower_node := MultiMeshInstance3D.new()
	flower_node.name = "Flowers"
	flower_node.multimesh = flower_mesh
	var flower_material := StandardMaterial3D.new()
	flower_material.vertex_color_use_as_albedo = true
	flower_material.emission_enabled = true
	flower_material.emission = Color(0.15, 0.12, 0.1)
	flower_node.material_override = flower_material
	flower_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flower_node)
	# A few grey boulders near the edges.
	for i in 10:
		var angle := _rng.randf() * TAU
		var p := _isle_point(angle, _rng.randf_range(0.82, 0.93))
		if _near_path(p, layout.route_width * 0.5 + 0.8) or p.distance_to(layout.rift_core_position) < 3.5:
			continue
		var rock := SphereMesh.new()
		var r := _rng.randf_range(0.3, 0.6)
		rock.radius = r
		rock.height = r * 1.3
		rock.radial_segments = 7
		rock.rings = 4
		_add_mesh("Boulder", rock, p + Vector3(0, r * 0.3, 0), EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.8, 0.8, 0.82), 1.0))


func _near_path(p: Vector3, margin: float) -> bool:
	for route in layout.routes:
		for i in range(route.size() - 1):
			var closest := Geometry3D.get_closest_point_to_segment(p, Vector3(route[i].x, 0, route[i].z), Vector3(route[i + 1].x, 0, route[i + 1].z))
			if closest.distance_to(p) < margin:
				return true
		if p.distance_to(Vector3(route[0].x, 0, route[0].z)) < 3.0:
			return true
	return false


# --- Distant islands, waterfalls and clouds ------------------------------------------------

func _build_side_islands() -> void:
	# x, y, z, radius; then what stands on it.
	var islands: Array[Array] = [
		[Vector4(-1.0, 1.2, -22.0, 4.2), "fountain"],
		[Vector4(-17.0, -1.5, -14.0, 3.6), "pines"],
		[Vector4(17.5, -0.5, -15.5, 3.8), "tree"],
		[Vector4(-18.0, -5.0, 6.0, 3.2), "tree"],
		[Vector4(18.5, -4.0, 9.0, 3.4), "pines"],
		[Vector4(9.0, -2.0, -24.0, 2.6), "rock"],
	]
	for entry in islands:
		var spec: Vector4 = entry[0]
		var group := _group("SkyIsland", Vector3(spec.x, spec.y, spec.z), 0.0)
		var rim: Array[Vector3] = []
		var segments := 28
		for i in segments:
			var angle := TAU * i / segments
			var r := spec.w * (1.0 + 0.08 * sin(angle * 3.0 + spec.x))
			rim.append(Vector3(cos(angle) * r, 0.0, sin(angle) * r))
		var top := SurfaceTool.new()
		top.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in segments:
			for v: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % segments]]:
				top.set_normal(Vector3.UP)
				top.add_vertex(v)
		_add_mesh("IslandTop", top.commit(), Vector3.ZERO, EnvironmentMaterials.make(EnvironmentMaterials.Surface.GRASS, GRASS_TINT, 0.3, true), group)
		_cliff(rim, Vector3.ZERO, [Vector2(0.98, -0.7), Vector2(0.8, -2.0), Vector2(0.5, -3.6), Vector2(0.12, -5.5)], spec.w / 3.5, group)
		match str(entry[1]):
			"fountain":
				_fountain(group)
			"pines":
				_pine(Vector3(-0.8, 0, 0.3), 0.9, group)
				_pine(Vector3(0.9, 0, -0.6), 1.1, group)
			"tree":
				_round_tree(Vector3(0.2, 0, 0), 1.0, group)
		if str(entry[1]) != "rock":
			_waterfall(group, rim[int(segments * 0.25)], spec.w * 2.2)
		var bob := group.create_tween().set_loops()
		bob.tween_property(group, "position:y", spec.y + 0.3, 3.0 + spec.w * 0.4).set_trans(Tween.TRANS_SINE)
		bob.tween_property(group, "position:y", spec.y - 0.3, 3.0 + spec.w * 0.4).set_trans(Tween.TRANS_SINE)
	# A stream spilling off the main island's left cliff.
	for angle: float in [PI * 0.72, PI * 0.2]:
		var spill := _group("MainFalls", _isle_point(angle, 1.0) + Vector3(0, -0.2, 0), 0.0)
		_waterfall(spill, Vector3.ZERO, 8.0)


## A small ring fountain with brass cogs, the back island's landmark.
func _fountain(parent: Node3D) -> void:
	var stone := EnvironmentMaterials.make(EnvironmentMaterials.Surface.ROCK, Color(0.9, 0.86, 0.8), 0.8)
	var basin := CylinderMesh.new()
	basin.top_radius = 1.6
	basin.bottom_radius = 1.7
	basin.height = 0.7
	basin.radial_segments = 16
	_add_mesh("Basin", basin, Vector3(0, 0.35, 0), stone, parent)
	var water := CylinderMesh.new()
	water.top_radius = 1.35
	water.bottom_radius = 1.35
	water.height = 0.05
	_add_mesh("Water", water, Vector3(0, 0.66, 0), EnvironmentMaterials.glow(Color(0.45, 0.78, 1.0), 0.6), parent)
	var cog := TorusMesh.new()
	cog.inner_radius = 0.7
	cog.outer_radius = 1.0
	cog.rings = 16
	cog.ring_segments = 6
	var cog_node := _add_mesh("Cog", cog, Vector3(0, 1.9, 0), _gold_material(), parent)
	cog_node.rotation_degrees = Vector3(90, 0, 0)
	for i in 8:
		var tooth := BoxMesh.new()
		tooth.size = Vector3(0.3, 0.3, 0.25)
		var angle := TAU * i / 8.0
		_add_mesh("CogTooth", tooth, Vector3(cos(angle) * 1.1, 1.9 + sin(angle) * 1.1, 0), _gold_material(), parent).rotation.z = angle
	var spin := cog_node.create_tween().set_loops()
	spin.tween_property(cog_node, "rotation:y", TAU, 12.0).as_relative()


func _waterfall(parent: Node3D, at: Vector3, length: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = WATERFALL_SHADER
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.3, length)
	var node := _add_mesh("Waterfall", sheet, at + Vector3(0, -length * 0.5 + 0.1, 0.25), material, parent)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Face the camera side regardless of the island's spin.
	node.global_rotation = Vector3.ZERO


func _build_clouds() -> void:
	_clouds.clear()
	for i in 16:
		var material := ShaderMaterial.new()
		material.shader = CLOUD_SHADER
		material.set_shader_parameter("seed", float(i) * 1.37)
		material.set_shader_parameter("opacity", _rng.randf_range(0.75, 0.95))
		var quad := QuadMesh.new()
		var w := _rng.randf_range(9.0, 16.0)
		quad.size = Vector2(w, w * 0.55)
		var angle := _rng.randf() * TAU
		var dist := _rng.randf_range(17.0, 30.0)
		var y := _rng.randf_range(-14.0, -5.0) if i % 3 != 0 else _rng.randf_range(-3.0, 2.0)
		var node := _add_mesh("Cloud", quad, Vector3(cos(angle) * dist, y, sin(angle) * dist * 0.8 - 2.0), material)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.sorting_offset = -10.0
		_clouds.append(node)
