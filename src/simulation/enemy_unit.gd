class_name EnemyUnit
extends RefCounted
## One Hollow enemy on the battlefield, with its status effects.

var unit_id: int
var definition: EnemyDefinition
var route: RoutePath
var route_index: int
## Metres travelled along the route.
var distance: float = 0.0
var health: float
var alive: bool = true

# Status effects (rules live in StatusLogic).
var burn_stacks: int = 0
var burn_time: float = 0.0
var burn_dps_per_stack: float = 0.0
var chill_time: float = 0.0
var chill_slow: float = 0.0
var chill_stacks: int = 0
var frozen_time: float = 0.0
var poison_stacks: int = 0
var poison_time: float = 0.0
var poison_fraction_per_stack: float = 0.0
var rooted_time: float = 0.0
## Strongest slow from ground zones this tick (recomputed every tick).
var zone_slow: float = 0.0
## Seconds until damage over time is next dealt.
var dot_timer: float = 0.0
## Damage over time owed but not yet dealt.
var dot_pending: float = 0.0


func _init(p_unit_id: int, p_definition: EnemyDefinition, p_route: RoutePath, p_route_index: int) -> void:
	unit_id = p_unit_id
	definition = p_definition
	route = p_route
	route_index = p_route_index
	health = definition.max_health


func position() -> Vector3:
	return route.sample(distance)


## Metres left before reaching the Rift Core.
func remaining_distance() -> float:
	return maxf(route.length - distance, 0.0)


func has_reached_end() -> bool:
	return distance >= route.length


func health_fraction() -> float:
	return clampf(health / definition.max_health, 0.0, 1.0)


func is_burning() -> bool:
	return burn_stacks > 0


func is_chilled() -> bool:
	return chill_time > 0.0


func is_frozen() -> bool:
	return frozen_time > 0.0


func is_poisoned() -> bool:
	return poison_stacks > 0


func is_rooted() -> bool:
	return rooted_time > 0.0


## Fraction of normal speed the enemy moves at right now.
func speed_multiplier() -> float:
	if is_frozen() or is_rooted():
		return 0.0
	var multiplier := 1.0
	if is_chilled():
		multiplier *= 1.0 - chill_slow
	return multiplier * (1.0 - zone_slow)
