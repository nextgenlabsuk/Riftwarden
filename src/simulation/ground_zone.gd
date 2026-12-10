class_name GroundZone
extends RefCounted
## A lasting area effect created by an ability (Frozen Ground, Thunderstorm).

var zone_id: int
var kind: AbilityDefinition.Kind
var source_unit_id: int
var source_definition: WardenDefinition
var center: Vector3
var radius: float
var remaining: float
var duration: float
## FROZEN_GROUND: slow fraction. THUNDERSTORM: unused.
var magnitude: float
## THUNDERSTORM: damage per strike and seconds between strikes.
var damage: float
var interval: float
var strike_timer: float = 0.0


func _init(p_id: int, source: WardenUnit, ability: AbilityDefinition, p_center: Vector3) -> void:
	zone_id = p_id
	kind = ability.kind
	source_unit_id = source.unit_id
	source_definition = source.definition
	center = p_center
	radius = ability.radius
	duration = ability.duration
	remaining = ability.duration
	magnitude = ability.magnitude
	damage = ability.damage * DamageCalculator.tier_multiplier(source.tier)
	interval = ability.interval
