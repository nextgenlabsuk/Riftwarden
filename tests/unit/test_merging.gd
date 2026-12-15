extends TestCase
## Merge rules: two Wardens of the same type and rank become one Warden of
## the next rank, drawn at random from the deck.


func _sim() -> BattleSimulation:
	return Fixtures.combat_sim()


func test_two_matching_wardens_merge_into_next_rank() -> void:
	var state := _sim().state
	var a := Fixtures.place(state, &"pyra", Vector2i(0, 0))
	var b := Fixtures.place(state, &"pyra", Vector2i(1, 0))
	var merged := []
	state.wardens_merged.connect(func(result: WardenUnit, from: Vector2i) -> void: merged.append([result, from]))
	var energy := state.economy.current
	assert_eq(state.try_merge(a.unit_id, b.unit_id), ActionResult.Code.OK)
	assert_eq(state.unit_count(), 1, "two became one")
	assert_false(state.grid.is_occupied(Vector2i(0, 0)), "the dragged Warden's tile is freed")
	var result := state.get_unit_at(Vector2i(1, 0))
	assert_not_null(result, "the result stands on the target tile")
	assert_eq(result.tier, 2)
	assert_not_null(state.deck.find(result.definition.id), "the new Warden comes from the deck")
	assert_eq(state.economy.current, energy, "merging is free")
	assert_eq(merged.size(), 1)
	assert_eq(merged[0][1], Vector2i(0, 0))


func test_merge_needs_same_warden_and_rank() -> void:
	var state := _sim().state
	var pyra := Fixtures.place(state, &"pyra", Vector2i(0, 0))
	var volt := Fixtures.place(state, &"volt", Vector2i(1, 0))
	assert_eq(state.try_merge(pyra.unit_id, volt.unit_id), ActionResult.Code.MERGE_DIFFERENT_WARDEN)
	var pyra2 := Fixtures.place(state, &"pyra", Vector2i(2, 0))
	pyra2.tier = 2
	assert_eq(state.try_merge(pyra.unit_id, pyra2.unit_id), ActionResult.Code.MERGE_DIFFERENT_RANK)
	assert_eq(state.try_merge(pyra.unit_id, pyra.unit_id), ActionResult.Code.MERGE_SAME_UNIT)
	assert_eq(state.try_merge(pyra.unit_id, 999), ActionResult.Code.UNKNOWN_UNIT)
	assert_eq(state.unit_count(), 3, "nothing changed")


func test_rank_is_capped() -> void:
	var state := _sim().state
	var a := Fixtures.place(state, &"thorn", Vector2i(0, 0))
	var b := Fixtures.place(state, &"thorn", Vector2i(1, 0))
	a.tier = state.config.max_rank
	b.tier = state.config.max_rank
	assert_eq(state.try_merge(a.unit_id, b.unit_id), ActionResult.Code.MAX_RANK)


func test_merge_result_is_deterministic_for_a_seed() -> void:
	var picks: Array = []
	for run in 2:
		var state := _sim().state
		var ids: Array[StringName] = []
		for i in 5:
			var a := Fixtures.place(state, &"glacien", Vector2i(0, 0))
			var b := Fixtures.place(state, &"glacien", Vector2i(1, 0))
			state.try_merge(a.unit_id, b.unit_id)
			var result := state.get_unit_at(Vector2i(1, 0))
			ids.append(result.definition.id)
			state.remove_unit(result.unit_id)
		picks.append(ids)
	assert_eq(picks[0], picks[1])


func test_higher_rank_hits_harder_and_faster() -> void:
	var sim := _sim()
	var low := Fixtures.place(sim.state, &"glacien", Vector2i(2, 0))
	var high := Fixtures.place(sim.state, &"glacien", Vector2i(2, 2))
	high.tier = 3
	assert_almost_eq(sim.state.haste_for(high), 1.0 + 2.0 * sim.state.config.rank_attack_speed_bonus, 0.0001)
	assert_almost_eq(sim.state.haste_for(low), 1.0, 0.0001)
	var hits := {}
	sim.state.projectile_fired.connect(func(p: Projectile) -> void: hits[p.source_unit_id] = p.damage)
	Fixtures.spawn_near(sim.state, low, Fixtures.make_enemy(100000.0, 0.01))
	Fixtures.spawn_near(sim.state, high, Fixtures.make_enemy(100000.0, 0.01), 1)
	sim.step()
	assert_almost_eq(hits[high.unit_id] / hits[low.unit_id], DamageCalculator.tier_multiplier(3), 0.0001)


func test_merge_partners_lists_matching_tiles() -> void:
	var state := _sim().state
	var a := Fixtures.place(state, &"volt", Vector2i(0, 0))
	Fixtures.place(state, &"volt", Vector2i(4, 2))
	Fixtures.place(state, &"pyra", Vector2i(2, 1))
	assert_eq(state.merge_partners(a.unit_id), [Vector2i(4, 2)] as Array[Vector2i])


func test_tapping_a_matching_warden_merges() -> void:
	var state := _sim().state
	var flow := PlacementFlow.new(state)
	Fixtures.place(state, &"solara", Vector2i(0, 0))
	Fixtures.place(state, &"solara", Vector2i(3, 1))
	Fixtures.place(state, &"volt", Vector2i(4, 2))
	assert_eq(flow.tap_cell(Vector2i(0, 0)), ActionResult.Code.OK)
	assert_eq(flow.tap_cell(Vector2i(4, 2)), ActionResult.Code.OK, "a different Warden is simply selected")
	assert_eq(state.unit_count(), 3)
	flow.tap_cell(Vector2i(0, 0))
	assert_eq(flow.tap_cell(Vector2i(3, 1)), ActionResult.Code.OK)
	assert_eq(state.unit_count(), 2, "merged")
	var result := state.get_unit_at(Vector2i(3, 1))
	assert_eq(result.tier, 2)
	assert_eq(flow.mode, PlacementFlow.Mode.UNIT_SELECTED)
	assert_eq(flow.selected_unit_id, result.unit_id, "the new Warden is selected")
