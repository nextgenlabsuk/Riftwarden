extends TestCase

var state: BattleState
var flow: PlacementFlow


func before_each() -> void:
	state = Fixtures.state(300)
	flow = PlacementFlow.new(state)


func test_starts_idle() -> void:
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)
	assert_null(flow.get_focused_definition())


func test_select_card_then_tap_empty_tile_places() -> void:
	assert_eq(flow.select_card(&"pyra"), ActionResult.Code.OK)
	assert_eq(flow.mode, PlacementFlow.Mode.CARD_SELECTED)
	assert_eq(flow.get_focused_definition().id, &"pyra")
	assert_eq(flow.tap_cell(Vector2i(2, 2)), ActionResult.Code.OK)
	assert_eq(state.get_unit_at(Vector2i(2, 2)).definition.id, &"pyra")
	assert_eq(flow.mode, PlacementFlow.Mode.UNIT_SELECTED, "new Warden becomes selected")


func test_tap_occupied_tile_with_card_is_rejected_and_keeps_card() -> void:
	state.try_place(&"thorn", Vector2i(1, 1))
	flow.select_card(&"pyra")
	var before := state.economy.current
	assert_eq(flow.tap_cell(Vector2i(1, 1)), ActionResult.Code.TILE_OCCUPIED)
	assert_eq(flow.mode, PlacementFlow.Mode.CARD_SELECTED)
	assert_eq(state.economy.current, before)


func test_select_same_card_toggles_off() -> void:
	flow.select_card(&"volt")
	flow.select_card(&"volt")
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)


func test_unaffordable_card_cannot_be_selected() -> void:
	state = Fixtures.state(50)
	flow = PlacementFlow.new(state)
	assert_eq(flow.select_card(&"pyra"), ActionResult.Code.NOT_ENOUGH_ENERGY)
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)


func test_tap_placed_warden_selects_it() -> void:
	state.try_place(&"glacien", Vector2i(3, 0))
	assert_eq(flow.tap_cell(Vector2i(3, 0)), ActionResult.Code.OK)
	assert_eq(flow.mode, PlacementFlow.Mode.UNIT_SELECTED)
	assert_eq(flow.get_focused_definition().id, &"glacien")


func test_tap_empty_tile_without_card_deselects() -> void:
	state.try_place(&"glacien", Vector2i(3, 0))
	flow.tap_cell(Vector2i(3, 0))
	assert_eq(flow.tap_cell(Vector2i(0, 0)), ActionResult.Code.TILE_EMPTY)
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)


func test_tap_outside_grid_cancels() -> void:
	flow.select_card(&"pyra")
	assert_eq(flow.tap_cell(GridModel.NO_CELL), ActionResult.Code.OUT_OF_BOUNDS)
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)


func test_drop_card_places_directly() -> void:
	assert_eq(flow.drop_card(&"thorn", Vector2i(4, 1)), ActionResult.Code.OK)
	assert_eq(flow.mode, PlacementFlow.Mode.UNIT_SELECTED)
	assert_eq(flow.drop_card(&"thorn", Vector2i(4, 1)), ActionResult.Code.TILE_OCCUPIED)


func test_removing_selected_unit_clears_selection() -> void:
	flow.drop_card(&"thorn", Vector2i(4, 1))
	state.remove_all_units()
	assert_eq(flow.mode, PlacementFlow.Mode.IDLE)


func test_selection_changed_emitted_once_per_change() -> void:
	var count := [0]
	flow.selection_changed.connect(func() -> void: count[0] += 1)
	flow.select_card(&"pyra")
	flow.select_card(&"glacien")
	flow.cancel()
	flow.cancel()
	assert_eq(count[0], 3)
