class_name WaveSet
extends Resource
## The waves of one battle, in order.

@export var waves: Array[WaveDefinition] = []
## Seconds of preparation before wave 1 (the player may start early).
@export_range(0.0, 300.0) var preparation_time: float = 15.0
## Seconds between the last spawn of a wave and the start of the next.
@export_range(0.0, 120.0) var time_between_waves: float = 6.0


func total_enemies() -> int:
	var total := 0
	for wave in waves:
		total += wave.enemy_count()
	return total
