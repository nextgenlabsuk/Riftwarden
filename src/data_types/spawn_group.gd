class_name SpawnGroup
extends Resource
## A run of identical enemies within a wave.

const ALTERNATE_ROUTES: int = -1

@export var enemy: EnemyDefinition
@export_range(1, 500) var count: int = 1
## Seconds between spawns in this group.
@export_range(0.05, 30.0) var interval: float = 1.0
## Seconds after the wave starts before the first spawn of this group.
@export_range(0.0, 120.0) var delay: float = 0.0
## Route index, or ALTERNATE_ROUTES to alternate between all routes.
@export var route: int = ALTERNATE_ROUTES


## Time after the wave start of the last spawn in this group.
func last_spawn_time() -> float:
	return delay + interval * (count - 1)
