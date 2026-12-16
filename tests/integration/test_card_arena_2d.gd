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


func test_units_with_painted_art_stand_as_full_body_sprites() -> void:
	var pip := arena.battle.add_unit("ig_tinkerer_pip", 0)
	var lancer := arena.battle.add_unit("sf_dawn_lancer", 1)
	await wait_frames(1)
	var pip_view := arena.get_unit_view(pip.unit_id)
	assert_true(pip_view.is_full_body(), "Pip stands as his painted sprite")
	assert_false(arena.get_unit_view(lancer.unit_id).is_full_body(), "units without painted art keep the portrait")
	assert_true(arena.unit_layer.y_sort_enabled, "front rows draw over the row behind")
	assert_eq(pip_view.direction, "down", "idle units face the camera")
	pip_view.play_attack(pip_view.global_position + Vector2(-100, 0))
	assert_eq(pip_view.direction, "left", "turns to face a target on the left")
	pip_view.play_attack(pip_view.global_position + Vector2(80, -80))
	assert_eq(pip_view.direction, "up_right", "eight directions, not a mirror")
	pip_view._process(UnitView2D.FACE_HOLD + 0.1)
	assert_eq(pip_view.direction, "down", "turns back after a moment")


func test_top_bar_is_one_row_that_never_overlaps() -> void:
	arena._sync_all()
	await wait_frames(2)
	var lives := (arena.hud.find_child("LivesPanel", true, false) as Control).get_global_rect()
	var banner := (arena.hud.find_child("WaveBanner", true, false) as Control).get_global_rect()
	var controls := (arena.hud.find_child("BattleControls", true, false) as Control).get_global_rect()
	assert_true(lives.position.x < banner.position.x and banner.end.x < controls.position.x, "hearts | banner | speed and pause")
	assert_false(lives.intersects(banner) or banner.intersects(controls), "no overlap")
	var title := (arena.hud.find_child("WaveLabel", true, false) as Label).text
	assert_eq(title, "WAVE 0 / 30")
	assert_eq((arena.hud.find_child("StageLabel", true, false) as Label).text, "SHATTERED CROSSING")


func test_speed_toggle_and_pause() -> void:
	assert_eq(arena.speed, 1.0)
	arena.toggle_speed()
	assert_eq(arena.speed, 2.0)
	assert_eq(arena.hud.get_speed_text(), "2x")
	arena.toggle_speed()
	assert_eq(arena.hud.get_speed_text(), "1x")
	arena.set_process(true)
	arena.set_paused(true)
	assert_true(arena.hud.is_paused_shown(), "the pause panel opens")
	var countdown := arena.waves.countdown
	await wait_frames(5)
	assert_eq(arena.waves.countdown, countdown, "nothing moves while paused")
	assert_not_null(arena.hud.find_child("LeaveBattle", true, false), "Leave battle lives in the pause panel")
	arena.set_paused(false)
	assert_false(arena.hud.is_paused_shown())
	await wait_frames(5)
	assert_true(arena.waves.countdown < countdown, "runs again after Resume")
	arena.set_process(false)


func test_unit_card_sits_under_the_top_bar_and_closes() -> void:
	arena.battle.add_unit("ig_tinkerer_pip", 7)
	arena.tap_tile(7)
	await wait_frames(2)
	var card := arena.hud.get_unit_card()
	assert_true(card.visible, "tapping a unit opens its card")
	var rect := card.get_global_rect()
	for part in ["LivesPanel", "WaveBanner", "TimerPill", "BattleControls"]:
		var other := (arena.hud.find_child(part, true, false) as Control).get_global_rect()
		assert_false(rect.intersects(other), "the card stays clear of %s" % part)
	arena.hud.show_toast("Wave 3")
	await wait_frames(1)
	assert_false(arena.hud.toast.get_global_rect().intersects(rect), "the wave message moves beside the card")
	arena.tap_tile(3)
	assert_false(card.visible, "an empty tile closes it")
	arena.tap_tile(7)
	assert_true(card.visible)
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	arena._unhandled_input(escape)
	assert_false(card.visible, "Escape closes it")
	assert_false(arena.paused, "and does not pause while a card was open")
	arena.tap_screen(Vector2(360, 300))
	assert_false(card.visible, "a tap on the scenery keeps it closed")


func test_captions_never_stack_on_each_other() -> void:
	var at := Vector2(300, 600)
	for i in 3:
		arena.fx.float_text(at, "Thorn Lunge", Color.WHITE)
	assert_eq(arena.fx.live_captions().size(), 1, "the same caption over the same spot shows once")
	for words in ["Miss", "Crit!", "Haste!"]:
		arena.fx.float_text(at, words, Color.WHITE)
	var captions := arena.fx.live_captions()
	assert_eq(captions.size(), 2, "at most two in one spot, the rest dropped")
	for i in captions.size():
		for j in range(i + 1, captions.size()):
			assert_true(absf(captions[i].position.y - captions[j].position.y) >= 24.0, "stacked apart, not on top")


func test_approach_scenery_and_enemy_preview() -> void:
	assert_not_null(arena.approach.texture, "the painted crossing is loaded")
	var frame := arena.map.get_arena_rect().grow(arena.map.border_width)
	assert_almost_eq(arena.approach.origin.y + arena.approach.drawn_size().y, frame.position.y, 0.5, "sits on the track's frame")
	assert_true(arena.approach.path_point(1.0).distance_to(Vector2(arena.approach.path_point(1.0).x, frame.position.y)) < 2.0,
		"the path reaches the top of the track")
	# Countdown: the first enemy of wave 1 waits at the gate once it is near.
	arena.waves.countdown = 3.0
	arena._sync_all()
	assert_true(arena.approach.preview_count() >= 1, "upcoming enemies show on the path")
	var upcoming := arena.waves.upcoming(3)
	assert_eq(str(upcoming[0]["enemy"]), str(arena.waves.plan(1)[0]["enemy"]), "the preview is the next wave's plan")
	assert_almost_eq(float(upcoming[0]["eta"]), 3.0, 0.001)
	assert_true(float(upcoming[1]["eta"]) > 3.0, "later enemies come later")
