extends TestCase


func test_initial_state_from_config() -> void:
	var state := Fixtures.state()
	var config := Fixtures.config()
	assert_eq(state.economy.current, config.starting_energy)
	assert_eq(state.rift_core_health, config.rift_core_max_health)
	assert_eq(state.unit_count(), 0)


func test_place_deducts_cost_exactly_once() -> void:
	var state := Fixtures.state(300)
	var pyra := state.deck.find(&"pyra")
	var spent: Array[int] = []
	state.economy.energy_changed.connect(func(_c: int, d: int) -> void: spent.append(d))
	assert_eq(state.try_place(&"pyra", Vector2i(2, 1)), ActionResult.Code.OK)
	assert_eq(state.economy.current, 300 - pyra.summon_cost)
	assert_eq(spent, [-pyra.summon_cost] as Array[int])
	var unit := state.get_unit_at(Vector2i(2, 1))
	assert_not_null(unit)
	assert_eq(unit.definition.id, &"pyra")
	assert_eq(unit.cell, Vector2i(2, 1))
	assert_eq(unit.tier, 1)


func test_every_cell_accepts_a_warden() -> void:
	var config := Fixtures.config(9999)
	config.energy_cap = 9999
	var state := BattleState.new(config, Fixtures.deck(), Fixtures.layout())
	for cell in GridModel.all_cells():
		assert_eq(state.try_place(&"thorn", cell), ActionResult.Code.OK, "cell %s" % cell)
	assert_eq(state.unit_count(), 15)
	assert_eq(state.grid.empty_cells().size(), 0)


func test_occupied_cell_rejected_without_charge() -> void:
	var state := Fixtures.state(300)
	state.try_place(&"thorn", Vector2i(0, 0))
	var before := state.economy.current
	assert_eq(state.try_place(&"pyra", Vector2i(0, 0)), ActionResult.Code.TILE_OCCUPIED)
	assert_eq(state.economy.current, before, "no energy spent")
	assert_eq(state.get_unit_at(Vector2i(0, 0)).definition.id, &"thorn", "original Warden kept")
	assert_eq(state.unit_count(), 1)


func test_insufficient_energy_rejected() -> void:
	var state := Fixtures.state(50)
	assert_eq(state.try_place(&"pyra", Vector2i(1, 1)), ActionResult.Code.NOT_ENOUGH_ENERGY)
	assert_eq(state.economy.current, 50)
	assert_false(state.grid.is_occupied(Vector2i(1, 1)))


func test_unknown_and_out_of_deck_wardens_rejected() -> void:
	var state := Fixtures.state(300)
	assert_eq(state.try_place(&"nobody", Vector2i(1, 1)), ActionResult.Code.NOT_IN_DECK)
	assert_eq(state.try_place(&"aegis", Vector2i(1, 1)), ActionResult.Code.NOT_IN_DECK, "Aegis is not in the starter deck")


func test_out_of_bounds_rejected() -> void:
	var state := Fixtures.state(300)
	assert_eq(state.try_place(&"pyra", Vector2i(5, 1)), ActionResult.Code.OUT_OF_BOUNDS)
	assert_eq(state.economy.current, 300)


func test_same_warden_can_be_summoned_repeatedly() -> void:
	var state := Fixtures.state(300)
	assert_eq(state.try_place(&"thorn", Vector2i(0, 0)), ActionResult.Code.OK)
	assert_eq(state.try_place(&"thorn", Vector2i(1, 0)), ActionResult.Code.OK)
	assert_ne(state.get_unit_at(Vector2i(0, 0)).unit_id, state.get_unit_at(Vector2i(1, 0)).unit_id)


func test_placed_signal() -> void:
	var state := Fixtures.state(300)
	var placed: Array[WardenUnit] = []
	state.warden_placed.connect(func(u: WardenUnit) -> void: placed.append(u))
	state.try_place(&"volt", Vector2i(4, 0))
	state.try_place(&"volt", Vector2i(4, 0))
	assert_eq(placed.size(), 1)


func test_remove_unit_frees_cell() -> void:
	var state := Fixtures.state(300)
	state.try_place(&"volt", Vector2i(4, 0))
	var unit := state.get_unit_at(Vector2i(4, 0))
	assert_eq(state.remove_unit(unit.unit_id), ActionResult.Code.OK)
	assert_false(state.grid.is_occupied(Vector2i(4, 0)))
	assert_null(state.get_unit(unit.unit_id))
	assert_eq(state.remove_unit(unit.unit_id), ActionResult.Code.UNKNOWN_UNIT)
	assert_eq(state.try_place(&"volt", Vector2i(4, 0)), ActionResult.Code.OK, "cell reusable")


func test_remove_all_units() -> void:
	var state := Fixtures.state(300)
	state.try_place(&"thorn", Vector2i(0, 0))
	state.try_place(&"thorn", Vector2i(1, 0))
	state.remove_all_units()
	assert_eq(state.unit_count(), 0)
	assert_eq(state.grid.occupied_count(), 0)
