extends TestCase
## Runs the real battle scene and drives it through its public API and
## through simulated pointer input.

var harness: BattleHarness


func before_each() -> void:
	harness = BattleHarness.new(self, Vector2i(1920, 1080))
	await harness.settle(self)


func after_each() -> void:
	harness.dispose()
	await wait_frames(1)


func test_scene_builds_battlefield_grid_and_hud() -> void:
	var battle := harness.battle
	assert_not_null(battle.state)
	assert_eq(battle.grid_view.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Tile_")).size(), 15)
	assert_eq(battle.hud.cards.size(), 5)
	assert_not_null(battle.battlefield_view.get_node_or_null("RiftCore"))
	# Energy regenerates while the scene settles, so compare with the live value.
	battle.set_process(false)
	battle.hud.energy_meter.set_energy(battle.state.economy.current, battle.state.economy.cap, false)
	assert_eq(battle.hud.energy_meter.get_displayed_text(), str(battle.state.economy.current))
	assert_true(battle.state.economy.current >= battle.config.starting_energy)


func test_every_tile_selectable_and_placeable_by_screen_tap() -> void:
	var battle := harness.battle
	battle.state.economy.add(9999)
	for cell in GridModel.all_cells():
		assert_eq(battle.screen_to_cell(battle.cell_to_screen(cell)), cell, "pick %s" % cell)
		assert_eq(battle.select_card(&"thorn"), ActionResult.Code.OK)
		assert_eq(battle.tap_screen(battle.cell_to_screen(cell)), ActionResult.Code.OK, "place %s" % cell)
		if battle.state.economy.current < 100:
			battle.state.economy.add(500)
	assert_eq(battle.state.unit_count(), 15)
	assert_eq(battle.warden_layer.get_child_count(), 15)


func test_occupied_tile_rejects_second_warden() -> void:
	var battle := harness.battle
	var cell := Vector2i(2, 1)
	battle.select_card(&"pyra")
	assert_eq(battle.tap_screen(battle.cell_to_screen(cell)), ActionResult.Code.OK)
	var energy := battle.state.economy.current
	battle.select_card(&"glacien")
	assert_eq(battle.tap_screen(battle.cell_to_screen(cell)), ActionResult.Code.TILE_OCCUPIED)
	assert_eq(battle.state.economy.current, energy, "no energy spent")
	assert_eq(battle.state.get_unit_at(cell).definition.id, &"pyra")
	assert_eq(battle.hud.toast.get_message(), ActionResult.describe(ActionResult.Code.TILE_OCCUPIED))


func test_placed_view_stands_on_its_tile_and_is_selected() -> void:
	var battle := harness.battle
	battle.select_card(&"volt")
	battle.tap_screen(battle.cell_to_screen(Vector2i(4, 0)))
	var unit := battle.state.get_unit_at(Vector2i(4, 0))
	var view := battle.get_view(unit.unit_id)
	assert_not_null(view)
	var expected := battle.geometry.cell_to_world(Vector2i(4, 0))
	assert_almost_eq(view.position.x, expected.x, 0.001)
	assert_almost_eq(view.position.z, expected.z, 0.001)
	assert_true(view.is_selected())
	assert_eq(battle.hud.info_panel.get_title_text(), "Volt")


func test_energy_display_and_card_affordability_follow_spending() -> void:
	var battle := harness.battle
	battle.set_process(false)  # pause the battle so regeneration does not interfere
	battle.state.economy.try_spend(battle.state.economy.current - 85)
	await get_tree().create_timer(EnergyMeter.ANIMATION_SECONDS + 0.1).timeout
	assert_eq(battle.hud.energy_meter.get_displayed_text(), "85")
	assert_true(battle.hud.cards[&"thorn"].affordable, "Thorn costs 80")
	assert_false(battle.hud.cards[&"glacien"].affordable, "Glacien costs 90")
	assert_eq(battle.select_card(&"glacien"), ActionResult.Code.NOT_ENOUGH_ENERGY)
	assert_eq(battle.flow.mode, PlacementFlow.Mode.IDLE)


func test_tile_highlights_follow_selection() -> void:
	var battle := harness.battle
	battle.state.try_place(&"thorn", Vector2i(0, 0))
	battle.flow.cancel()
	battle.select_card(&"pyra")
	assert_eq(battle.grid_view.get_tile_state(Vector2i(1, 0)), GridView.TileState.VALID)
	assert_eq(battle.grid_view.get_tile_state(Vector2i(0, 0)), GridView.TileState.NORMAL, "occupied tile not offered")
	battle.flow.cancel()
	assert_eq(battle.grid_view.get_tile_state(Vector2i(1, 0)), GridView.TileState.NORMAL)


func test_pointer_input_card_then_tile() -> void:
	var battle := harness.battle
	var card: WardenCard = battle.hud.cards[&"glacien"]
	harness.click(card.get_global_rect().get_center())
	await wait_frames(1)
	assert_eq(battle.flow.mode, PlacementFlow.Mode.CARD_SELECTED)
	assert_eq(battle.flow.selected_card, &"glacien")
	harness.click(battle.cell_to_screen(Vector2i(3, 2)))
	await wait_frames(1)
	var unit := battle.state.get_unit_at(Vector2i(3, 2))
	assert_not_null(unit, "tap placed a Warden")
	if unit != null:
		assert_eq(unit.definition.id, &"glacien")


func test_pointer_tap_on_empty_ground_deselects() -> void:
	var battle := harness.battle
	battle.select_card(&"pyra")
	var free := battle.hud.get_free_rect()
	harness.click(free.position + Vector2(10, 10))
	await wait_frames(1)
	assert_eq(battle.flow.mode, PlacementFlow.Mode.IDLE)


func test_debug_clear_board_removes_views() -> void:
	var battle := harness.battle
	battle.state.try_place(&"thorn", Vector2i(0, 0))
	battle.state.try_place(&"thorn", Vector2i(1, 0))
	battle.state.remove_all_units()
	await wait_frames(1)
	assert_eq(battle.warden_layer.get_child_count(), 0)
	assert_eq(battle.state.grid.occupied_count(), 0)
