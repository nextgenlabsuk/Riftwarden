extends TestCase
## The card battle arena: Summon-only bottom bar, random summons, merging by
## tap and drag, hearts, waves and the result screen.

var arena: CardArena


func before_each() -> void:
	get_window().content_scale_size = Vector2i(1920, 1080)
	arena = (load("res://scenes/card_arena.tscn") as PackedScene).instantiate() as CardArena
	arena.random_seed = 42
	arena.deck = PackedStringArray(["ig_tinkerer_pip", "vw_sporeling", "ac_bellringer", "sf_censer_bearer", "sf_dawn_lancer"])
	add_child(arena)
	arena.set_process(false)
	await wait_frames(3)


func after_each() -> void:
	arena.queue_free()
	await wait_frames(1)


func test_bottom_bar_holds_only_the_summon_button() -> void:
	var bar := arena.hud.find_child("BottomBar", true, false)
	assert_eq(bar.get_child_count(), 1)
	assert_true(bar.get_child(0) is SummonButton)
	assert_eq(arena.hud.summon_button.cost, 10)


func test_summon_places_a_random_rank_one_deck_unit() -> void:
	var mana := arena.battle.mana
	var unit := arena.summon()
	assert_not_null(unit)
	assert_eq(unit.merge_rank, 1)
	assert_has(arena.deck, unit.card_id)
	assert_almost_eq(arena.battle.mana, mana - 10.0, 0.001)
	assert_eq(arena.hud.summon_button.cost, 20, "cost rises by 10")
	assert_eq(arena.battle.summon_count, 1)
	var view := arena.get_unit_view(unit.unit_id)
	assert_not_null(view, "a view appears on the tile")
	assert_true(view.position.distance_to(arena._tile_world(unit.tile_index)) < 0.01)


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
	arena.tap_tile(0)
	assert_eq(arena.selected_tile, 0)
	assert_eq(arena.merge_partner_tiles(0), PackedInt32Array([4]))
	assert_eq(arena.grid_view.get_tile_state(Vector2i(4, 0)), GridView.TileState.VALID)
	assert_eq(arena.grid_view.get_tile_state(Vector2i(2, 0)), GridView.TileState.NORMAL)
	arena.tap_tile(4)
	var result := arena.battle.board.unit_at(4)
	assert_eq(result.merge_rank, 2)
	assert_null(arena.battle.board.unit_at(0))
	assert_null(arena.get_unit_view(a.unit_id))
	assert_null(arena.get_unit_view(b.unit_id))
	assert_eq(arena.get_unit_view(result.unit_id).get_rank_text(), "2")


func test_drag_onto_twin_merges_and_mismatch_explains() -> void:
	arena.battle.add_unit("sf_dawn_lancer", 5)
	arena.battle.add_unit("sf_dawn_lancer", 9)
	arena.battle.add_unit("ac_bellringer", 7)
	await wait_frames(1)
	arena.drag_screen(arena.tile_to_screen(5), arena.tile_to_screen(7))
	assert_eq(arena.hud.toast.get_message(), "Only the same unit can merge.")
	arena.drag_screen(arena.tile_to_screen(5), arena.tile_to_screen(9))
	assert_eq(arena.battle.board.unit_at(9).merge_rank, 2)
	assert_null(arena.battle.board.unit_at(5))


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
	assert_not_null(arena.hud.find_child("ResultPanel", true, false))


func test_enemies_walk_the_island_lanes() -> void:
	var enemy := arena.battle.spawn_enemy(1000.0, 1.0)
	enemy.progress = arena.battle.track_length * 0.5
	arena._sync_all()
	var view := arena._enemy_views[enemy.enemy_id] as CardEnemyView
	var route := arena.routes[enemy.lane]
	assert_true(view.position.distance_to(route.sample(route.length * 0.5)) < 0.01)


func test_boss_tracker_counts_down() -> void:
	assert_eq(arena.waves.wave_count, 30)
	assert_eq(arena.waves.waves_until_boss(), 15)
	assert_eq(arena.waves.next_boss_name(), "Golem Chief")
	arena.waves.wave = 13
	arena.waves.phase = CardWaveRunner.Phase.BETWEEN
	assert_eq(arena.waves.waves_until_boss(), 2)
	arena.waves.wave = 15
	arena.waves.phase = CardWaveRunner.Phase.FIGHTING
	assert_eq(arena.waves.waves_until_boss(), 0)
	arena.waves.phase = CardWaveRunner.Phase.BETWEEN
	assert_eq(arena.waves.next_boss_name(), "The Great Corruptor")
	assert_true(arena.waves.is_boss_wave(30))
	assert_eq(arena.waves.plan(15).back()["enemy"], "golem_chief")
	arena._sync_all()
	var label := arena.hud.find_child("BossLabel", true, false) as Label
	assert_true(label.text.begins_with("The Great Corruptor"), label.text)
	assert_eq((arena.hud.find_child("StageLabel", true, false) as Label).text, "SHATTERED CROSSING")
