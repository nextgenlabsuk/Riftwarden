class_name WardenView
extends Node3D
## Presentation of a placed Warden. Holds no gameplay rules.
##
## Expects a child Node3D named "Model" holding the visible geometry.

const SUMMON_DURATION: float = 0.35
const CHARGE_RING_SHADER: Shader = preload("res://src/vfx/charge_ring.gdshader")
const CHARGE_RING_SIZE: float = 2.3

var unit_id: int = 0

var _selection_ring: MeshInstance3D
var _model: Node3D
var _charge_ring: MeshInstance3D
var _charge_material: ShaderMaterial
var _charge: float = -1.0
var _ready_state: bool = false
var _attack_tween: Tween


func _ready() -> void:
	_model = get_node_or_null("Model") as Node3D
	_selection_ring = _build_selection_ring()
	add_child(_selection_ring)
	_selection_ring.visible = false
	_build_charge_ring()


func set_selected(selected: bool) -> void:
	_selection_ring.visible = selected


func is_selected() -> bool:
	return _selection_ring.visible


## Pop-in animation when summoned.
func play_summon() -> void:
	if _model == null:
		return
	_model.scale = Vector3(0.2, 0.2, 0.2)
	var tween := create_tween()
	tween.tween_property(_model, "scale", Vector3.ONE, SUMMON_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows ability charge (0..1) on the ring under the Warden.
func set_charge(fraction: float, ready: bool, color: Color) -> void:
	if is_equal_approx(fraction, _charge) and ready == _ready_state:
		return
	_charge = fraction
	_ready_state = ready
	_charge_material.set_shader_parameter("fill", fraction)
	_charge_material.set_shader_parameter("ready", 1.0 if ready else 0.0)
	_charge_material.set_shader_parameter("ring_color", color)


func get_charge() -> float:
	return _charge


func is_ability_ready() -> bool:
	return _ready_state


## Small recoil when the Warden attacks.
func play_attack() -> void:
	if _model == null:
		return
	if _attack_tween != null and _attack_tween.is_running():
		return
	_attack_tween = create_tween()
	_attack_tween.tween_property(_model, "scale", Vector3(1.08, 0.92, 1.08), 0.05)
	_attack_tween.tween_property(_model, "scale", Vector3.ONE, 0.1)


func _build_charge_ring() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(CHARGE_RING_SIZE, CHARGE_RING_SIZE)
	_charge_material = ShaderMaterial.new()
	_charge_material.shader = CHARGE_RING_SHADER
	_charge_ring = MeshInstance3D.new()
	_charge_ring.name = "ChargeRing"
	_charge_ring.mesh = quad
	_charge_ring.material_override = _charge_material
	_charge_ring.position = Vector3(0.0, 0.03, 0.0)
	_charge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_charge_ring)
	set_charge(0.0, false, Color.WHITE)


func _build_selection_ring() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 0.95
	torus.rings = 32
	var ring := MeshInstance3D.new()
	ring.name = "SelectionRing"
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.material_override = PlaceholderMaterials.make_overlay(Color(1.0, 0.95, 0.6))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring
