extends TestCase
## Whole battles run headless at full speed on the real data. These catch
## combat locks (enemies that never resolve) and give a balance smoke check.

const MAX_BATTLE_SECONDS: float = 600.0


func _new_sim(energy: int) -> BattleSimulation:
	var config := Fixtures.config(energy)
	config.energy_cap = maxi(energy, config.energy_cap)
	return BattleSimulation.new(BattleState.new(config, Fixtures.deck(), Fixtures.layout()), Fixtures.waves())


func _count_outcomes(state: BattleState) -> Dictionary:
	var counts := {"spawned": 0, "killed": 0, "breached": 0}
	state.enemy_spawned.connect(func(_e: EnemyUnit) -> void: counts["spawned"] += 1)
	state.enemy_killed.connect(func(_e: EnemyUnit, _r: int) -> void: counts["killed"] += 1)
	state.enemy_reached_core.connect(func(_e: EnemyUnit) -> void: counts["breached"] += 1)
	return counts


func test_full_defence_clears_every_wave() -> void:
	var sim := _new_sim(5000)
	var layout: Array = [
		[&"volt", Vector2i(0, 0)], [&"pyra", Vector2i(1, 0)], [&"glacien", Vector2i(2, 0)], [&"pyra", Vector2i(3, 0)], [&"volt", Vector2i(4, 0)],
		[&"thorn", Vector2i(0, 1)], [&"solara", Vector2i(1, 1)], [&"volt", Vector2i(2, 1)], [&"solara", Vector2i(3, 1)], [&"thorn", Vector2i(4, 1)],
		[&"volt", Vector2i(0, 2)], [&"pyra", Vector2i(1, 2)], [&"glacien", Vector2i(2, 2)], [&"pyra", Vector2i(3, 2)], [&"volt", Vector2i(4, 2)],
	]
	for entry: Array in layout:
		assert_eq(sim.state.try_place(entry[0], entry[1]), ActionResult.Code.OK)
	var counts := _count_outcomes(sim.state)
	sim.waves.begin_now()
	sim.run_until_over(MAX_BATTLE_SECONDS)
	assert_eq(sim.state.phase, BattleState.Phase.WAVES_CLEARED)
	assert_eq(counts["spawned"], Fixtures.waves().total_enemies())
	assert_eq(counts["killed"] + counts["breached"], counts["spawned"], "every enemy resolved")
	assert_eq(sim.state.get_projectiles().size(), 0)
	print("    full defence: %d killed, %d breached, core %d, %.0fs" % [counts["killed"], counts["breached"],
		sim.state.rift_core_health, sim.ticks * sim.tick_seconds])


func test_no_defence_loses_the_core() -> void:
	var sim := _new_sim(0)
	var counts := _count_outcomes(sim.state)
	sim.run_until_over(MAX_BATTLE_SECONDS)
	assert_eq(sim.state.phase, BattleState.Phase.CORE_DESTROYED)
	assert_eq(sim.state.rift_core_health, 0)
	assert_eq(counts["killed"], 0)


func test_scripted_player_finishes_battle() -> void:
	# A simple player: each second, summon the cheapest affordable card onto
	# the free tile nearest the middle of the front row. Starting Energy and
	# regeneration come from the real config.
	var sim := _new_sim(-1)
	var config := Fixtures.config()
	sim.state.config.energy_regen_per_second = config.energy_regen_per_second
	var counts := _count_outcomes(sim.state)
	var order: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 0), Vector2i(1, 2), Vector2i(3, 0), Vector2i(3, 2),
		Vector2i(1, 0), Vector2i(2, 1), Vector2i(0, 2), Vector2i(4, 0), Vector2i(4, 2), Vector2i(0, 0),
		Vector2i(1, 1), Vector2i(3, 1), Vector2i(0, 1), Vector2i(4, 1)]
	var cards: Array[StringName] = [&"volt", &"pyra", &"glacien", &"solara", &"thorn"]
	var next_card := 0
	var max_ticks := int(MAX_BATTLE_SECONDS * sim.state.config.tick_rate)
	for tick in max_ticks:
		if sim.state.is_over():
			break
		if tick % sim.state.config.tick_rate == 0:
			for cell in order:
				if not sim.state.grid.is_occupied(cell):
					if sim.state.try_place(cards[next_card % cards.size()], cell) == ActionResult.Code.OK:
						next_card += 1
					break
		sim.step()
	assert_true(sim.state.is_over(), "battle reached an outcome")
	assert_eq(counts["killed"] + counts["breached"] + sim.state.enemy_count(), counts["spawned"])
	print("    scripted player: %s, %d Wardens, %d killed, %d breached, core %d/%d" % [
		BattleState.Phase.keys()[sim.state.phase], sim.state.unit_count(), counts["killed"], counts["breached"],
		sim.state.rift_core_health, sim.state.config.rift_core_max_health])


func test_sixty_enemies_tick_within_budget() -> void:
	var sim := _new_sim(5000)
	for cell in GridModel.all_cells():
		sim.state.try_place(&"volt", cell)
	var tough := Fixtures.make_enemy(1000000.0, 0.4)
	for i in 60:
		var enemy := sim.state.spawn_enemy(tough, i % 2)
		enemy.distance = float(i % 30) * 0.5
	var started := Time.get_ticks_usec()
	var ticks := 300
	for i in ticks:
		sim.step()
	var per_tick_ms := (Time.get_ticks_usec() - started) / 1000.0 / ticks
	assert_eq(sim.state.enemy_count(), 60)
	assert_true(per_tick_ms < 2.0, "%.3f ms per tick" % per_tick_ms)
	print("    60 enemies, 15 Wardens: %.3f ms per tick" % per_tick_ms)
