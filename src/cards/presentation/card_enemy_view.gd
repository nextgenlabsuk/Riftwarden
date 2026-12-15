class_name CardEnemyView
extends Node3D
## An enemy walking a lane: a placeholder body sized and coloured by kind,
## a health bar, and tints and rings for its statuses (poison, bleed, slow,
## stun, shred, rune, sigil mark).

const KIND_LOOKS: Dictionary = {
	"normal": [Color(0.55, 0.45, 0.7), 0.45],
	"elite": [Color(0.95, 0.55, 0.2), 0.6],
	"saboteur": [Color(0.35, 0.85, 0.45), 0.45],
	"miniboss": [Color(0.85, 0.25, 0.3), 0.85],
	"boss": [Color(0.3, 0.12, 0.35), 1.25],
}

## Body colour per figure family (see figure_family).
const FAMILY_COLORS: Dictionary = {
	"goblin": Color(0.45, 0.72, 0.3),
	"beetle": Color(0.55, 0.3, 0.85),
	"weaver": Color(0.4, 0.2, 0.55),
	"boar": Color(0.5, 0.32, 0.22),
	"construct": Color(0.62, 0.6, 0.58),
	"shade": Color(0.3, 0.16, 0.42),
}

var enemy_id: int = 0
var kind: String = "normal"
var type_id: String = ""

var _material: StandardMaterial3D
var _base_color: Color
var _radius: float = 0.45
var _bar_fill: MeshInstance3D
var _bar_root: Node3D
var _stun_ring: MeshInstance3D
var _mark: MeshInstance3D
var _body: Node3D
var _walk: float = 0.0


func setup(enemy: CardEnemy) -> CardEnemyView:
	enemy_id = enemy.enemy_id
	kind = enemy.kind
	type_id = enemy.type_id
	name = "Enemy_%d" % enemy.enemy_id
	return self


func _ready() -> void:
	var look: Array = KIND_LOOKS.get(kind, KIND_LOOKS["normal"])
	_base_color = look[0]
	_radius = look[1]
	_material = StandardMaterial3D.new()
	_material.albedo_color = _base_color
	_material.roughness = 0.6
	_body = Node3D.new()
	_body.name = "Figure"
	add_child(_body)
	var family := figure_family(type_id, kind)
	_base_color = Color(FAMILY_COLORS.get(family, _base_color))
	_material.albedo_color = _base_color
	match family:
		"goblin":
			_build_goblin()
		"beetle":
			_build_crawler(false)
		"weaver":
			_build_crawler(true)
		"boar":
			_build_beast()
		"construct":
			_build_construct()
		"shade":
			_build_shade()
		_:
			_build_blob()

	_bar_root = Node3D.new()
	_bar_root.position.y = _radius * 2.9 + 0.3
	add_child(_bar_root)
	_bar_root.add_child(_bar_quad(Color(0.08, 0.05, 0.05, 0.85), 1.02, 0))
	_bar_fill = _bar_quad(Color(0.95, 0.3, 0.3) if kind != "boss" else Color(0.85, 0.35, 1.0), 1.0, 1)
	_bar_root.add_child(_bar_fill)

	_stun_ring = _flat_ring(_radius + 0.25, Color(1.0, 0.92, 0.35, 0.9), _radius * 2.7)
	_mark = _flat_ring(_radius + 0.45, Color(1.0, 0.25, 0.35, 0.85), 0.05)


func sync(enemy: CardEnemy, world_position: Vector3, facing: Vector3) -> void:
	position = world_position
	if facing.length_squared() > 0.0001:
		look_at(world_position - facing, Vector3.UP)
	if not enemy.is_stunned():
		_walk += get_process_delta_time() * 9.0
		_body.position.y = absf(sin(_walk)) * _radius * 0.18
		_body.rotation.z = sin(_walk) * 0.08
	var fill := clampf(enemy.hp_ratio(), 0.0, 1.0)
	_bar_fill.scale.x = maxf(fill, 0.001)
	var tint := _base_color
	if not enemy.poisons.is_empty():
		tint = tint.lerp(Color(0.45, 1.0, 0.3), 0.45)
	if not enemy.bleeds.is_empty():
		tint = tint.lerp(Color(1.0, 0.15, 0.15), 0.4)
	if enemy.slow_percent() > 0.0:
		tint = tint.lerp(Color(0.55, 0.85, 1.0), 0.4)
	if enemy.amp_stacks > 0:
		tint = tint.lerp(Color(0.85, 0.4, 1.0), 0.3)
	_material.albedo_color = tint
	_material.emission_enabled = not enemy.runes.is_empty()
	_material.emission = Color(0.6, 0.3, 1.0)
	_stun_ring.visible = enemy.is_stunned()
	_mark.visible = enemy.marked_by != 0


## Which drawn figure an enemy uses, from its world roster id (or kind).
static func figure_family(enemy_type: String, enemy_kind: String) -> String:
	for entry: Array in [
		["goblin", "goblin"], ["beetle", "beetle"], ["weaver", "weaver"], ["boar", "boar"], ["grizzly", "boar"],
		["scrapper", "construct"], ["juggernaut", "construct"], ["golem", "construct"], ["goliath", "construct"], ["breaker", "construct"],
		["fiend", "shade"], ["corruptor", "shade"],
	]:
		if enemy_type.contains(str(entry[0])):
			return str(entry[1])
	return "goblin" if enemy_kind == "normal" else "blob"


func play_death() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.3, 0.05, 1.3), 0.18)
	tween.tween_callback(queue_free)


func _bar_quad(color: Color, width_scale: float, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(_radius * 2.4 * width_scale, 0.14)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = priority
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _flat_ring(radius: float, color: Color, height: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.08
	torus.outer_radius = radius
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = material
	node.position.y = height
	node.visible = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


# --- Figures -------------------------------------------------------------------
# Original primitive-shape figures, sized by _radius. Body parts share
# _material so status tints show on the whole creature.

func _part(mesh: Mesh, at: Vector3, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material if material != null else _material
	_body.add_child(node)
	return node


func _sphere(r: float, squash: float = 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0 * squash
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _rod(r: float, h: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 6
	return mesh


func _solid(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	return material


func _eyes(at: Vector3, spread: float, r: float, color: Color = Color(1.0, 0.85, 0.3)) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	for side: float in [-1.0, 1.0]:
		_part(_sphere(r), at + Vector3(side * spread, 0, 0), material)


func _build_blob() -> void:
	var body := CapsuleMesh.new()
	body.radius = _radius
	body.height = _radius * 2.6
	_part(body, Vector3(0, _radius * 1.3, 0))
	_eyes(Vector3(0, _radius * 1.8, _radius * 0.82), _radius * 0.38, _radius * 0.22)


func _build_goblin() -> void:
	var r := _radius
	var tunic := _solid(Color(0.55, 0.36, 0.2))
	for side: float in [-1.0, 1.0]:
		_part(_rod(r * 0.16, r * 0.8), Vector3(side * r * 0.25, r * 0.4, 0), _material)
	_part(_sphere(r * 0.55, 1.2), Vector3(0, r * 1.15, 0), tunic)
	_part(_sphere(r * 0.5), Vector3(0, r * 1.95, r * 0.05))
	for side: float in [-1.0, 1.0]:
		var ear := PrismMesh.new()
		ear.size = Vector3(r * 0.25, r * 0.6, r * 0.12)
		_part(ear, Vector3(side * r * 0.55, r * 2.05, 0)).rotation.z = -side * 1.2
		_part(_rod(r * 0.1, r * 0.6), Vector3(side * r * 0.55, r * 1.2, r * 0.15)).rotation.x = -0.6
	_eyes(Vector3(0, r * 2.0, r * 0.45), r * 0.18, r * 0.1, Color(1.0, 0.95, 0.4))
	# A little cap of spores.
	_part(_sphere(r * 0.32, 0.6), Vector3(0, r * 2.4, 0), _solid(Color(0.9, 0.85, 0.6)))


func _build_crawler(long_legs: bool) -> void:
	var r := _radius
	var lift := r * (0.75 if long_legs else 0.45)
	_part(_sphere(r * 0.85, 0.55), Vector3(0, lift + r * 0.2, -r * 0.2))
	_part(_sphere(r * 0.45, 0.7), Vector3(0, lift + r * 0.15, r * 0.6))
	var leg_material := _solid(_base_color.darkened(0.45))
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var leg := _part(_rod(r * 0.06, r * (1.6 if long_legs else 1.0)), Vector3(side * r * 0.8, lift * 0.6, -r * 0.5 + k * r * 0.45), leg_material)
			leg.rotation.z = side * (0.9 if long_legs else 1.2)
	_eyes(Vector3(0, lift + r * 0.25, r * 0.98), r * 0.16, r * 0.09, Color(1.0, 0.3, 0.7))


func _build_beast() -> void:
	var r := _radius
	_part(_sphere(r * 0.85, 0.75), Vector3(0, r * 0.95, -r * 0.1)).scale = Vector3(0.85, 1.0, 1.25)
	_part(_sphere(r * 0.5), Vector3(0, r * 0.95, r * 0.95))
	_part(_sphere(r * 0.22), Vector3(0, r * 0.85, r * 1.38), _solid(Color(0.75, 0.5, 0.45)))
	var ivory := _solid(Color(0.98, 0.95, 0.85))
	for side: float in [-1.0, 1.0]:
		var tusk := CylinderMesh.new()
		tusk.top_radius = 0.0
		tusk.bottom_radius = r * 0.08
		tusk.height = r * 0.4
		_part(tusk, Vector3(side * r * 0.22, r * 0.85, r * 1.3), ivory).rotation.x = -0.9
		for k in 2:
			_part(_rod(r * 0.13, r * 0.6), Vector3(side * r * 0.4, r * 0.3, -r * 0.55 + k * r * 0.9), _solid(_base_color.darkened(0.3)))
	var spikes := _solid(Color(0.35, 0.5, 0.2))
	for k in 4:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		spike.bottom_radius = r * 0.12
		spike.height = r * 0.45
		_part(spike, Vector3(0, r * 1.55, -r * 0.6 + k * r * 0.35), spikes)
	_eyes(Vector3(0, r * 1.12, r * 1.25), r * 0.2, r * 0.07, Color(1.0, 0.3, 0.2))


func _build_construct() -> void:
	var r := _radius
	var dark := _solid(_base_color.darkened(0.35))
	for side: float in [-1.0, 1.0]:
		_part(_box(Vector3(r * 0.45, r * 0.8, r * 0.5)), Vector3(side * r * 0.35, r * 0.4, 0), dark)
		_part(_box(Vector3(r * 0.4, r * 1.1, r * 0.45)), Vector3(side * r * 0.95, r * 1.25, r * 0.05), dark).rotation.z = side * 0.15
	_part(_box(Vector3(r * 1.5, r * 1.1, r * 1.0)), Vector3(0, r * 1.35, 0))
	_part(_box(Vector3(r * 0.7, r * 0.55, r * 0.65)), Vector3(0, r * 2.15, r * 0.1))
	_part(_box(Vector3(r * 1.0, r * 0.2, r * 0.3)), Vector3(0, r * 1.5, r * 0.5), _solid(Color(0.4, 0.55, 0.3)))
	_eyes(Vector3(0, r * 2.2, r * 0.44), r * 0.16, r * 0.08, Color(1.0, 0.75, 0.25))


func _build_shade() -> void:
	var r := _radius
	var cloak := CylinderMesh.new()
	cloak.top_radius = r * 0.25
	cloak.bottom_radius = r * 0.9
	cloak.height = r * 2.0
	cloak.radial_segments = 10
	_part(cloak, Vector3(0, r * 1.2, 0))
	_part(_sphere(r * 0.45), Vector3(0, r * 2.35, 0))
	_eyes(Vector3(0, r * 2.35, r * 0.4), r * 0.15, r * 0.09, Color(0.85, 0.45, 1.0))
