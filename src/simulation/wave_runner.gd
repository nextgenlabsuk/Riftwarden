class_name WaveRunner
extends RefCounted
## Schedules enemy spawns from a WaveSet.
##
## PREPARING  countdown before wave 1 (begin_now() skips it)
## SPAWNING   the current wave's groups are spawning
## BETWEEN    gap before the next wave
## DONE       every enemy of every wave has been spawned

signal wave_started(wave_number: int)

enum Phase { PREPARING, SPAWNING, BETWEEN, DONE }

var wave_set: WaveSet
var phase: Phase = Phase.PREPARING
## 0 before the first wave, then 1-based.
var wave_number: int = 0
## Seconds left in PREPARING or BETWEEN.
var countdown: float = 0.0

var _elapsed: float = 0.0
var _spawned: PackedInt32Array = PackedInt32Array()
var _route_count: int
var _alternate_counter: int = 0


func _init(p_wave_set: WaveSet, route_count: int) -> void:
	wave_set = p_wave_set
	_route_count = maxi(route_count, 1)
	countdown = wave_set.preparation_time
	if wave_set.waves.is_empty():
		phase = Phase.DONE


func wave_count() -> int:
	return wave_set.waves.size()


func is_done() -> bool:
	return phase == Phase.DONE


## Starts the next wave immediately (during preparation or a gap).
func begin_now() -> void:
	if phase == Phase.PREPARING or phase == Phase.BETWEEN:
		countdown = 0.0


## Advances time. Returns spawn requests as [EnemyDefinition, route_index] pairs.
func tick(delta: float) -> Array:
	var spawns: Array = []
	match phase:
		Phase.PREPARING, Phase.BETWEEN:
			countdown -= delta
			if countdown <= 0.0:
				_start_wave(wave_number + 1)
				# Spawns due at time 0 happen on the same tick.
				_collect_spawns(spawns)
		Phase.SPAWNING:
			_elapsed += delta
			_collect_spawns(spawns)
	return spawns


func _start_wave(number: int) -> void:
	wave_number = number
	phase = Phase.SPAWNING
	_elapsed = 0.0
	countdown = 0.0
	var wave := wave_set.waves[number - 1]
	_spawned = PackedInt32Array()
	_spawned.resize(wave.groups.size())
	_spawned.fill(0)
	wave_started.emit(number)


func _collect_spawns(out: Array) -> void:
	var wave := wave_set.waves[wave_number - 1]
	var all_done := true
	for i in wave.groups.size():
		var group := wave.groups[i]
		while _spawned[i] < group.count and _elapsed + 0.0001 >= group.delay + group.interval * _spawned[i]:
			out.append([group.enemy, _route_for(group)])
			_spawned[i] += 1
		if _spawned[i] < group.count:
			all_done = false
	if all_done:
		if wave_number >= wave_set.waves.size():
			phase = Phase.DONE
		else:
			phase = Phase.BETWEEN
			countdown = wave_set.time_between_waves


func _route_for(group: SpawnGroup) -> int:
	if group.route >= 0:
		return group.route % _route_count
	var route := _alternate_counter % _route_count
	_alternate_counter += 1
	return route
