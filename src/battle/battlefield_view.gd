class_name BattlefieldView
extends Node3D
## Builds the battlefield from a BattlefieldLayout: a post-apocalyptic
## wasteland of cracked earth, broken roads, rusted wrecks and ruins around
## the grid, routes, Rifts and the Rift Core. Presentation only.
##
## Original interim environment art: primitive shapes with procedural
## textures (WastelandMaterials). Production environment art replaces it in
## Stage 9. Set dressing stays outside the gameplay bounds so it never hides
## the grid, routes or enemies.

const ROUTE_HEIGHT: float = 0.06
const PLATFORM_MARGIN: float = 0.5

const RIFT_COLOR: Color = Color(0.62, 0.32, 1.0)
const CORE_COLOR: Color = Color(0.35, 0.9, 0.95)
const WARM_LIGHT: Color = Color(1.0, 0.62, 0.3)




var layout: BattlefieldLayout
var core_light: OmniLight3D


func build(p_layout: BattlefieldLayout, geometry: GridGeometry) -> void:
	layout = p_layout
	for child in get_children():
		child.queue_free()
	_build_ground()
	_build_platform(geometry)
	for route in layout.routes:
		_build_route(route)
		_build_rift(route)
	_build_core()
	_build_set_dressing()
	_build_ash()


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 90.0)
	_add_mesh("Ground", plane, Vector3.ZERO, WastelandMaterials.make(WastelandMaterials.Surface.GROUND, Color(0.66, 0.62, 0.58), 0.16, true))


func _build_platform(geometry: GridGeometry) -> void:
	var footprint := geometry.footprint()
	var box := BoxMesh.new()
	var height := layout.grid_center.y
	box.size = Vector3(footprint.x + PLATFORM_MARGIN * 2.0, height, footprint.y + PLATFORM_MARGIN * 2.0)
	var pos := Vector3(layout.grid_center.x, height * 0.5, layout.grid_center.z)
	_add_mesh("GridPlatform", box, pos, WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.85, 0.8, 0.74), 0.22, true))


func _build_route(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	var half := layout.route_width * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	surface.set_tangent(Plane(1, 0, 0, 1))
	# u runs across the road (0..1), v along it (one texture per road width),
	# so the faded centre line follows the route.
	var travelled := 0.0
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var segment := a.distance_to(b)
		var side_a := _side_vector(points, i) * half
		var side_b := _side_vector(points, i + 1) * half
		var y := Vector3(0.0, ROUTE_HEIGHT, 0.0)
		var v := [a - side_a + y, a + side_a + y, b - side_b + y, b + side_b + y]
		var v0 := travelled / layout.route_width
		var v1 := (travelled + segment) / layout.route_width
		var uvs := [Vector2(0, v0), Vector2(1, v0), Vector2(0, v1), Vector2(1, v1)]
		for index: int in [0, 2, 1, 1, 2, 3]:
			surface.set_uv(uvs[index])
			surface.add_vertex(v[index])
		travelled += segment
	surface.generate_tangents()
	var mesh := surface.commit()
	_add_mesh("Route", mesh, Vector3.ZERO, WastelandMaterials.make(WastelandMaterials.Surface.ASPHALT, Color.WHITE, 1.0, false, false))


## Horizontal unit vector perpendicular to the route at a point (mitred).
func _side_vector(points: PackedVector3Array, i: int) -> Vector3:
	var dir := Vector3.ZERO
	if i > 0:
		dir += (points[i] - points[i - 1]).normalized()
	if i < points.size() - 1:
		dir += (points[i + 1] - points[i]).normalized()
	dir.y = 0.0
	dir = dir.normalized()
	return Vector3(-dir.z, 0.0, dir.x)


func _build_rift(route: PackedVector3Array) -> void:
	if route.size() < 2:
		return
	var rift := Node3D.new()
	rift.name = "Rift"
	add_child(rift)
	rift.position = route[0]
	var forward := (route[1] - route[0])
	forward.y = 0.0
	rift.look_at(rift.position + forward.normalized(), Vector3.UP)

	var ring := TorusMesh.new()
	ring.inner_radius = 1.25
	ring.outer_radius = 1.55
	ring.rings = 32
	var ring_instance := _add_mesh("RiftRing", ring, Vector3(0, 1.6, 0), WastelandMaterials.glow(RIFT_COLOR, 2.5), rift)
	ring_instance.rotation_degrees = Vector3(90, 0, 0)

	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.25
	disc.height = 0.04
	var disc_material := PlaceholderMaterials.make_overlay(Color(0.45, 0.2, 0.85, 0.55))
	var disc_instance := _add_mesh("RiftVeil", disc, Vector3(0, 1.6, 0), disc_material, rift)
	disc_instance.rotation_degrees = Vector3(90, 0, 0)

	# Torn ground and scorched debris around the tear.
	for i in 7:
		var angle := TAU * i / 7.0
		var shard := PrismMesh.new()
		shard.size = Vector3(0.5, 0.9 + 0.35 * (i % 3), 0.45)
		var shard_instance := _add_mesh("RiftShard%d" % i, shard,
			Vector3(cos(angle) * 1.9, 0.35, sin(angle) * 0.9 - 0.3), WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.35, 0.3, 0.32), 0.8), rift)
		shard_instance.rotation_degrees = Vector3(18.0 * sin(angle * 3.0), rad_to_deg(angle), 22.0 * cos(angle))
	var scorch := CylinderMesh.new()
	scorch.top_radius = 2.4
	scorch.bottom_radius = 2.4
	scorch.height = 0.02
	_add_mesh("RiftScorch", scorch, Vector3(0, 0.015, 0), WastelandMaterials.make(WastelandMaterials.Surface.GROUND, Color(0.3, 0.22, 0.3), 0.5), rift)

	var light := OmniLight3D.new()
	light.light_color = RIFT_COLOR
	light.light_energy = 1.5
	light.omni_range = 5.0
	light.position = Vector3(0, 1.6, -0.5)
	rift.add_child(light)


func _build_core() -> void:
	# A salvaged reactor: the Core crystal caged in rusted steel on a
	# cracked concrete plinth.
	var core := Node3D.new()
	core.name = "RiftCore"
	add_child(core)
	core.position = layout.rift_core_position

	var base := CylinderMesh.new()
	base.top_radius = 1.5
	base.bottom_radius = 1.8
	base.height = 0.5
	base.radial_segments = 10
	_add_mesh("CoreBase", base, Vector3(0, 0.25, 0), WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color.WHITE, 0.6), core)
	for i in 4:
		var angle := TAU * i / 4.0 + PI / 4.0
		var strut := BoxMesh.new()
		strut.size = Vector3(0.22, 3.0, 0.22)
		var strut_instance := _add_mesh("CoreStrut%d" % i, strut, Vector3(cos(angle) * 1.05, 1.9, sin(angle) * 1.05), WastelandMaterials.make(WastelandMaterials.Surface.RUST, Color.WHITE, 0.9), core)
		strut_instance.rotation_degrees = Vector3(0, -rad_to_deg(angle), 6.0)
	for h: float in [1.0, 2.9]:
		var band := TorusMesh.new()
		band.inner_radius = 1.0
		band.outer_radius = 1.2
		band.rings = 24
		band.ring_segments = 6
		_add_mesh("CoreBand", band, Vector3(0, h, 0), WastelandMaterials.make(WastelandMaterials.Surface.RUST, Color(0.85, 0.8, 0.75), 1.2), core)

	var upper := PrismMesh.new()
	upper.size = Vector3(1.0, 1.4, 1.0)
	_add_mesh("CoreCrystalUpper", upper, Vector3(0, 2.0, 0), WastelandMaterials.glow(CORE_COLOR, 2.5), core)
	var lower := PrismMesh.new()
	lower.size = Vector3(1.0, 0.9, 1.0)
	var lower_instance := _add_mesh("CoreCrystalLower", lower, Vector3(0, 0.85, 0), WastelandMaterials.glow(CORE_COLOR, 2.5), core)
	lower_instance.rotation_degrees = Vector3(180, 0, 0)

	var light := OmniLight3D.new()
	light.name = "CoreLight"
	light.light_color = CORE_COLOR
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.position = Vector3(0, 1.8, 0)
	core.add_child(light)
	core_light = light


## Wrecks, ruins and debris placed outside the gameplay bounds.
func _build_set_dressing() -> void:
	var b := layout.gameplay_bounds
	var back := b.position.z - 1.2   # behind the far route
	var front := b.end.z + 1.0       # nearest the camera: keep it low
	var left := b.position.x - 1.5   # behind the Core
	var right := b.end.x + 1.5       # beyond the Rifts

	# Ruined buildings along the back edge.
	_ruin(Vector3(-9.0, 0, back - 4.0), 8.0, 5.5)
	_ruin(Vector3(1.5, 0, back - 5.5), -4.0, 7.0)
	_ruin(Vector3(12.0, 0, back - 3.5), 15.0, 4.5)
	# Wrecked cars along the roadsides.
	_car(Vector3(-4.0, 0, back - 0.6), 12.0, 4.0)
	_car(Vector3(7.5, 0, back - 0.8), -165.0, -6.0)
	_car(Vector3(right + 1.5, 0, -2.5), 95.0, 3.0)
	_car(Vector3(4.0, 0, front + 0.6), 170.0, 0.0)
	# Jersey barriers, barrels and tyres.
	_barrier(Vector3(-1.0, 0, back + 0.1), 3.0)
	_barrier(Vector3(10.5, 0, back - 0.2), -8.0)
	_barrier(Vector3(-7.5, 0, front + 0.3), 4.0)
	_barrier(Vector3(9.0, 0, front + 0.4), -6.0)
	_barrels(Vector3(-11.5, 0, back + 0.3))
	_barrels(Vector3(right + 0.6, 0, 3.2))
	_barrels(Vector3(left - 0.5, 0, 4.8))
	_barrels(Vector3(-2.5, 0, front + 0.4))
	_tyres(Vector3(5.0, 0, back - 0.1))
	_tyres(Vector3(left - 1.0, 0, -5.5))
	# Leaning utility poles and dead trees.
	_pole(Vector3(-6.0, 0, back - 2.0), 8.0)
	_pole(Vector3(4.5, 0, back - 2.4), -5.0)
	_pole(Vector3(right + 2.5, 0, 6.0), 12.0)
	_dead_tree(Vector3(left - 2.0, 0, 1.5))
	_dead_tree(Vector3(right + 3.0, 0, -6.5))
	_dead_tree(Vector3(-13.0, 0, back - 1.5))
	for spot: Vector3 in [Vector3(-10.0, 0, front + 0.5), Vector3(0.5, 0, front + 0.7), Vector3(right + 0.5, 0, -6.0), Vector3(left - 0.6, 0, -2.0)]:
		_rubble(spot)


func _ruin(at: Vector3, yaw: float, height: float) -> void:
	var ruin := _group("Ruin", at, yaw)
	var concrete := WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.82, 0.78, 0.72), 0.35, true)
	# Two broken walls in an L with jagged, uneven tops.
	# Each piece: centre x, centre z, size x, size z, height factor.
	var pieces: Array[PackedFloat32Array] = [
		PackedFloat32Array([-2.0, 0.0, 1.6, 0.35, 1.0]),
		PackedFloat32Array([-0.4, 0.0, 1.6, 0.35, 0.72]),
		PackedFloat32Array([1.2, 0.0, 1.6, 0.35, 0.45]),
		PackedFloat32Array([2.4, 0.0, 0.8, 0.35, 0.22]),
		PackedFloat32Array([-2.8, 0.9, 0.35, 1.5, 0.85]),
		PackedFloat32Array([-2.8, 2.4, 0.35, 1.5, 0.5]),
	]
	for p in pieces:
		var wall := BoxMesh.new()
		var h := height * p[4]
		wall.size = Vector3(p[2], h, p[3])
		_add_mesh("Wall", wall, Vector3(p[0], h * 0.5, -p[1]), concrete, ruin)
	# Window holes read as dark insets.
	var hole := BoxMesh.new()
	hole.size = Vector3(0.7, 0.8, 0.4)
	_add_mesh("Window", hole, Vector3(-2.0, height * 0.65, 0.0), WastelandMaterials.make(WastelandMaterials.Surface.ASPHALT, Color(0.2, 0.18, 0.16), 1.0), ruin)
	# Exposed rebar.
	for i in 4:
		var bar := CylinderMesh.new()
		bar.top_radius = 0.03
		bar.bottom_radius = 0.03
		bar.height = 0.9
		var bar_instance := _add_mesh("Rebar", bar, Vector3(-0.7 + i * 0.35, height * 0.72 + 0.35, 0.0), WastelandMaterials.make(WastelandMaterials.Surface.RUST, Color.WHITE, 2.0), ruin)
		bar_instance.rotation_degrees = Vector3(0, 0, -20.0 + i * 13.0)


func _car(at: Vector3, yaw: float, roll: float) -> void:
	var car := _group("Wreck", at, yaw)
	car.rotation_degrees.z = roll
	var shell := WastelandMaterials.make(WastelandMaterials.Surface.RUST, Color(0.9, 0.82, 0.75), 0.8)
	var body := BoxMesh.new()
	body.size = Vector3(4.0, 0.75, 1.8)
	_add_mesh("Body", body, Vector3(0, 0.65, 0), shell, car)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(2.0, 0.65, 1.6)
	var cabin_instance := _add_mesh("Cabin", cabin, Vector3(-0.3, 1.33, 0), shell, car)
	cabin_instance.rotation_degrees = Vector3(0, 0, -4.0)
	var glassless := BoxMesh.new()
	glassless.size = Vector3(1.7, 0.45, 1.62)
	_add_mesh("Windows", glassless, Vector3(-0.3, 1.38, 0), WastelandMaterials.make(WastelandMaterials.Surface.ASPHALT, Color(0.15, 0.13, 0.12), 1.0), car)
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.38
	tyre.bottom_radius = 0.38
	tyre.height = 0.3
	for corner: Vector2 in [Vector2(1.3, 0.85), Vector2(-1.3, 0.85), Vector2(1.3, -0.85)]:  # one wheel missing
		var wheel := _add_mesh("Tyre", tyre, Vector3(corner.x, 0.36, corner.y), WastelandMaterials.make(WastelandMaterials.Surface.ASPHALT, Color(0.35, 0.33, 0.32), 1.5), car)
		wheel.rotation_degrees = Vector3(90, 0, 0)


func _barrier(at: Vector3, yaw: float) -> void:
	var barrier := _group("Barrier", at, yaw)
	var concrete := WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color.WHITE, 0.8)
	var foot := BoxMesh.new()
	foot.size = Vector3(2.4, 0.3, 0.7)
	_add_mesh("Foot", foot, Vector3(0, 0.15, 0), concrete, barrier)
	var wall := BoxMesh.new()
	wall.size = Vector3(2.4, 0.6, 0.32)
	_add_mesh("Wall", wall, Vector3(0, 0.6, 0), concrete, barrier)
	# Faded hazard paint band.
	var band := BoxMesh.new()
	band.size = Vector3(2.42, 0.12, 0.34)
	_add_mesh("Band", band, Vector3(0, 0.72, 0), WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.95, 0.62, 0.18), 0.8), barrier)


func _barrels(at: Vector3) -> void:
	var group := _group("Barrels", at, at.x * 17.0)
	var drum := CylinderMesh.new()
	drum.top_radius = 0.32
	drum.bottom_radius = 0.32
	drum.height = 0.9
	drum.radial_segments = 14
	var tints: Array[Color] = [Color(0.9, 0.75, 0.6), Color(0.55, 0.6, 0.5), Color(0.8, 0.55, 0.4)]
	_add_mesh("Barrel", drum, Vector3(0, 0.45, 0), WastelandMaterials.make(WastelandMaterials.Surface.RUST, tints[0], 1.4), group)
	_add_mesh("Barrel", drum, Vector3(0.7, 0.45, 0.15), WastelandMaterials.make(WastelandMaterials.Surface.RUST, tints[1], 1.4), group)
	var tipped := _add_mesh("Barrel", drum, Vector3(0.2, 0.32, 0.8), WastelandMaterials.make(WastelandMaterials.Surface.RUST, tints[2], 1.4), group)
	tipped.rotation_degrees = Vector3(90, 30, 0)
	# A faint ember glow from one drum.
	var light := OmniLight3D.new()
	light.light_color = WARM_LIGHT
	light.light_energy = 0.6
	light.omni_range = 2.5
	light.position = Vector3(0, 1.1, 0)
	group.add_child(light)
	var ember := CylinderMesh.new()
	ember.top_radius = 0.28
	ember.bottom_radius = 0.28
	ember.height = 0.02
	_add_mesh("Embers", ember, Vector3(0, 0.91, 0), WastelandMaterials.glow(WARM_LIGHT, 2.0), group)


func _tyres(at: Vector3) -> void:
	var group := _group("Tyres", at, 0.0)
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.2
	tyre.outer_radius = 0.42
	tyre.rings = 16
	tyre.ring_segments = 8
	for i in 3:
		var t := _add_mesh("Tyre", tyre, Vector3(0.05 * i, 0.12 + 0.22 * i, 0.04 * i), WastelandMaterials.make(WastelandMaterials.Surface.ASPHALT, Color(0.4, 0.38, 0.36), 1.5), group)
		t.rotation_degrees = Vector3(4.0 * i, 0, -3.0 * i)


func _pole(at: Vector3, lean: float) -> void:
	var pole := _group("Pole", at, 0.0)
	pole.rotation_degrees = Vector3(0, at.x * 11.0, lean)
	var wood := WastelandMaterials.make(WastelandMaterials.Surface.RUST, Color(0.45, 0.36, 0.3), 1.0)
	var post := CylinderMesh.new()
	post.top_radius = 0.1
	post.bottom_radius = 0.14
	post.height = 6.5
	_add_mesh("Post", post, Vector3(0, 3.25, 0), wood, pole)
	var arm := BoxMesh.new()
	arm.size = Vector3(1.8, 0.12, 0.12)
	_add_mesh("Arm", arm, Vector3(0, 5.9, 0), wood, pole)
	for x: float in [-0.8, 0.8]:
		var insulator := CylinderMesh.new()
		insulator.top_radius = 0.05
		insulator.bottom_radius = 0.07
		insulator.height = 0.2
		_add_mesh("Insulator", insulator, Vector3(x, 6.05, 0), WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.7, 0.75, 0.7), 2.0), pole)


func _dead_tree(at: Vector3) -> void:
	var tree := _group("DeadTree", at, at.z * 23.0)
	var bark := WastelandMaterials.make(WastelandMaterials.Surface.GROUND, Color(0.3, 0.25, 0.22), 1.2)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.1
	trunk.bottom_radius = 0.26
	trunk.height = 3.6
	var trunk_instance := _add_mesh("Trunk", trunk, Vector3(0, 1.8, 0), bark, tree)
	trunk_instance.rotation_degrees = Vector3(0, 0, 5)
	var branches: Array[Vector4] = [  # height, yaw, tilt, length
		Vector4(2.3, 0.0, 50.0, 1.4), Vector4(2.8, 130.0, 40.0, 1.1), Vector4(1.7, 240.0, 60.0, 1.0), Vector4(3.2, 300.0, 30.0, 0.8),
	]
	for br in branches:
		var limb := CylinderMesh.new()
		limb.top_radius = 0.02
		limb.bottom_radius = 0.08
		limb.height = br.w
		var pivot := Node3D.new()
		tree.add_child(pivot)
		pivot.position = Vector3(0, br.x, 0)
		pivot.rotation_degrees = Vector3(0, br.y, br.z)
		_add_mesh("Branch", limb, Vector3(0, br.w * 0.5, 0), bark, pivot)


func _rubble(at: Vector3) -> void:
	var pile := _group("Rubble", at, at.x * 31.0)
	var concrete := WastelandMaterials.make(WastelandMaterials.Surface.CONCRETE, Color(0.8, 0.76, 0.7), 1.0)
	for i in 5:
		var chunk := BoxMesh.new()
		var size := 0.25 + 0.12 * (i % 3)
		chunk.size = Vector3(size * 1.4, size, size)
		var piece := _add_mesh("Chunk", chunk, Vector3((i - 2) * 0.35, size * 0.4, (i % 2) * 0.3), concrete, pile)
		piece.rotation_degrees = Vector3(15.0 * i, 37.0 * i, 10.0 * (i - 2))


## Slowly falling ash over the whole battlefield.
func _build_ash() -> void:
	var ash := CPUParticles3D.new()
	ash.name = "Ash"
	ash.amount = 90
	ash.lifetime = 9.0
	ash.preprocess = 9.0
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(18.0, 0.5, 12.0)
	ash.position = Vector3(0, 9.0, 0)
	ash.direction = Vector3(0.3, -1.0, 0.1)
	ash.spread = 15.0
	ash.gravity = Vector3(0.15, -0.35, 0.0)
	ash.initial_velocity_min = 0.3
	ash.initial_velocity_max = 0.7
	ash.scale_amount_min = 0.6
	ash.scale_amount_max = 1.4
	var flake := QuadMesh.new()
	flake.size = Vector2(0.06, 0.06)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.85, 0.8, 0.75, 0.7)
	flake.material = material
	ash.mesh = flake
	add_child(ash)


func _group(node_name: String, at: Vector3, yaw: float) -> Node3D:
	var group := Node3D.new()
	group.name = node_name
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
