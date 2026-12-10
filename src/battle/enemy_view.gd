class_name EnemyView
extends Node3D
## Presentation of one enemy: model, facing, health bar and death effect.
## Holds no gameplay rules. Instances are pooled by BattleController.

const HEALTH_BAR_SHADER: Shader = preload("res://src/vfx/health_bar.gdshader")
const HEALTH_BAR_SIZE: Vector2 = Vector2(1.1, 0.16)
const DEATH_SECONDS: float = 0.22
const HIT_FLASH_SECONDS: float = 0.12

## Height of the health bar above the enemy's origin, per enemy scene.
@export var health_bar_height: float = 1.4

var enemy_id: int = 0

var _model: Node3D
var _bar: MeshInstance3D
var _bar_material: ShaderMaterial
var _previous_position: Vector3
var _target_position: Vector3
var _tween: Tween


func _ready() -> void:
	_model = get_node_or_null("Model") as Node3D
	_bar_material = ShaderMaterial.new()
	_bar_material.shader = HEALTH_BAR_SHADER
	var quad := QuadMesh.new()
	quad.size = HEALTH_BAR_SIZE
	_bar = MeshInstance3D.new()
	_bar.name = "HealthBar"
	_bar.mesh = quad
	_bar.material_override = _bar_material
	_bar.position = Vector3(0.0, health_bar_height, 0.0)
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)


## Prepares a pooled view for a newly spawned enemy.
func activate(enemy: EnemyUnit) -> void:
	enemy_id = enemy.unit_id
	visible = true
	if _tween != null:
		_tween.kill()
	if _model != null:
		_model.scale = Vector3.ONE
	_previous_position = enemy.position()
	_target_position = _previous_position
	global_position = _previous_position
	_face(enemy.route.direction_at(enemy.distance))
	set_health(1.0)


## Called after each simulation tick with the enemy's new state.
func sync(enemy: EnemyUnit) -> void:
	_previous_position = _target_position
	_target_position = enemy.position()
	var direction := _target_position - _previous_position
	if direction.length_squared() > 0.000001:
		_face(direction)


## Smooths movement between ticks (alpha in 0..1).
func interpolate(alpha: float) -> void:
	global_position = _previous_position.lerp(_target_position, alpha)


func set_health(fraction: float) -> void:
	_bar.visible = fraction < 0.999
	_bar_material.set_shader_parameter("fill", fraction)


func flash_hit() -> void:
	if _model == null:
		return
	var tween := create_tween()
	tween.tween_property(_model, "scale", Vector3(1.12, 0.9, 1.12), HIT_FLASH_SECONDS * 0.5)
	tween.tween_property(_model, "scale", Vector3.ONE, HIT_FLASH_SECONDS * 0.5)


## Plays the death effect, then calls on_finished (used to return to the pool).
func play_death(on_finished: Callable) -> void:
	_bar.visible = false
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if _model != null:
		_tween.tween_property(_model, "scale", Vector3(1.3, 0.05, 1.3), DEATH_SECONDS).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(on_finished)


func _face(direction: Vector3) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.000001:
		return
	basis = Basis.looking_at(direction.normalized(), Vector3.UP)
