extends TestCase
## Status effect rules (StatusLogic) on single enemies.

var _burn: StatusEffectDefinition
var _chill: StatusEffectDefinition
var _poison: StatusEffectDefinition


func before_each() -> void:
	super.before_each()
	_burn = load("res://data/effects/burn.tres") as StatusEffectDefinition
	_chill = load("res://data/effects/chill.tres") as StatusEffectDefinition
	_poison = load("res://data/effects/poison.tres") as StatusEffectDefinition


func _enemy(health: float = 1000.0, armour: float = 0.0) -> EnemyUnit:
	var route := RoutePath.new(PackedVector3Array([Vector3.ZERO, Vector3(100, 0, 0)]))
	return EnemyUnit.new(1, Fixtures.make_enemy(health, 2.0, armour), route, 0)


## Runs StatusLogic for a number of seconds at 30 ticks/s; returns DoT dealt.
func _run(enemy: EnemyUnit, seconds: float) -> float:
	var total := 0.0
	for i in roundi(seconds * 30.0):
		total += StatusLogic.tick(enemy, 1.0 / 30.0)
	return total


func test_effect_data_is_valid() -> void:
	for effect in [_burn, _chill, _poison]:
		assert_eq((effect as StatusEffectDefinition).validate(), PackedStringArray(), "%s valid" % effect.id)


func test_burn_stacks_to_its_cap_and_refreshes() -> void:
	var enemy := _enemy()
	for i in 5:
		StatusLogic.apply(enemy, _burn)
	assert_eq(enemy.burn_stacks, _burn.max_stacks, "capped at %d stacks" % _burn.max_stacks)
	_run(enemy, 2.0)
	StatusLogic.apply(enemy, _burn)
	assert_almost_eq(enemy.burn_time, _burn.duration, 0.001, "reapplying refreshes the duration")


func test_burn_deals_damage_per_stack_in_pulses() -> void:
	var enemy := _enemy()
	StatusLogic.apply(enemy, _burn, 3)
	var pulses: Array[float] = []
	for i in 30:
		var dealt := StatusLogic.tick(enemy, 1.0 / 30.0)
		if dealt > 0.0:
			pulses.append(dealt)
	assert_eq(pulses.size(), 2, "two pulses per second")
	var total := 0.0
	for p in pulses:
		total += p
	assert_almost_eq(total, 3.0 * _burn.magnitude, 0.01, "3 stacks for one second")


func test_burn_ends_after_duration() -> void:
	var enemy := _enemy()
	StatusLogic.apply(enemy, _burn)
	var dealt := _run(enemy, _burn.duration + 1.0)
	assert_false(enemy.is_burning())
	assert_almost_eq(dealt, _burn.magnitude * _burn.duration, 0.2, "no damage after it ends")


func test_chill_slows_then_freezes_on_fifth_hit() -> void:
	var enemy := _enemy()
	StatusLogic.apply(enemy, _chill)
	assert_true(enemy.is_chilled())
	assert_almost_eq(enemy.speed_multiplier(), 1.0 - _chill.magnitude, 0.0001, "chill slows by its magnitude")
	for i in _chill.freeze_threshold - 2:
		StatusLogic.apply(enemy, _chill)
	assert_false(enemy.is_frozen(), "four chills do not freeze")
	StatusLogic.apply(enemy, _chill)
	assert_true(enemy.is_frozen(), "the fifth chill freezes")
	assert_eq(enemy.speed_multiplier(), 0.0, "frozen enemies stop")
	_run(enemy, _chill.freeze_duration + 0.05)
	assert_false(enemy.is_frozen(), "the freeze wears off")


func test_chill_wears_off() -> void:
	var enemy := _enemy()
	StatusLogic.apply(enemy, _chill)
	_run(enemy, _chill.duration + 0.1)
	assert_false(enemy.is_chilled())
	assert_eq(enemy.speed_multiplier(), 1.0)
	assert_eq(enemy.chill_stacks, 0, "stacks reset when chill ends")


func test_poison_scales_with_max_health_and_stacks() -> void:
	var enemy := _enemy(2000.0)
	for i in 10:
		StatusLogic.apply(enemy, _poison)
	assert_eq(enemy.poison_stacks, _poison.max_stacks)
	var dealt := _run(enemy, 1.0)
	assert_almost_eq(dealt, 2000.0 * _poison.magnitude * _poison.max_stacks, 0.5)


func test_root_stops_movement_for_its_duration() -> void:
	var enemy := _enemy()
	StatusLogic.root(enemy, 2.5)
	assert_eq(enemy.speed_multiplier(), 0.0)
	_run(enemy, 2.4)
	assert_true(enemy.is_rooted())
	_run(enemy, 0.2)
	assert_false(enemy.is_rooted())


func test_slows_combine_with_ground_zones() -> void:
	var enemy := _enemy()
	StatusLogic.apply(enemy, _chill)
	enemy.zone_slow = 0.5
	assert_almost_eq(enemy.speed_multiplier(), (1.0 - _chill.magnitude) * 0.5, 0.0001)


func test_damage_over_time_ignores_armour_in_battle() -> void:
	var sim := Fixtures.combat_sim()
	var enemy := Fixtures.spawn_at(sim.state, Fixtures.make_enemy(500.0, 0.01, 50.0), 0, 2.0)
	StatusLogic.apply(enemy, _burn, 3)
	for i in 30:
		sim.step()
	assert_almost_eq(enemy.health, 500.0 - 3.0 * _burn.magnitude, 0.1, "50 armour did not block burn")
