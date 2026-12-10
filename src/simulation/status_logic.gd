class_name StatusLogic
extends RefCounted
## Rules for status effects on the Hollow. Pure functions over EnemyUnit.

## Damage over time is dealt in pulses this many seconds apart, so the
## numbers stay readable and armour-free ticks stay cheap.
const DOT_INTERVAL: float = 0.5


## Applies one hit's worth of an effect. Re-applying refreshes the duration
## and adds a stack up to the effect's maximum.
static func apply(enemy: EnemyUnit, effect: StatusEffectDefinition, stacks: int = 1) -> void:
	if effect == null or not enemy.alive:
		return
	match effect.kind:
		StatusEffectDefinition.Kind.BURN:
			if enemy.burn_stacks == 0:
				enemy.dot_timer = DOT_INTERVAL
			enemy.burn_stacks = mini(enemy.burn_stacks + stacks, effect.max_stacks)
			enemy.burn_time = effect.duration
			enemy.burn_dps_per_stack = effect.magnitude
		StatusEffectDefinition.Kind.POISON:
			if enemy.poison_stacks == 0:
				enemy.dot_timer = DOT_INTERVAL
			enemy.poison_stacks = mini(enemy.poison_stacks + stacks, effect.max_stacks)
			enemy.poison_time = effect.duration
			enemy.poison_fraction_per_stack = effect.magnitude
		StatusEffectDefinition.Kind.CHILL:
			enemy.chill_time = effect.duration
			enemy.chill_slow = effect.magnitude
			if enemy.is_frozen():
				return
			enemy.chill_stacks += stacks
			if effect.freeze_threshold > 0 and enemy.chill_stacks >= effect.freeze_threshold:
				enemy.chill_stacks = 0
				enemy.frozen_time = effect.freeze_duration


static func root(enemy: EnemyUnit, seconds: float) -> void:
	enemy.rooted_time = maxf(enemy.rooted_time, seconds)


## Advances timers. Returns the damage over time to deal this tick (zero
## except on pulse ticks).
static func tick(enemy: EnemyUnit, dt: float) -> float:
	enemy.frozen_time = maxf(enemy.frozen_time - dt, 0.0)
	enemy.rooted_time = maxf(enemy.rooted_time - dt, 0.0)
	if enemy.chill_time > 0.0:
		enemy.chill_time -= dt
		if enemy.chill_time <= 0.0:
			enemy.chill_time = 0.0
			enemy.chill_stacks = 0
	var dps := 0.0
	if enemy.burn_stacks > 0:
		dps += enemy.burn_stacks * enemy.burn_dps_per_stack
	if enemy.poison_stacks > 0:
		dps += enemy.poison_stacks * enemy.poison_fraction_per_stack * enemy.definition.max_health
	enemy.dot_pending += dps * dt
	if enemy.burn_stacks > 0:
		enemy.burn_time -= dt
		if enemy.burn_time <= 0.0:
			enemy.burn_stacks = 0
			enemy.burn_time = 0.0
	if enemy.poison_stacks > 0:
		enemy.poison_time -= dt
		if enemy.poison_time <= 0.0:
			enemy.poison_stacks = 0
			enemy.poison_time = 0.0
	if enemy.dot_pending <= 0.0:
		return 0.0
	enemy.dot_timer -= dt
	var effects_ended := enemy.burn_stacks == 0 and enemy.poison_stacks == 0
	if enemy.dot_timer > 0.000001 and not effects_ended:
		return 0.0
	enemy.dot_timer += DOT_INTERVAL
	var amount := enemy.dot_pending
	enemy.dot_pending = 0.0
	return amount
