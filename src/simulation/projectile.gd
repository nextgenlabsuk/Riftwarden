class_name Projectile
extends RefCounted
## A homing Warden projectile. If its target dies first it fizzles.

var projectile_id: int
var source_unit_id: int
var source_definition: WardenDefinition
var target_id: int
var position: Vector3
var damage: float
var is_crit: bool
var speed: float


func _init(p_id: int, p_source: WardenUnit, p_target_id: int, p_position: Vector3, p_damage: float, p_crit: bool, p_speed: float) -> void:
	projectile_id = p_id
	source_unit_id = p_source.unit_id
	source_definition = p_source.definition
	target_id = p_target_id
	position = p_position
	damage = p_damage
	is_crit = p_crit
	speed = p_speed
