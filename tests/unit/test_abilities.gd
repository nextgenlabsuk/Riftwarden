extends TestCase
## Warden abilities: readiness, targeting and each ability's effect.

const BACK: int = 0


func _steps(sim: BattleSimulation, seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		sim.step()


func _still(health: float) -> EnemyDefinition:
	return Fixtures.make_enemy(health, 0.01, 0.0, 0)


func test_ability_needs_full_charge() -> void:
	var sim := Fixtures.combat_sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	Fixtures.spawn_near(sim.state, pyra, _still(1000.0))
	assert_eq(AbilityCaster.cast(sim.state, pyra.unit_id), ActionResult.Code.ABILITY_NOT_READY)
	assert_eq(AbilityCaster.cast(sim.state, 999), ActionResult.Code.UNKNOWN_UNIT)


func test_targeted_ability_needs_an_enemy_in_range_and_keeps_charge() -> void:
	var sim := Fixtures.combat_sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	Fixtures.charge_fully(pyra)
	assert_eq(AbilityCaster.cast(sim.state, pyra.unit_id), ActionResult.Code.NO_TARGET_IN_RANGE)
	assert_true(pyra.is_ability_ready(), "charge is kept")


func test_no_abilities_after_the_battle_ends() -> void:
	var sim := Fixtures.combat_sim()
	var solara := Fixtures.place(sim.state, &"solara", Vector2i(2, 0))
	Fixtures.charge_fully(solara)
	sim.state.set_phase(BattleState.Phase.CORE_DESTROYED)
	assert_eq(AbilityCaster.cast(sim.state, solara.unit_id), ActionResult.Code.BATTLE_OVER)


func test_inferno_wave_burns_the_densest_group() -> void:
	var sim := Fixtures.combat_sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	var ability := pyra.definition.ability
	var d := Fixtures.nearest_distance(sim.state.routes[BACK], pyra.position)
	var group: Array[EnemyUnit] = []
	for offset in [-0.5, 0.0, 0.5]:
		group.append(Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + offset))
	var outside := Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + ability.radius + 2.0)
	Fixtures.charge_fully(pyra)
	var used := [0]
	sim.state.ability_used.connect(func(_u: WardenUnit, _c: Vector3) -> void: used[0] += 1)
	assert_eq(AbilityCaster.cast(sim.state, pyra.unit_id), ActionResult.Code.OK)
	assert_eq(used[0], 1)
	for enemy in group:
		assert_almost_eq(enemy.health, 1000.0 - ability.damage, 0.001)
		assert_eq(enemy.burn_stacks, ability.effect.max_stacks, "full burn")
	assert_eq(outside.health, 1000.0)
	assert_eq(pyra.charge(), 0.0, "charge spent")
	assert_eq(AbilityCaster.cast(sim.state, pyra.unit_id), ActionResult.Code.ABILITY_NOT_READY)


func test_frozen_ground_slows_inside_and_expires() -> void:
	var sim := Fixtures.combat_sim()
	var glacien := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	var ability := glacien.definition.ability
	var target := Fixtures.spawn_near(sim.state, glacien, _still(1000000.0))
	Fixtures.charge_fully(glacien)
	var ended := [0]
	sim.state.zone_ended.connect(func(_z: GroundZone) -> void: ended[0] += 1)
	assert_eq(AbilityCaster.cast(sim.state, glacien.unit_id), ActionResult.Code.OK)
	assert_eq(sim.state.get_zones().size(), 1)
	# A runner crossing the zone moves at the slowed speed.
	var runner := Fixtures.spawn_at(sim.state, Fixtures.make_enemy(1000000.0, 3.0, 0.0, 0), BACK, target.distance - 1.0)
	var before := runner.distance
	sim.step()
	assert_almost_eq(runner.distance - before, 3.0 * (1.0 - ability.magnitude) * sim.tick_seconds, 0.0001)
	_steps(sim, ability.duration)
	assert_eq(ended[0], 1, "the zone ended")
	assert_eq(sim.state.get_zones().size(), 0)


func test_thunderstorm_strikes_on_its_interval() -> void:
	var sim := Fixtures.combat_sim()
	var volt := Fixtures.place(sim.state, &"volt", Vector2i(2, 0))
	var ability := volt.definition.ability
	Fixtures.spawn_near(sim.state, volt, _still(1000000.0))
	Fixtures.charge_fully(volt)
	var strikes := [0]
	sim.state.zone_strike.connect(func(_z: GroundZone, _at: Vector3) -> void: strikes[0] += 1)
	assert_eq(AbilityCaster.cast(sim.state, volt.unit_id), ActionResult.Code.OK)
	_steps(sim, ability.duration + 1.0)
	var expected := ceili(ability.duration / ability.interval)
	assert_true(absi(strikes[0] - expected) <= 1, "about %d strikes, got %d" % [expected, strikes[0]])


func test_rooted_dominion_holds_enemies_in_place() -> void:
	var sim := Fixtures.combat_sim()
	var thorn := Fixtures.place(sim.state, &"thorn", Vector2i(2, 0))
	var ability := thorn.definition.ability
	var walker := Fixtures.spawn_near(sim.state, thorn, Fixtures.make_enemy(1000000.0, 2.0, 0.0, 0))
	Fixtures.charge_fully(thorn)
	assert_eq(AbilityCaster.cast(sim.state, thorn.unit_id), ActionResult.Code.OK)
	var held_at := walker.distance
	_steps(sim, ability.duration - 0.1)
	assert_almost_eq(walker.distance, held_at, 0.0001, "did not move while rooted")
	_steps(sim, 0.5)
	assert_true(walker.distance > held_at, "moves again afterwards")


func test_sanctuary_shield_absorbs_and_knocks_back() -> void:
	var sim := Fixtures.combat_sim()
	var aegis := Fixtures.place(sim.state, &"aegis", Vector2i(0, 1))
	var ability := aegis.definition.ability
	var route := sim.state.routes[BACK]
	var near_core := Fixtures.spawn_at(sim.state, _still(1000.0), BACK, route.length - 1.0)
	var far_away := Fixtures.spawn_at(sim.state, _still(1000.0), BACK, 2.0)
	Fixtures.charge_fully(aegis)
	var shield_before := sim.state.shield_total()
	assert_eq(AbilityCaster.cast(sim.state, aegis.unit_id), ActionResult.Code.OK)
	assert_almost_eq(sim.state.shield_total(), shield_before + ability.magnitude, 0.001)
	assert_almost_eq(near_core.distance, route.length - 1.0 - ability.knockback, 0.001, "pushed back")
	assert_almost_eq(far_away.distance, 2.0, 0.001, "enemies far from the Core are not moved")
	_steps(sim, ability.duration + 0.2)
	assert_almost_eq(sim.state.bonus_shield, 0.0, 0.001, "the temporary shield expired")


func test_radiant_restoration_heals_and_hastes() -> void:
	var sim := Fixtures.combat_sim()
	var solara := Fixtures.place(sim.state, &"solara", Vector2i(2, 0))
	var glacien := Fixtures.place(sim.state, &"glacien", Vector2i(4, 2))
	var ability := solara.definition.ability
	sim.state.rift_core_health = sim.state.config.rift_core_max_health - 1
	Fixtures.charge_fully(solara)
	var healed := [0]
	sim.state.core_healed.connect(func(_h: int, amount: int) -> void: healed[0] = amount)
	assert_eq(AbilityCaster.cast(sim.state, solara.unit_id), ActionResult.Code.OK)
	assert_eq(sim.state.rift_core_health, sim.state.config.rift_core_max_health, "healed, capped at max")
	assert_eq(healed[0], 1)
	assert_almost_eq(sim.state.haste_for(glacien), 1.0 + ability.haste, 0.0001, "every Warden hasted")
	_steps(sim, ability.duration + 0.1)
	assert_almost_eq(sim.state.haste_for(glacien), 1.0, 0.0001, "haste wore off")


func test_battles_with_abilities_are_deterministic() -> void:
	var results: Array = []
	for run in 2:
		var cfg := Fixtures.config(900)
		var state := BattleState.new(cfg, Fixtures.full_deck(), Fixtures.layout())
		var sim := BattleSimulation.new(state, Fixtures.waves())
		for spec: Array in [[&"volt", Vector2i(2, 0)], [&"pyra", Vector2i(2, 2)], [&"glacien", Vector2i(3, 0)], [&"thorn", Vector2i(3, 2)], [&"solara", Vector2i(2, 1)], [&"aegis", Vector2i(0, 1)]]:
			state.try_place(spec[0], spec[1])
		sim.waves.begin_now()
		var casts := 0
		for i in 30 * 400:
			if state.is_over():
				break
			sim.step()
			for unit in state.get_units():
				if AbilityCaster.cast(state, unit.unit_id) == ActionResult.Code.OK:
					casts += 1
		results.append([sim.ticks, state.rift_core_health, state.economy.current, state.phase, casts])
	assert_eq(results[0], results[1])
	assert_true(int(results[0][4]) > 5, "abilities were used (%d)" % results[0][4])
