extends TestCase
## Combat rules, run headless on the real battlefield layout.


func _sim(waves: WaveSet, energy: int = 999) -> BattleSimulation:
	var config := Fixtures.config(energy)
	config.energy_regen_per_second = 0.0
	return BattleSimulation.new(BattleState.new(config, Fixtures.deck(), Fixtures.layout()), waves)


func test_enemy_follows_route_at_its_speed() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(1000.0, 2.0), 1, 1.0, 0))
	sim.step()
	var enemy := sim.state.get_enemies()[0]
	var expected := sim.tick_seconds * 2.0
	assert_almost_eq(enemy.distance, expected, 0.0001, "moved one tick")
	for i in 30:
		sim.step()
	assert_almost_eq(enemy.distance, 31 * sim.tick_seconds * 2.0, 0.001)
	assert_true(enemy.position().is_equal_approx(sim.state.routes[0].sample(enemy.distance)))


func test_enemy_reaching_core_damages_it_once() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(1000.0, 10.0, 0.0, 5, 3), 1, 1.0, 0))
	var reached := [0]
	sim.state.enemy_reached_core.connect(func(_e: EnemyUnit) -> void: reached[0] += 1)
	var start_energy := sim.state.economy.current
	sim.run_until_over(10.0)
	assert_eq(reached[0], 1)
	assert_eq(sim.state.rift_core_health, sim.state.config.rift_core_max_health - 3)
	assert_eq(sim.state.enemy_count(), 0)
	assert_eq(sim.state.economy.current, start_energy, "no reward for a breach")
	assert_eq(sim.state.phase, BattleState.Phase.WAVES_CLEARED)


func test_core_destroyed_stops_battle() -> void:
	var config_health := Fixtures.config().rift_core_max_health
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(1000.0, 20.0, 0.0, 0, 5), config_health, 0.1, 0))
	var phases: Array[int] = []
	sim.state.phase_changed.connect(func(p: BattleState.Phase) -> void: phases.append(p))
	sim.run_until_over(60.0)
	assert_eq(sim.state.rift_core_health, 0)
	assert_eq(phases, [BattleState.Phase.CORE_DESTROYED] as Array[int])
	var ticks := sim.ticks
	sim.step()
	assert_eq(sim.ticks, ticks, "no ticks after the battle is over")


func test_warden_kills_enemy_with_exact_hits_and_reward_once() -> void:
	# Pyra deals 18 per hit (crit chance aside, so use Thorn: 5 dmg, no crit).
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(23.0, 0.5, 0.0, 7), 1, 1.0, 0))
	assert_eq(sim.state.try_place(&"thorn", Vector2i(2, 0)), ActionResult.Code.OK)
	var energy_after_place := sim.state.economy.current
	var hits: Array[float] = []
	var kills := [0]
	sim.state.enemy_damaged.connect(func(_e: EnemyUnit, amount: float, _c: bool) -> void: hits.append(amount))
	sim.state.enemy_killed.connect(func(_e: EnemyUnit, _r: int) -> void: kills[0] += 1)
	sim.run_until_over(120.0)
	assert_eq(kills[0], 1, "killed exactly once")
	assert_eq(hits, [5.0, 5.0, 5.0, 5.0, 3.0] as Array[float], "23 health: four full hits and a final 3")
	assert_eq(sim.state.economy.current, energy_after_place + 7, "reward granted once")
	assert_eq(sim.state.phase, BattleState.Phase.WAVES_CLEARED)


func test_armour_reduces_each_hit() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(100.0, 0.3, 4.0), 1, 1.0, 0))
	sim.state.try_place(&"thorn", Vector2i(2, 0))
	var hits: Array[float] = []
	sim.state.enemy_damaged.connect(func(_e: EnemyUnit, amount: float, _c: bool) -> void: hits.append(amount))
	for i in 1500:
		sim.step()
	assert_true(hits.size() > 0)
	for h in hits:
		assert_almost_eq(h, 1.0, 0.0001, "5 damage minus 4 armour")


func test_overkill_projectiles_fizzle_without_double_reward() -> void:
	# Four Wardens fire at one weak enemy on the same tick: one hit kills it,
	# the other projectiles fizzle, and the reward is granted once.
	var empty := WaveSet.new()
	var sim := _sim(empty)
	for cell in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]:
		sim.state.try_place(&"thorn", cell)
	var enemy := sim.state.spawn_enemy(Fixtures.make_enemy(5.0, 0.01, 0.0, 9), 0)
	enemy.distance = 11.4  # back route, level with the middle of the grid
	var energy := sim.state.economy.current
	var outcomes := {"hit": 0, "fizzle": 0}
	sim.state.projectile_finished.connect(func(_p: Projectile, hit: bool) -> void: outcomes["hit" if hit else "fizzle"] += 1)
	sim.run_until_over(10.0)
	assert_eq(sim.state.economy.current, energy + 9)
	assert_eq(outcomes["hit"], 1)
	assert_eq(outcomes["fizzle"], 3, "the other three projectiles fizzled")
	assert_eq(sim.state.get_projectiles().size(), 0, "nothing left in flight")
	assert_eq(sim.state.phase, BattleState.Phase.WAVES_CLEARED)


func test_warden_retargets_after_kill() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(10.0, 0.4, 0.0, 1), 3, 0.5, 0))
	sim.state.try_place(&"pyra", Vector2i(2, 0))
	var kills := [0]
	sim.state.enemy_killed.connect(func(_e: EnemyUnit, _r: int) -> void: kills[0] += 1)
	sim.run_until_over(120.0)
	assert_eq(kills[0], 3, "every enemy killed by one Warden")


func test_wardens_only_fire_at_targets_in_range() -> void:
	var config := Fixtures.config(9999)
	config.energy_cap = 9999
	var state := BattleState.new(config, Fixtures.deck(), Fixtures.layout())
	var sim := BattleSimulation.new(state, Fixtures.make_waves(Fixtures.make_enemy(1000.0, 1.0), 4, 0.5))
	for cell in GridModel.all_cells():
		state.try_place(&"glacien", cell)
	assert_eq(state.unit_count(), 15)
	var report := {"shots": 0, "bad": 0}
	# Checked at the moment of firing, inside the signal.
	var check := func(p: Projectile) -> void:
		report["shots"] += 1
		var unit := state.get_unit(p.source_unit_id)
		var target := state.get_enemy(p.target_id)
		if target == null or not target.alive or not Targeting.in_range(unit.position, unit.definition.stats.attack_range, target):
			report["bad"] += 1
	state.projectile_fired.connect(check)
	for i in 600:
		sim.step()
	state.projectile_fired.disconnect(check)
	assert_true(report["shots"] > 50, "Wardens fired (%d shots)" % report["shots"])
	assert_eq(report["bad"], 0, "no shots at invalid targets")


func test_attack_rate_matches_stats() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.make_enemy(100000.0, 0.05), 1, 1.0, 0))
	sim.state.try_place(&"thorn", Vector2i(4, 0))  # 2.5 attacks per second
	var shots := [0]
	sim.state.projectile_fired.connect(func(_p: Projectile) -> void: shots[0] += 1)
	var seconds := 10.0
	for i in int(seconds * 30):
		sim.step()
	assert_true(absi(shots[0] - 25) <= 1, "about 25 shots in 10 s, got %d" % shots[0])


func test_energy_regeneration() -> void:
	var config := Fixtures.config(0)
	config.energy_regen_per_second = 5.0
	var sim := BattleSimulation.new(BattleState.new(config, Fixtures.deck(), Fixtures.layout()), Fixtures.make_waves(Fixtures.hollowling(), 1, 1.0))
	for i in 300:  # 10 seconds
		sim.step()
	assert_eq(sim.state.economy.current, 50)


func test_same_seed_same_battle() -> void:
	var results: Array = []
	for run in 2:
		var sim := _sim(Fixtures.waves(), 600)
		for cell in [Vector2i(0, 2), Vector2i(2, 2), Vector2i(4, 2), Vector2i(1, 0), Vector2i(3, 0)]:
			sim.state.try_place(&"volt", cell)
		sim.waves.begin_now()
		sim.run_until_over(400.0)
		results.append([sim.ticks, sim.state.rift_core_health, sim.state.economy.current, sim.state.phase])
	assert_eq(results[0], results[1])


func test_advance_runs_whole_ticks_and_caps_hitches() -> void:
	var sim := _sim(Fixtures.make_waves(Fixtures.hollowling(), 1))
	var alpha := sim.advance(sim.tick_seconds * 2.5)
	assert_eq(sim.ticks, 2)
	assert_almost_eq(alpha, 0.5, 0.001)
	sim.advance(10.0)
	assert_eq(sim.ticks, 2 + BattleSimulation.MAX_STEPS_PER_FRAME, "a long hitch is capped")
