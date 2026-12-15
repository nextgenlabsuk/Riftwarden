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

var enemy_id: int = 0
var kind: String = "normal"

var _material: StandardMaterial3D
var _base_color: Color
var _radius: float = 0.45
var _bar_fill: MeshInstance3D
var _bar_root: Node3D
var _stun_ring: MeshInstance3D
var _mark: MeshInstance3D


func setup(enemy: CardEnemy) -> CardEnemyView:
	enemy_id = enemy.enemy_id
	kind = enemy.kind
	name = "Enemy_%d" % enemy.enemy_id
	return self


func _ready() -> void:
	var look: Array = KIND_LOOKS.get(kind, KIND_LOOKS["normal"])
	_base_color = look[0]
	_radius = look[1]
	_material = StandardMaterial3D.new()
	_material.albedo_color = _base_color
	_material.roughness = 0.6
	var body := CapsuleMesh.new()
	body.radius = _radius
	body.height = _radius * 2.6
	var body_node := MeshInstance3D.new()
	body_node.mesh = body
	body_node.material_override = _material
	body_node.position.y = _radius * 1.3
	add_child(body_node)
	var eye := SphereMesh.new()
	eye.radius = _radius * 0.22
	eye.height = _radius * 0.44
	var eye_material := StandardMaterial3D.new()
	eye_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_material.albedo_color = Color(1.0, 0.85, 0.4) if kind != "saboteur" else Color(0.6, 1.0, 0.5)
	for side: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = eye
		e.material_override = eye_material
		e.position = Vector3(side * _radius * 0.38, _radius * 1.8, _radius * 0.82)
		add_child(e)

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
