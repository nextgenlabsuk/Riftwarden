class_name WardenView
extends Node3D
## Presentation of a placed Warden. Holds no gameplay rules.
##
## Expects a child Node3D named "Model" holding the visible geometry.

const SUMMON_DURATION: float = 0.35

var unit_id: int = 0

var _selection_ring: MeshInstance3D
var _model: Node3D


func _ready() -> void:
	_model = get_node_or_null("Model") as Node3D
	_selection_ring = _build_selection_ring()
	add_child(_selection_ring)
	_selection_ring.visible = false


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
