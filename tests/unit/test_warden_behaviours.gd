extends TestCase
## Each Warden's attack behaviour, passive and charge, on the real data.

const BACK: int = 0  # route index along the back (row 0) side of the grid


func _sim() -> BattleSimulation:
	return Fixtures.combat_sim()


func _steps(sim: BattleSimulation, seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		sim.step()


func _still(health: float, armour: float = 0.0) -> EnemyDefinition:
	return Fixtures.make_enemy(health, 0.01, armour, 0)


func test_six_wardens_have_distinct_identities() -> void:
	var registry := Fixtures.registry()
	assert_eq(registry.wardens.size(), 6)
	var abilities := {}
	var attack_kinds := {}
	for definition in registry.wardens:
		assert_eq(definition.validate(), PackedStringArray(), "%s data valid" % definition.id)
		abilities[definition.ability.kind] = true
		attack_kinds[definition.attack.kind] = true
	assert_eq(abilities.size(), 6, "six different abilities")
	assert_eq(attack_kinds.size(), 5, "five attack styles (Glacien and Thorn both fire bolts)")


func test_pyra_lobs_splash_that_burns_a_cluster() -> void:
	var sim := _sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	var d := Fixtures.nearest_distance(sim.state.routes[BACK], pyra.position)
	var cluster: Array[EnemyUnit] = []
	for offset in [-0.6, 0.0, 0.6]:
		cluster.append(Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + offset))
	var outsider := Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + 5.0)
	var splashes := [0]
	sim.state.splash.connect(func(_c: Vector3, _r: float, _d: WardenDefinition) -> void: splashes[0] += 1)
	_steps(sim, 0.6)
	assert_eq(splashes[0], 1, "one fireball landed")
	for enemy in cluster:
		assert_true(enemy.health < 1000.0, "every enemy in the splash was hit")
		assert_true(enemy.is_burning(), "and set burning")
	assert_eq(outsider.health, 1000.0, "the enemy outside the splash was untouched")
	assert_false(outsider.is_burning())


func test_pyra_aims_at_the_densest_group() -> void:
	var sim := _sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	var d := Fixtures.nearest_distance(sim.state.routes[BACK], pyra.position)
	var lone := Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + 3.5)  # nearest the Core
	var group: Array[EnemyUnit] = []
	for offset in [-3.0, -2.6, -2.2]:
		group.append(Fixtures.spawn_at(sim.state, _still(1000.0), BACK, d + offset))
	var fired: Array[int] = []
	sim.state.projectile_fired.connect(func(p: Projectile) -> void: fired.append(p.target_id))
	sim.step()
	assert_eq(fired.size(), 1)
	assert_ne(fired[0], lone.unit_id, "did not shoot the lone enemy")
	assert_eq(fired[0], group[2].unit_id, "shot the group member nearest the Core")


func test_glacien_chills_and_freezes() -> void:
	var sim := _sim()
	var glacien := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	var enemy := Fixtures.spawn_near(sim.state, glacien, Fixtures.make_enemy(100000.0, 0.01, 0.0, 0))
	_steps(sim, 1.2)
	assert_true(enemy.is_chilled(), "a bolt chilled the enemy")
	var froze := false
	for i in 30 * 6:
		sim.step()
		froze = froze or enemy.is_frozen()
	assert_true(froze, "repeated chills froze it")


func test_volt_chain_jumps_with_falloff() -> void:
	var sim := _sim()
	var volt := Fixtures.place(sim.state, &"volt", Vector2i(2, 0))
	var d := Fixtures.nearest_distance(sim.state.routes[BACK], volt.position)
	for i in 6:
		Fixtures.spawn_at(sim.state, _still(10000.0), BACK, d - 1.5 + i * 1.0)
	var hits: Array[float] = []
	sim.state.enemy_damaged.connect(func(_e: EnemyUnit, amount: float, _c: bool) -> void: hits.append(amount))
	var arcs: Array[PackedVector3Array] = []
	sim.state.instant_attack.connect(func(_u: WardenUnit, _k: AttackProfile.Kind, points: PackedVector3Array) -> void: arcs.append(points))
	sim.step()
	var jumps := volt.definition.attack.chain_jumps
	assert_eq(hits.size(), jumps + 1, "first target plus %d jumps" % jumps)
	for i in range(1, hits.size()):
		assert_almost_eq(hits[i] / hits[i - 1], 1.0 - volt.definition.attack.chain_falloff, 0.001, "25% less each jump")
	assert_eq(arcs.size(), 1)
	assert_eq(arcs[0].size(), jumps + 2, "arc starts at Volt and visits each enemy")
	assert_eq(sim.state.get_projectiles().size(), 0, "lightning is instant")


func test_volt_chain_never_hits_an_enemy_twice() -> void:
	var sim := _sim()
	var volt := Fixtures.place(sim.state, &"volt", Vector2i(2, 0))
	var a := Fixtures.spawn_near(sim.state, volt, _still(10000.0))
	var b := Fixtures.spawn_near(sim.state, volt, _still(10000.0), BACK, 1.0)
	var hit_ids: Array[int] = []
	sim.state.enemy_damaged.connect(func(e: EnemyUnit, _a: float, _c: bool) -> void: hit_ids.append(e.unit_id))
	sim.step()
	hit_ids.sort()
	assert_eq(hit_ids, [a.unit_id, b.unit_id] as Array[int])


func test_volt_crits_often() -> void:
	var sim := _sim()
	var volt := Fixtures.place(sim.state, &"volt", Vector2i(2, 0))
	Fixtures.spawn_near(sim.state, volt, _still(1000000.0))
	var counts := {"crit": 0, "all": 0}
	sim.state.instant_attack.connect(func(_u: WardenUnit, _k: AttackProfile.Kind, _p: PackedVector3Array) -> void: counts["all"] += 1)
	sim.state.enemy_damaged.connect(func(_e: EnemyUnit, _a: float, crit: bool) -> void:
		if crit: counts["crit"] += 1)
	_steps(sim, 60.0)
	var rate := float(counts["crit"]) / float(counts["all"])
	assert_true(rate > 0.12 and rate < 0.28, "about 20%% crits, got %.2f" % rate)


func test_thorn_poisons_the_strongest() -> void:
	var sim := _sim()
	var thorn := Fixtures.place(sim.state, &"thorn", Vector2i(2, 0))
	var weak := Fixtures.spawn_near(sim.state, thorn, _still(100.0))
	var strong := Fixtures.spawn_near(sim.state, thorn, _still(900.0), BACK, 1.0)
	_steps(sim, 2.0)
	assert_true(strong.poison_stacks >= 3, "poison stacked on the strongest (%d)" % strong.poison_stacks)
	assert_false(weak.is_poisoned(), "the weaker enemy was ignored")


func test_aegis_pulse_hits_everything_in_range_only() -> void:
	var sim := _sim()
	var aegis := Fixtures.place(sim.state, &"aegis", Vector2i(2, 0))
	var reach := aegis.definition.stats.attack_range
	var inside: Array[EnemyUnit] = []
	inside.append(Fixtures.spawn_near(sim.state, aegis, _still(1000.0)))
	inside.append(Fixtures.spawn_near(sim.state, aegis, _still(1000.0), BACK, 1.5))
	var other_route := Fixtures.spawn_near(sim.state, aegis, _still(1000.0), 1)
	var far := Fixtures.spawn_near(sim.state, aegis, _still(1000.0), BACK, reach + 2.0)
	var pulses := [0]
	sim.state.instant_attack.connect(func(_u: WardenUnit, kind: AttackProfile.Kind, _p: PackedVector3Array) -> void:
		if kind == AttackProfile.Kind.PULSE: pulses[0] += 1)
	sim.step()
	assert_eq(pulses[0], 1)
	for enemy in inside:
		assert_almost_eq(enemy.health, 1000.0 - aegis.definition.stats.damage, 0.001, "enemy in range was hit")
	assert_eq(other_route.health, 1000.0, "the far route is out of reach from row 0")
	assert_eq(far.health, 1000.0, "the enemy beyond range was not hit")


func test_aegis_guard_shields_the_core_and_regenerates() -> void:
	var sim := _sim()
	var aegis := Fixtures.place(sim.state, &"aegis", Vector2i(0, 1))
	var guard := aegis.definition.passive.magnitude
	assert_almost_eq(sim.state.shield_total(), guard, 0.001, "arrives with a full shield")
	var max_health := sim.state.rift_core_health
	var breacher := Fixtures.make_enemy(1.0, 1.0, 0.0, 0, 2)
	sim.state.enemy_breaches_core(Fixtures.spawn_at(sim.state, breacher, BACK, 0.0))
	assert_eq(sim.state.rift_core_health, max_health, "the shield absorbed 2 damage")
	assert_almost_eq(sim.state.guard_shield, guard - 2.0, 0.001)
	_steps(sim, 1.0 / aegis.definition.passive.regen_per_second)
	assert_almost_eq(sim.state.guard_shield, guard - 1.0, 0.05, "regenerated one point")
	sim.state.enemy_breaches_core(Fixtures.spawn_at(sim.state, Fixtures.make_enemy(1.0, 1.0, 0.0, 0, 5), BACK, 0.0))
	assert_eq(sim.state.rift_core_health, max_health - 3, "damage beyond the shield reaches the Core")


func test_two_guards_add_up_and_removal_caps_shield() -> void:
	var sim := _sim()
	var a := Fixtures.place(sim.state, &"aegis", Vector2i(0, 0))
	Fixtures.place(sim.state, &"aegis", Vector2i(0, 2))
	var guard := a.definition.passive.magnitude
	assert_almost_eq(sim.state.shield_total(), guard * 2.0, 0.001)
	sim.state.remove_unit(a.unit_id)
	assert_almost_eq(sim.state.shield_total(), guard, 0.001)


func test_solara_beam_is_instant() -> void:
	var sim := _sim()
	var solara := Fixtures.place(sim.state, &"solara", Vector2i(2, 0))
	var enemy := Fixtures.spawn_near(sim.state, solara, _still(1000.0))
	sim.step()
	assert_almost_eq(enemy.health, 1000.0 - solara.definition.stats.damage, 0.001, "hit on the same tick")
	assert_eq(sim.state.get_projectiles().size(), 0)


func _shots_in(sim: BattleSimulation, unit: WardenUnit, seconds: float) -> int:
	var shots := [0]
	var count := func(p: Projectile) -> void:
		if p.source_unit_id == unit.unit_id:
			shots[0] += 1
	sim.state.projectile_fired.connect(count)
	_steps(sim, seconds)
	sim.state.projectile_fired.disconnect(count)
	return shots[0]


func test_solara_radiance_speeds_up_orthogonal_neighbours() -> void:
	var lone_sim := _sim()
	var lone := Fixtures.place(lone_sim.state, &"glacien", Vector2i(2, 0))
	Fixtures.spawn_near(lone_sim.state, lone, _still(1000000.0))
	var base := _shots_in(lone_sim, lone, 10.0)

	var sim := _sim()
	var boosted := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	Fixtures.place(sim.state, &"solara", Vector2i(2, 1))
	Fixtures.spawn_near(sim.state, boosted, _still(1000000.0))
	var faster := _shots_in(sim, boosted, 10.0)
	var bonus := (Fixtures.registry().find(&"solara") as WardenDefinition).passive.magnitude
	assert_true(absi(faster - roundi(base * (1.0 + bonus))) <= 1, "%d shots became %d" % [base, faster])


func test_radiance_does_not_reach_diagonals() -> void:
	var sim := _sim()
	var glacien := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	Fixtures.place(sim.state, &"solara", Vector2i(3, 1))
	assert_almost_eq(sim.state.haste_for(glacien), 1.0, 0.0001)
	Fixtures.place(sim.state, &"solara", Vector2i(1, 0))
	assert_almost_eq(sim.state.haste_for(glacien), 1.2, 0.0001)


func test_attacks_charge_the_ability() -> void:
	var sim := _sim()
	var glacien := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	Fixtures.spawn_near(sim.state, glacien, _still(1000000.0))
	var needed := glacien.definition.ability.charge_attacks
	assert_eq(glacien.charge(), 0.0)
	# The first attack is immediate, so this window holds needed - 1 attacks.
	_steps(sim, (needed - 1) / glacien.definition.stats.attacks_per_second - 0.5)
	assert_false(glacien.is_ability_ready(), "not ready one attack early")
	assert_true(glacien.charge() > 0.85)
	_steps(sim, 1.0 / glacien.definition.stats.attacks_per_second)
	assert_true(glacien.is_ability_ready())
	_steps(sim, 5.0)
	assert_eq(glacien.charge(), 1.0, "charge never overflows")


func test_no_charge_without_targets() -> void:
	var sim := _sim()
	var pyra := Fixtures.place(sim.state, &"pyra", Vector2i(2, 0))
	_steps(sim, 10.0)
	assert_eq(pyra.charge(), 0.0)
