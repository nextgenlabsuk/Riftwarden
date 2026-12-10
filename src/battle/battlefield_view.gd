class_name BattlefieldView
extends Node3D
## Builds the greybox battlefield (ground, grid platform, routes, Rifts and
## the Rift Core) from a BattlefieldLayout. Presentation only.
##
## Everything here is original placeholder geometry; it is replaced with
## production environment art in Stage 9.

const ROUTE_HEIGHT: float = 0.03
const PLATFORM_MARGIN: float = 0.5

const GROUND_COLOR: Color = Color(0.2, 0.22, 0.26)
const PLATFORM_COLOR: Color = Color(0.36, 0.38, 0.42)
const ROUTE_COLOR: Color = Color(0.42, 0.34, 0.3)
const RIFT_COLOR: Color = Color(0.62, 0.32, 1.0)
const CORE_COLOR: Color = Color(0.35, 0.9, 0.95)
const ROCK_COLOR: Color = Color(0.3, 0.3, 0.33)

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


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(80.0, 60.0)
	_add_mesh("Ground", plane, Vector3.ZERO, PlaceholderMaterials.make(GROUND_COLOR, 0.0, 0.95))


func _build_platform(geometry: GridGeometry) -> void:
	var footprint := geometry.footprint()
	var box := BoxMesh.new()
	var height := layout.grid_center.y
	box.size = Vector3(footprint.x + PLATFORM_MARGIN * 2.0, height, footprint.y + PLATFORM_MARGIN * 2.0)
	var pos := Vector3(layout.grid_center.x, height * 0.5, layout.grid_center.z)
	_add_mesh("GridPlatform", box, pos, PlaceholderMaterials.make(PLATFORM_COLOR))


func _build_route(points: PackedVector3Array) -> void:
	if points.size() < 2:
		return
	var half := layout.route_width * 0.5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var side_a := _side_vector(points, i) * half
		var side_b := _side_vector(points, i + 1) * half
		var y := Vector3(0.0, ROUTE_HEIGHT, 0.0)
		var v := [a - side_a + y, a + side_a + y, b - side_b + y, b + side_b + y]
		for index in [0, 2, 1, 1, 2, 3]:
			surface.set_uv(Vector2(v[index].x, v[index].z) * 0.25)
			surface.add_vertex(v[index])
	var mesh := surface.commit()
	_add_mesh("Route", mesh, Vector3.ZERO, PlaceholderMaterials.make(ROUTE_COLOR, 0.0, 0.9))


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
	var ring_instance := _add_mesh("RiftRing", ring, Vector3(0, 1.6, 0), PlaceholderMaterials.make(RIFT_COLOR, 2.0), rift)
	ring_instance.rotation_degrees = Vector3(90, 0, 0)

	var disc := CylinderMesh.new()
	disc.top_radius = 1.25
	disc.bottom_radius = 1.25
	disc.height = 0.04
	var disc_material := PlaceholderMaterials.make_overlay(Color(0.45, 0.2, 0.85, 0.55))
	var disc_instance := _add_mesh("RiftVeil", disc, Vector3(0, 1.6, 0), disc_material, rift)
	disc_instance.rotation_degrees = Vector3(90, 0, 0)

	var light := OmniLight3D.new()
	light.light_color = RIFT_COLOR
	light.light_energy = 1.5
	light.omni_range = 5.0
	light.position = Vector3(0, 1.6, -0.5)
	rift.add_child(light)


func _build_core() -> void:
	var core := Node3D.new()
	core.name = "RiftCore"
	add_child(core)
	core.position = layout.rift_core_position

	var base := CylinderMesh.new()
	base.top_radius = 1.4
	base.bottom_radius = 1.7
	base.height = 0.5
	_add_mesh("CoreBase", base, Vector3(0, 0.25, 0), PlaceholderMaterials.make(PLATFORM_COLOR), core)

	var upper := PrismMesh.new()
	upper.size = Vector3(1.0, 1.4, 1.0)
	_add_mesh("CoreCrystalUpper", upper, Vector3(0, 2.0, 0), PlaceholderMaterials.make(CORE_COLOR, 2.5), core)
	var lower := PrismMesh.new()
	lower.size = Vector3(1.0, 0.9, 1.0)
	var lower_instance := _add_mesh("CoreCrystalLower", lower, Vector3(0, 0.85, 0), PlaceholderMaterials.make(CORE_COLOR, 2.5), core)
	lower_instance.rotation_degrees = Vector3(180, 0, 0)

	var ring := TorusMesh.new()
	ring.inner_radius = 1.0
	ring.outer_radius = 1.12
	ring.rings = 32
	var ring_instance := _add_mesh("CoreRing", ring, Vector3(0, 1.4, 0), PlaceholderMaterials.make(CORE_COLOR, 1.5), core)
	ring_instance.rotation_degrees = Vector3(20, 0, 0)

	var light := OmniLight3D.new()
	light.name = "CoreLight"
	light.light_color = CORE_COLOR
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.position = Vector3(0, 1.8, 0)
	core.add_child(light)
	core_light = light


## Rocks and pillars placed outside the gameplay bounds so they never hide
## the grid, routes or enemies.
func _build_set_dressing() -> void:
	var bounds := layout.gameplay_bounds
	var far_z := bounds.position.z - 2.5
	var spots: Array[Vector4] = [
		# x, z, size, rotation (degrees)
		Vector4(-12.0, far_z - 1.0, 2.4, 20.0), Vector4(-5.0, far_z, 1.6, 40.0),
		Vector4(1.5, far_z - 1.5, 3.0, 10.0), Vector4(8.0, far_z, 1.8, 65.0),
		Vector4(15.5, far_z - 0.5, 2.6, 30.0), Vector4(bounds.end.x + 2.5, 0.0, 2.0, 15.0),
		Vector4(bounds.position.x - 2.5, -5.0, 2.2, 50.0), Vector4(bounds.position.x - 2.0, 5.0, 1.7, 5.0),
	]
	var index := 0
	for spot in spots:
		var rock := BoxMesh.new()
		rock.size = Vector3(spot.z, spot.z * 1.3, spot.z * 0.9)
		var instance := _add_mesh("Rock%d" % index, rock, Vector3(spot.x, spot.z * 0.55, spot.y), PlaceholderMaterials.make(ROCK_COLOR, 0.0, 0.95))
		instance.rotation_degrees = Vector3(8.0, spot.w, -6.0)
		index += 1
	var pillar_spots: Array[Vector2] = [Vector2(-9.0, far_z + 0.5), Vector2(4.5, far_z + 0.5), Vector2(11.5, far_z + 1.0)]
	for p in pillar_spots:
		var pillar := CylinderMesh.new()
		pillar.top_radius = 0.45
		pillar.bottom_radius = 0.6
		pillar.height = 4.5
		_add_mesh("Pillar%d" % index, pillar, Vector3(p.x, 2.25, p.y), PlaceholderMaterials.make(PLATFORM_COLOR))
		var shard := PrismMesh.new()
		shard.size = Vector3(0.5, 0.9, 0.5)
		_add_mesh("PillarShard%d" % index, shard, Vector3(p.x, 4.95, p.y), PlaceholderMaterials.make(RIFT_COLOR, 1.5))
		index += 1


func _add_mesh(node_name: String, mesh: Mesh, pos: Vector3, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	parent.add_child(instance)
	return instance
