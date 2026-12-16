extends TestCase
## Stage 1 spec enemies on the 2D arena: sheet frames for their heading, and
## attacks that play without costing hearts.

var arena: CardArena2D


func before_each() -> void:
	get_window().content_scale_size = MainMenu.BATTLE_SCALE_SIZE
	arena = (load(CardArena2D.SCENE_PATH) as PackedScene).instantiate() as CardArena2D
	arena.random_seed = 42
	arena.stage_id = "shattered_crossing"
	arena.deck = PackedStringArray(["ig_tinkerer_pip", "vw_sporeling", "ac_bellringer", "sf_censer_bearer", "sf_dawn_lancer"])
	add_child(arena)
	arena.set_process(false)
	await wait_frames(3)


func after_each() -> void:
	arena.queue_free()
	await wait_frames(1)


func test_spec_enemies_draw_their_sheet_frame_for_their_heading() -> void:
	var grunt := WorldEnemies.spawn(arena.world, arena.battle, "gear_grunt", 70.0, 1.1)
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
	var scrapper := WorldEnemies.spawn(arena.world, arena.battle, "clockwork_scrapper", 70.0, 1.1)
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
