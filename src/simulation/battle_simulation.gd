class_name BattleSimulation
extends RefCounted
## Advances a BattleState in fixed ticks.
##
## Order each tick: waves, status effects and ground zones, enemy movement,
## Warden attacks, projectiles, Core shields and buffs, Energy
## regeneration, outcome check. Rendering never changes the result:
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
	_tick_statuses(dt)
	_tick_zones(dt)
	_move_enemies(dt)
	if state.is_over():
		return
	_warden_attacks(dt)
	_move_projectiles(dt)
	state.tick_core_effects(dt)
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
		enemy.distance += enemy.definition.speed * enemy.speed_multiplier() * dt
		if enemy.has_reached_end():
			state.enemy_breaches_core(enemy)
			if state.is_over():
				return


func _tick_statuses(dt: float) -> void:
	for enemy: EnemyUnit in state.get_enemies().duplicate():
		enemy.zone_slow = 0.0
		var dot := StatusLogic.tick(enemy, dt)
		if dot > 0.0:
			state.damage_enemy(enemy, dot, false, true)


func _tick_zones(dt: float) -> void:
	for zone: GroundZone in state.get_zones().duplicate():
		match zone.kind:
			AbilityDefinition.Kind.FROZEN_GROUND:
				for enemy in state.enemies_near(zone.center, zone.radius):
					enemy.zone_slow = maxf(enemy.zone_slow, zone.magnitude)
			AbilityDefinition.Kind.THUNDERSTORM:
				zone.strike_timer -= dt
				while zone.strike_timer <= 0.0:
					zone.strike_timer += zone.interval
					_thunder_strike(zone)
		zone.remaining -= dt
		if zone.remaining <= 0.0:
			state.end_zone(zone)


func _thunder_strike(zone: GroundZone) -> void:
	var inside := state.enemies_near(zone.center, zone.radius)
	if inside.is_empty():
		return
	var enemy := inside[state.rng.randi_range(0, inside.size() - 1)]
	var stats := zone.source_definition.stats
	var is_crit := stats.crit_chance > 0.0 and state.rng.randf() < stats.crit_chance
	var damage := zone.damage * (stats.crit_multiplier if is_crit else 1.0)
	var at := enemy.position()
	state.damage_enemy(enemy, damage, is_crit)
	state.zone_strike.emit(zone, at)


func _warden_attacks(dt: float) -> void:
	var enemies := state.get_enemies()
	for unit in state.get_units():
		unit.haste = state.haste_for(unit)
		unit.attack_cooldown -= dt * unit.haste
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
		_attack(unit, target, damage, is_crit)
		unit.add_charge()
		unit.attack_cooldown += 1.0 / stats.attacks_per_second


func _attack(unit: WardenUnit, target: EnemyUnit, damage: float, is_crit: bool) -> void:
	var attack := unit.definition.attack
	var effect := attack.on_hit_effect
	var points := PackedVector3Array([unit.position])
	match attack.kind:
		AttackProfile.Kind.BOLT, AttackProfile.Kind.LOBBED:
			state.fire_projectile(unit, target, damage, is_crit)
			return
		AttackProfile.Kind.BEAM:
			points.append(_aim_point(target))
			state.hit_enemy(target, damage, is_crit, effect)
		AttackProfile.Kind.PULSE:
			for enemy in state.enemies_near(unit.position, unit.definition.stats.attack_range):
				points.append(_aim_point(enemy))
				state.hit_enemy(enemy, damage, is_crit, effect)
		AttackProfile.Kind.CHAIN:
			var hit_ids := {}
			var current := target
			var amount := damage
			for jump in attack.chain_jumps + 1:
				var from := current.position()
				points.append(_aim_point(current))
				hit_ids[current.unit_id] = true
				state.hit_enemy(current, amount, is_crit, effect)
				amount *= 1.0 - attack.chain_falloff
				current = _next_chain_target(from, attack.chain_range, hit_ids)
				if current == null:
					break
	state.instant_attack.emit(unit, attack.kind, points)


## Nearest living enemy to a point that the chain has not hit yet.
func _next_chain_target(from: Vector3, reach: float, hit_ids: Dictionary) -> EnemyUnit:
	var best: EnemyUnit = null
	var best_distance := INF
	for enemy in state.get_enemies():
		if hit_ids.has(enemy.unit_id) or not Targeting.within(from, reach, enemy.position()):
			continue
		var p := enemy.position()
		var d := Vector2(p.x - from.x, p.z - from.z).length_squared()
		if d < best_distance:
			best = enemy
			best_distance = d
	return best


func _aim_point(enemy: EnemyUnit) -> Vector3:
	return enemy.position() + Vector3(0.0, BattleState.HIT_HEIGHT, 0.0)


func _move_projectiles(dt: float) -> void:
	for projectile: Projectile in state.get_projectiles().duplicate():
		var target := state.get_enemy(projectile.target_id)
		if target == null:
			state.finish_projectile(projectile, false)
			continue
		var aim := _aim_point(target)
		var step_length := projectile.speed * dt
		if projectile.position.distance_to(aim) <= step_length:
			projectile.position = aim
			_projectile_impact(projectile, target)
			state.finish_projectile(projectile, true)
		else:
			projectile.position = projectile.position.move_toward(aim, step_length)


func _projectile_impact(projectile: Projectile, target: EnemyUnit) -> void:
	var attack := projectile.source_definition.attack
	if attack.kind != AttackProfile.Kind.LOBBED:
		state.hit_enemy(target, projectile.damage, projectile.is_crit, attack.on_hit_effect)
		return
	var center := target.position()
	for enemy in state.enemies_near(center, attack.splash_radius):
		state.hit_enemy(enemy, projectile.damage, projectile.is_crit, attack.on_hit_effect)
	state.splash.emit(center, attack.splash_radius, projectile.source_definition)


func _regenerate_energy(dt: float) -> void:
	_regen_carry += state.config.energy_regen_per_second * dt
	var whole := int(_regen_carry + 0.000001)
	if whole > 0:
		_regen_carry -= whole
		state.economy.add(whole)
