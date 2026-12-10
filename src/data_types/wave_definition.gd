class_name WaveDefinition
extends Resource
## One wave: several spawn groups that run in parallel from the wave start.

@export var groups: Array[SpawnGroup] = []


func enemy_count() -> int:
	var total := 0
	for group in groups:
		total += group.count
	return total


func duration() -> float:
	var longest := 0.0
	for group in groups:
		longest = maxf(longest, group.last_spawn_time())
	return longest
