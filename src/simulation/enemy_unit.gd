class_name EnemyUnit
extends RefCounted
## One Hollow enemy on the battlefield.

var unit_id: int
var definition: EnemyDefinition
var route: RoutePath
var route_index: int
## Metres travelled along the route.
var distance: float = 0.0
var health: float
var alive: bool = true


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
