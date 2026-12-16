extends TestCase
## The card battle on the 2D ArenaMap: same rules as the 3D arena (Summon-only
## bar, random summons, merging by tap and drag, hearts, waves), drawn on the
## JSON-laid-out map.

var arena: CardArena2D


func before_each() -> void:
	get_window().content_scale_size = MainMenu.BATTLE_SCALE_SIZE
	arena = (load(CardArena2D.SCENE_PATH) as PackedScene).instantiate() as CardArena2D
	arena.random_seed = 42
	arena.deck = PackedStringArray(["ig_tinkerer_pip", "vw_sporeling", "ac_bellringer", "sf_censer_bearer", "sf_dawn_lancer"])
	add_child(arena)
	arena.set_process(false)
	await wait_frames(3)


func after_each() -> void:
	arena.queue_free()
	await wait_frames(1)


func test_the_menu_opens_the_2d_battle() -> void:
	var source := FileAccess.get_file_as_string("res://src/meta/main_menu.gd")
	assert_true(source.contains("CardArena2D.SCENE_PATH"), "launch_battle loads the 2D arena")


func test_bottom_bar_holds_only_the_summon_button() -> void:
	var bar := arena.hud.find_child("BottomBar", true, false)
	assert_eq(bar.get_child_count(), 1)
	assert_true(bar.get_child(0) is SummonButton)


func test_summon_puts_a_rank_one_unit_on_its_map_slot() -> void:
	var mana := arena.battle.mana
	var unit := arena.summon()
	assert_not_null(unit)
	assert_eq(unit.merge_rank, 1)
	assert_has(arena.deck, unit.card_id)
	assert_almost_eq(arena.battle.mana, mana - 10.0, 0.001)
	assert_eq(arena.hud.summon_button.cost, 20, "cost rises by 10")
	var view := arena.get_unit_view(unit.unit_id)
	assert_not_null(view)
	var slot := arena.slot_for_tile(unit.tile_index)
	assert_eq(view.position, slot.position, "the unit stands on its JSON slot")


func test_every_board_tile_has_a_map_slot() -> void:
	var seen: Dictionary = {}
	for tile in CardBoard.tile_count():
		var slot := arena.slot_for_tile(tile)
		assert_not_null(slot, "tile %d" % tile)
		seen[slot.slot_id] = true
		assert_eq(arena.screen_to_tile(arena.tile_to_screen(tile)), tile, "screen round trip for tile %d" % tile)
	assert_eq(seen.size(), 15)


func test_full_board_spends_nothing() -> void:
	arena.battle.mana = 100000.0
	for i in CardBoard.tile_count():
		assert_not_null(arena.summon())
	var mana := arena.battle.mana
	assert_null(arena.summon())
	assert_almost_eq(arena.battle.mana, mana, 0.001)
	assert_eq(arena.hud.toast.get_message(), "Board Full")


func test_tap_select_then_tap_twin_merges() -> void:
	var a := arena.battle.add_unit("vw_sporeling", 0)
	var b := arena.battle.add_unit("vw_sporeling", 4)
	arena.battle.add_unit("ac_bellringer", 2)
	arena.tap_screen(arena.tile_to_screen(0))
	assert_eq(arena.selected_tile, 0)
	assert_eq(arena.map.selected_slot, arena.slot_for_tile(0), "the map slot shows the selection")
	assert_true(arena.get_unit_view(b.unit_id).twin, "the twin glows")
	arena.tap_screen(arena.tile_to_screen(4))
	var result := arena.battle.board.unit_at(4)
	assert_eq(result.merge_rank, 2)
	assert_null(arena.battle.board.unit_at(0))
	assert_null(arena.get_unit_view(a.unit_id))
	assert_eq(arena.get_unit_view(result.unit_id).get_rank_text(), "2")


func test_drag_onto_twin_merges_and_mismatch_explains() -> void:
	arena.battle.add_unit("sf_dawn_lancer", 5)
	arena.battle.add_unit("sf_dawn_lancer", 9)
	arena.battle.add_unit("ac_bellringer", 7)
	arena.drag_screen(arena.tile_to_screen(5), arena.tile_to_screen(7))
	assert_eq(arena.hud.toast.get_message(), "Only the same unit can merge.")
	arena.drag_screen(arena.tile_to_screen(5), arena.tile_to_screen(9))
	assert_eq(arena.battle.board.unit_at(9).merge_rank, 2)
	assert_null(arena.battle.board.unit_at(5))


func test_enemies_walk_the_map_path() -> void:
	var enemy := arena.battle.spawn_enemy(1000.0, 1.0)
	var view := arena.get_enemy_view(enemy.enemy_id)
	assert_true(view.position.distance_to(arena.map.spawn_point.position) < 0.5, "starts at the portal")
	enemy.progress = arena.battle.track_length * 0.5
	arena._sync_all()
	var halfway := arena.map.enemy_path.curve.sample_baked(arena.map.get_path_length() * 0.5)
	assert_true(view.position.distance_to(halfway) < 0.5)
	enemy.progress = arena.battle.track_length
	arena._sync_all()
	assert_true(view.position.distance_to(arena.map.goal_point.position) < 0.5, "ends at the gate")


func test_hearts_waves_and_defeat() -> void:
	assert_eq(arena.hud.hearts.lives, 3)
	arena.waves.begin_now()
	for i in 3:
		arena.advance_step()
	assert_eq(arena.waves.wave, 1)
	for enemy in arena.battle.living_enemies():
		enemy.progress = arena.battle.track_length - 0.01
	arena.battle.spawn_enemy(10.0, 1.0, CardEnemy.KIND_NORMAL, arena.battle.track_length - 0.01)
	arena.battle.spawn_enemy(10.0, 1.0, CardEnemy.KIND_NORMAL, arena.battle.track_length - 0.01)
	for i in 3:
		arena.advance_step()
	arena._sync_all()
	assert_eq(arena.battle.lives, 0)
	assert_eq(arena.hud.hearts.lives, 0)
	assert_eq(arena.map.hearts, 0, "the gate's hearts on the map follow the battle")
	assert_not_null(arena.hud.find_child("ResultPanel", true, false))


func test_units_attack_enemies_on_the_road() -> void:
	arena.battle.add_unit("ig_tinkerer_pip", 7, 3)
	var enemy := arena.battle.spawn_enemy(100000.0, 0.0, CardEnemy.KIND_NORMAL, arena.battle.track_length * 0.3)
	var hp := enemy.hp
	for i in 60:
		arena.advance_step()
	assert_true(enemy.hp < hp, "the unit hit the enemy")


func test_camera_fits_the_arena_between_the_hud_bars() -> void:
	var free := arena.hud.get_free_rect()
	var arena_rect := arena.map.get_arena_rect()
	var xf := arena.map.get_global_transform_with_canvas()
	var top_left := xf * arena_rect.position
	var bottom_right := xf * arena_rect.end
	assert_true(free.grow(1.0).has_point(top_left), "%s inside %s" % [top_left, free])
	assert_true(free.grow(1.0).has_point(bottom_right), "%s inside %s" % [bottom_right, free])
	assert_false(arena.map.show_ui_zones, "placeholder UI zones are hidden under the real HUD")


func test_spec_enemies_draw_their_sheet_frame_for_their_heading() -> void:
	var world := arena.world
	var grunt := WorldEnemies.spawn(world, arena.battle, "gear_grunt", 70.0, 1.1)
	arena._sync_all()
	var view := arena.get_enemy_view(grunt.enemy_id)
	assert_not_null(view)
	assert_true(view.has_sprite())
	assert_eq(view.facing, EnemyFacing.Dir.UP, "walks up the left side from the portal")
	grunt.progress = arena.battle.track_length * 0.5
	arena._sync_all()
	assert_eq(view.facing, EnemyFacing.Dir.RIGHT, "across the top")
	grunt.progress = arena.battle.track_length * 0.9
	arena._sync_all()
	assert_eq(view.facing, EnemyFacing.Dir.DOWN, "down to the gate")
	var scrapper := WorldEnemies.spawn(world, arena.battle, "clockwork_scrapper", 70.0, 1.1)
	assert_false(arena.get_enemy_view(scrapper.enemy_id).has_sprite())


func test_enemy_attacks_play_without_costing_hearts() -> void:
	var spitter := WorldEnemies.spawn(arena.world, arena.battle, "spore_spitter", 70.0, 1.1)
	spitter.progress = arena.battle.track_length - 4.6
	for i in 30:
		arena.advance_step()
	arena._sync_all()
	assert_eq(spitter.state(), CardEnemy.State.ATTACKING)
	assert_eq(arena.battle.lives, 3)
	assert_true(arena.fx.get_child_count() > 0, "spit and pool effects")
