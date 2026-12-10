class_name BattleSimulation
extends RefCounted
## Advances a BattleState in fixed ticks.
##
## Order each tick: waves, enemy movement, Warden attacks, projectiles,
## Energy regeneration, outcome check. Rendering never changes the result:
## the same seed and inputs always give the same battle.

## Most ticks simulated in one frame, so a long hitch cannot spiral.
const MAX_STEPS_PER_FRAME: int = 8

var state: BattleState
var waves: WaveRunner
var tick_seconds: float
var ticks: int = 0

var _accumulator: float = 0.0
var _regen_carry: float = 0.0


func _init(p_state: BattleState, wave_set: WaveSet) -> void:
	state = p_state
	waves = WaveRunner.new(wave_set, state.routes.size())
	tick_seconds = 1.0 / float(state.config.tick_rate)


## Feeds real time in; runs as many whole ticks as are due. Returns the
## fraction of a tick left over, for interpolation.
func advance(delta: float) -> float:
	_accumulator += delta
	var steps := 0
	while _accumulator >= tick_seconds and steps < MAX_STEPS_PER_FRAME:
		step()
		_accumulator -= tick_seconds
		steps += 1
	if steps == MAX_STEPS_PER_FRAME:
		_accumulator = minf(_accumulator, tick_seconds)
	return _accumulator / tick_seconds


func step() -> void:
	if state.is_over():
		return
	ticks += 1
	var dt := tick_seconds
	for request: Array in waves.tick(dt):
		state.spawn_enemy(request[0], request[1])
	_move_enemies(dt)
	if state.is_over():
		return
	_warden_attacks(dt)
	_move_projectiles(dt)
	_regenerate_energy(dt)
	if waves.is_done() and state.enemy_count() == 0 and state.get_projectiles().is_empty():
		state.set_phase(BattleState.Phase.WAVES_CLEARED)


## Runs ticks until the battle ends or max_seconds of battle time pass.
func run_until_over(max_seconds: float) -> void:
	var max_ticks := int(ceil(max_seconds / tick_seconds))
	for i in max_ticks:
		if state.is_over():
			return
		step()


func _move_enemies(dt: float) -> void:
	# Iterate over a copy: enemies that breach the Core leave the list.
	for enemy: EnemyUnit in state.get_enemies().duplicate():
		enemy.distance += enemy.definition.speed * dt
		if enemy.has_reached_end():
			state.enemy_breaches_core(enemy)
			if state.is_over():
				return


func _warden_attacks(dt: float) -> void:
	var enemies := state.get_enemies()
	for unit in state.get_units():
		unit.attack_cooldown -= dt
		if unit.attack_cooldown > 0.0:
			continue
		var stats := unit.definition.stats
		var target := Targeting.select(unit.position, stats.attack_range, enemies, unit.definition.target_priority)
		if target == null:
			# Stay ready so the next enemy in range is attacked at once.
			unit.attack_cooldown = 0.0
			continue
		var is_crit := stats.crit_chance > 0.0 and state.rng.randf() < stats.crit_chance
		var damage := DamageCalculator.outgoing(stats.damage, unit.tier, is_crit, stats.crit_multiplier)
		state.fire_projectile(unit, target, damage, is_crit)
		unit.attack_cooldown += 1.0 / stats.attacks_per_second


func _move_projectiles(dt: float) -> void:
	for projectile: Projectile in state.get_projectiles().duplicate():
		var target := state.get_enemy(projectile.target_id)
		if target == null:
			state.finish_projectile(projectile, false)
			continue
		var aim := target.position() + Vector3(0.0, BattleState.HIT_HEIGHT, 0.0)
		var step_length := projectile.speed * dt
		if projectile.position.distance_to(aim) <= step_length:
			projectile.position = aim
			state.damage_enemy(target, projectile.damage, projectile.is_crit)
			state.finish_projectile(projectile, true)
		else:
			projectile.position = projectile.position.move_toward(aim, step_length)


func _regenerate_energy(dt: float) -> void:
	_regen_carry += state.config.energy_regen_per_second * dt
	var whole := int(_regen_carry + 0.000001)
	if whole > 0:
		_regen_carry -= whole
		state.economy.add(whole)
