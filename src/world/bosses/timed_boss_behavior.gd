class_name TimedBossBehavior
extends BossBehavior
## A boss behaviour that fires every interval_sec, the first time after
## first_delay_sec. Subclasses implement fire().

var timer: float = 0.0


func on_spawned() -> void:
	timer = number("first_delay_sec", number("interval_sec", 5.0))


func tick(delta: float) -> void:
	var boss := enemy
	if boss == null or not boss.alive or boss.is_stunned():
		return
	timer -= delta
	if timer <= 0.0:
		timer += maxf(number("interval_sec", 5.0), 0.1)
		fire()


func fire() -> void:
	pass


## Up to `count` distinct random tiles from `pool`, using the battle's RNG.
func pick_tiles(pool: PackedInt32Array, count: int) -> PackedInt32Array:
	var options := pool.duplicate()
	var out := PackedInt32Array()
	while out.size() < count and not options.is_empty():
		var i := battle.rng.randi_range(0, options.size() - 1)
		out.append(options[i])
		options.remove_at(i)
	return out
