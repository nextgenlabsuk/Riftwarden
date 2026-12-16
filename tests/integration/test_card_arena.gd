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



func test_units_get_their_figure_and_rank_badge() -> void:
	var unit := arena.battle.add_unit("ig_clockwork_sentinel", 3, 7)
	await wait_frames(1)
	var view := arena.get_unit_view(unit.unit_id)
	assert_eq(view.rig.figure, "sentinel")
	assert_true(view.rig.has_part("prop"), "the halberd is a posable part")
	assert_eq(view.get_badge().rank, 7)
	assert_eq(view.get_rank_text(), "7")


func test_attack_releases_the_unit_effect() -> void:
	var unit := arena.battle.add_unit("vw_sporeling", 2)
	var enemy := arena.battle.spawn_enemy(100000.0, 0.0)
	enemy.progress = 4.0
	arena._sync_all()
	await wait_frames(1)
	var view := arena.get_unit_view(unit.unit_id)
	view._process(1.0)  # past the summon pop
	arena.battle.basic_attack(unit, enemy)
	assert_eq(view.anim.releases, 0, "the pose winds up before the release")
	for i in 4:
		view._process(0.05)
	assert_eq(view.anim.releases, 1)
	assert_true(arena.vfx.count("puffball") >= 1, "Sporeling lobs a puffball")


func test_seraph_keeps_a_channel_beam_while_attacking() -> void:
	var unit := arena.battle.add_unit("sf_dawnbringer_seraph", 7)
	var enemy := arena.battle.spawn_enemy(100000.0, 0.0)
	enemy.progress = 6.0
	arena._sync_all()
	await wait_frames(1)
	var view := arena.get_unit_view(unit.unit_id)
	view._process(1.0)
	arena.battle.basic_attack(unit, enemy)
	view._process(0.02)
	arena._sync_all()
	assert_true(arena.vfx.has_channel(unit.unit_id), "beam is on")
	view._process(UnitAnimState.CHANNEL_HOLD + 0.05)
	arena._sync_all()
	assert_false(arena.vfx.has_channel(unit.unit_id), "beam stops when attacks stop")


func test_twins_glow_on_tap_and_on_drag() -> void:
	var a := arena.battle.add_unit("vw_sporeling", 0)
	var b := arena.battle.add_unit("vw_sporeling", 4)
	var other := arena.battle.add_unit("ac_bellringer", 2)
	await wait_frames(1)
	arena.tap_tile(0)
	assert_true(arena.get_unit_view(b.unit_id).is_twin_highlighted())
	assert_false(arena.get_unit_view(other.unit_id).is_twin_highlighted())
	arena.tap_tile(0)
	assert_false(arena.get_unit_view(b.unit_id).is_twin_highlighted())
	arena.begin_drag_screen(arena.tile_to_screen(4))
	assert_true(arena.get_unit_view(a.unit_id).is_twin_highlighted(), "held unit lights its twin")
	arena.drag_screen(arena.tile_to_screen(4), arena.tile_to_screen(0))
	assert_eq(arena.drag_tile, -1)


func test_merge_plays_the_golden_burst() -> void:
	arena.battle.add_unit("sf_dawn_lancer", 5)
	arena.battle.add_unit("sf_dawn_lancer", 9)
	await wait_frames(1)
	var result := arena.merge(5, 9)
	assert_eq(arena.vfx.count("merge_burst"), 1)
	var rising := arena.vfx.find_child("MergeRank", true, false) as RankBadge
	assert_not_null(rising, "the new rank number rises from the tile")
	assert_eq(rising.rank, result.merge_rank)
	assert_true(Sfx.service().has_event(&"merge_burst"), "merge burst has a sound")


func test_portrait_hud_frames_the_island() -> void:
	get_window().content_scale_size = MainMenu.BATTLE_SCALE_SIZE
	await wait_frames(3)
	var view := arena.hud.get_viewport().get_visible_rect().size
	var free := arena.hud.get_free_rect()
	var banner := arena.hud.find_child("WaveBanner", true, false) as Control
	var mana := arena.hud.find_child("ManaPill", true, false) as Control
	assert_true(free.position.y >= banner.get_global_rect().end.y - 1.0, "the island starts below the wave banner")
	assert_true(free.end.y <= mana.get_global_rect().position.y + 1.0, "and ends above the Mana pill")
	var summon := arena.hud.summon_button.get_global_rect()
	assert_almost_eq(summon.get_center().x, view.x * 0.5, 2.0, "Summon sits in the middle")
	assert_true(summon.end.y > view.y - 40.0, "at the bottom of the screen")
	# The whole board is on screen inside the free area.
	for tile in [0, 4, 10, 14]:
		var at := arena.tile_to_screen(tile)
		assert_true(free.grow(2.0).has_point(at), "tile %d at %s" % [tile, at])


func test_wave_banner_and_battle_controls() -> void:
	arena._sync_all()
	assert_eq((arena.hud.find_child("WaveLabel", true, false) as Label).text, "WAVE 0 / 30")
	assert_true((arena.hud.find_child("BossLabel", true, false) as Label).text.begins_with("Golem Chief"))
	assert_eq((arena.hud.find_child("ManaLabel", true, false) as Label).text, "MANA: %d" % floori(arena.battle.mana))
	assert_eq((arena.hud.find_child("LivesLabel", true, false) as Label).text, "3/3")
	assert_not_null(arena.hud.find_child("SpeedToggle", true, false))
	assert_not_null(arena.hud.find_child("Pause", true, false))
	assert_false((arena.hud.find_child("UnitPanel", true, false) as Control).visible, "unit details hide until a unit is tapped")


func test_island_has_one_path_from_portal_to_gate() -> void:
	assert_true(arena.battlefield_view is SkyIsleView)
	assert_true(arena.grid_view is CardBoardView)
	assert_eq(arena.routes.size(), 1)
	var island := arena.battlefield_view as SkyIsleView
	var route := arena.routes[0]
	assert_true(route.sample(0.0).distance_to(island.portal.position) < 0.5, "enemies start at the portal")
	assert_true(route.sample(route.length).distance_to(island.gate.position) < 1.5, "and end at the gate")
	assert_true(island.portal.position.x > 0.0 and island.gate.position.x < 0.0, "portal right, gate left")
	# The path runs behind the board, never across it.
	var board_back := arena._tile_world(0).z - arena.layout.tile_size
	var d := 0.0
	while d < route.length:
		assert_true(route.sample(d).z < board_back, "path point %s is behind the board" % route.sample(d))
		d += 1.0


func test_enemies_get_a_figure_for_their_kind() -> void:
	assert_eq(CardEnemyView.figure_family("spore_goblin", "normal"), "goblin")
	assert_eq(CardEnemyView.figure_family("void_beetle", "saboteur"), "beetle")
	assert_eq(CardEnemyView.figure_family("bramble_boar", "elite"), "boar")
	assert_eq(CardEnemyView.figure_family("golem_chief", "boss"), "construct")
	assert_eq(CardEnemyView.figure_family("gloom_weaver", "boss"), "weaver")
	assert_eq(CardEnemyView.figure_family("great_corruptor", "boss"), "shade")


func test_summon_button_pulses_only_when_a_summon_is_possible() -> void:
	var button := arena.hud.summon_button
	arena._sync_all()
	assert_true(button.available)
	assert_true(button.is_pulsing(), "breathing pulse while Mana covers the cost")
	assert_true((button.find_child("SummonSparks", true, false) as CPUParticles2D).emitting)
	arena.battle.mana = 0.0
	arena._sync_all()
	assert_false(button.available)
	assert_false(button.is_pulsing(), "still when it can't summon")
	assert_eq(button.scale, Vector2.ONE)
	assert_false((button.find_child("SummonSparks", true, false) as CPUParticles2D).emitting)
	assert_false(button.disabled, "still pressable, so the arena can say why")
	button.button_down.emit()
	await wait_frames(10)
	assert_true(button.press_depth > 0.5, "the face pushes in")
	button.button_up.emit()


func test_missing_skins_fall_back_to_drawn_styles() -> void:
	var fallback := CardArenaHud.pill_style()
	assert_false(ArenaSkin.has("not_a_real_skin"))
	assert_true(ArenaSkin.style("not_a_real_skin", fallback) == fallback)
	assert_null(ArenaSkin.texture("not_a_real_skin"))
	for skin: String in ArenaSkin.FILES:
		var style := ArenaSkin.style(skin, fallback)
		assert_true(style == fallback or style is StyleBoxTexture, skin)


func test_units_have_the_cartoon_look() -> void:
	var unit := arena.battle.add_unit("ac_hex_scribe", 6)
	await wait_frames(1)
	var rig := arena.get_unit_view(unit.unit_id).rig
	var head := rig.find_child("Head", true, false) as Node3D
	assert_almost_eq(head.scale.x, UnitRig.HEAD_SCALE, 0.001, "chibi head")
	var outlined := 0
	for node in rig.find_children("*", "MeshInstance3D", true, false):
		var material := (node as MeshInstance3D).material_override as StandardMaterial3D
		if material != null and material.next_pass == UnitRig.outline_material():
			outlined += 1
			assert_eq(material.diffuse_mode, BaseMaterial3D.DIFFUSE_TOON)
	assert_true(outlined >= 5, "solid parts are toon shaded and outlined (%d)" % outlined)


func test_thrown_balls_bounce_before_they_vanish() -> void:
	var vfx := arena.vfx
	var before := vfx.get_child_count()
	vfx.attack("puffball", Vector3(0, 1.5, 4), Vector3(0, 0.8, -2), Color.GREEN)
	assert_eq(vfx.get_child_count(), before + 1, "the ball is in flight")
	var ball := vfx.get_child(vfx.get_child_count() - 1) as Node3D
	var peak := 0.0
	for i in 20:
		await wait_frames(1)
		if is_instance_valid(ball):
			peak = maxf(peak, ball.position.y)
	assert_true(peak > 1.6, "it arcs above the throw height (peak %.2f)" % peak)
	await get_tree().create_timer(0.6).timeout
	assert_true(is_instance_valid(ball), "still bouncing after the hit")
	await get_tree().create_timer(1.0).timeout
	assert_false(is_instance_valid(ball), "then it is gone")


func test_painted_units_show_directional_sprites() -> void:
	var painted := arena.battle.add_unit("ig_tinkerer_pip", 7)
	var plain := arena.battle.add_unit("sf_dawn_lancer", 8)
	await wait_frames(2)
	var view := arena.get_unit_view(painted.unit_id)
	assert_not_null(view.sprite, "painted art is used")
	assert_false(view.rig.visible, "the procedural figure is hidden")
	assert_eq(view.sprite.view, "down", "faces the camera at rest")
	assert_null(arena.get_unit_view(plain.unit_id).sprite, "units without art keep their figure")
	assert_true(arena.get_unit_view(plain.unit_id).rig.visible)
	while view.anim.state == UnitAnimState.State.SPAWN:
		await wait_frames(1)
	# Attack something behind the unit (up the board): it turns to its back view.
	assert_has(await _views_while_attacking(view, Vector3(0, 1, -6)), "up")
	assert_has(await _views_while_attacking(view, Vector3(6, 1, 0)), "right")
	assert_has(await _views_while_attacking(view, Vector3(-6, 1, 0)), "left")


func _views_while_attacking(view: CardUnitView, offset: Vector3) -> Array[String]:
	var seen: Array[String] = []
	view.play_attack(view.global_position + offset)
	for i in 30:
		await wait_frames(1)
		if not seen.has(view.sprite.view):
			seen.append(view.sprite.view)
	return seen


func test_every_stage_has_its_own_bright_look() -> void:
	var world := WorldData.load_default()
	var seen: Dictionary = {}
	for stage: Dictionary in world.stages:
		var id := str(stage.get("id", ""))
		assert_has(StageLook.ids(), id, "stage %s has a look" % id)
		var look := StageLook.for_stage(id)
		var key := (look["grass"] as Color).to_html() + (look["accent"] as Color).to_html()
		assert_false(seen.has(key), "%s looks different from earlier stages" % id)
		seen[key] = true
	assert_eq(StageLook.for_stage("no_such_stage"), StageLook.for_stage(StageLook.DEFAULT_ID))


func test_stage_scenery_has_streams_bridges_and_props_off_the_path() -> void:
	var island := arena.battlefield_view as SkyIsleView
	var prop_kinds := ["StageCrystals", "GearTower", "Mushroom", "Obelisk", "SunPillar"]
	for id in StageLook.ids():
		island.apply_look(StageLook.for_stage(id))
		island.build(arena.layout, arena.geometry)
		await wait_frames(1)
		var counts: Dictionary = {}
		var props := 0
		for child in island.get_children():
			var kind := str(child.get_meta("kind", child.name))
			counts[kind] = int(counts.get(kind, 0)) + 1
			if prop_kinds.has(kind):
				props += 1
				var p := (child as Node3D).position
				var route := arena.routes[0]
				var d := 0.0
				while d < route.length:
					assert_true(route.sample(d).distance_to(Vector3(p.x, 0, p.z)) > 1.5, "%s %s stands clear of the path" % [id, kind])
					d += 0.5
		assert_eq(int(counts.get("Bridge", 0)), 2, "%s: a bridge where each stream crosses the path" % id)
		assert_true(int(counts.get("StreamFalls", 0)) == 2 and int(counts.get("Lamp", 0)) == 4 and counts.has("Banner"), "%s has two streams, four lamps and banners" % id)
		assert_true(props >= 3, "%s has its landmark props" % id)
	assert_true(island.portal.position.distance_to(arena.routes[0].sample(0.0)) < 0.5, "the portal is still found after a rebuild")
