extends SceneTree
## Renders the 2D card battle (ArenaMap) mid-fight and saves a PNG.
## Usage: godot --path . --resolution WxH -s res://tests/visual/capture_arena_2d.gd -- --out=<file.png> [--wave=N] [--stage=id] [--landscape]
##     [--fight=STEPS] (30 a second of fighting before the shot; fewer catches
##     the wave still spawning, with its next enemies on the approach path)


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/arena_2d.png"
	var target_wave := 9
	var stage_id := ""
	var landscape := false
	var select := true
	var fight_steps := 30 * 9
	var after := 20
	var deck_arg := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--wave="):
			target_wave = int(arg.trim_prefix("--wave="))
		elif arg.begins_with("--stage="):
			stage_id = arg.trim_prefix("--stage=")
		elif arg.begins_with("--deck="):
			deck_arg = arg.trim_prefix("--deck=")
		elif arg.begins_with("--fight="):
			fight_steps = int(arg.trim_prefix("--fight="))
		elif arg == "--no-select":
			select = false
		elif arg == "--landscape":
			landscape = true
	root.content_scale_size = Vector2i(1920, 1080) if landscape else MainMenu.BATTLE_SCALE_SIZE
	var arena := (load("res://scenes/card_arena_2d.tscn") as PackedScene).instantiate() as CardArena2D
	arena.random_seed = 7
	arena.stage_id = stage_id
	arena.deck = PackedStringArray(["ig_aether_dreadnought", "vw_sporeling", "ac_hex_scribe", "sf_dawnbringer_seraph", "ig_coil_weaver"])
	if not deck_arg.is_empty():
		arena.deck = PackedStringArray(deck_arg.split(","))
	root.add_child(arena)
	arena.set_process(false)
	for i in 3:
		await process_frame
	arena.battle.mana = 2000.0
	for i in 11:
		arena.summon()
	# Merge the first matching pair a few times to show higher ranks.
	for round_index in 3:
		for unit in arena.battle.board.all_units():
			var partners := arena.merge_partner_tiles(unit.tile_index)
			if not partners.is_empty():
				arena.merge(unit.tile_index, partners[0])
				break
	arena.battle.mana = 180.0
	while arena.waves.wave < target_wave and not arena.battle.is_over():
		arena.waves.begin_now()
		arena.advance_step()
		if arena.waves.wave < target_wave and (arena.waves.phase == CardWaveRunner.Phase.FIGHTING or arena.waves.phase == CardWaveRunner.Phase.SPAWNING):
			for enemy in arena.battle.living_enemies():
				enemy.hp = 0.0
				enemy.alive = false
	# Tougher enemies so the shot shows them on the lanes.
	arena.battle.enemy_spawned.connect(func(e: CardEnemy) -> void:
		e.max_hp *= 12.0
		e.hp = e.max_hp)
	var kills := [0]
	var leaks := [0]
	arena.battle.enemy_killed.connect(func(_e: CardEnemy, _k: CardUnit) -> void: kills[0] += 1)
	arena.battle.enemy_leaked.connect(func(_e: CardEnemy) -> void: leaks[0] += 1)
	for i in fight_steps:
		arena.advance_step()
	if arena.waves.is_boss_wave(target_wave):
		# Play on until the boss is on the track and has used its mechanic.
		var steps := 0
		while steps < 30 * 40 and not arena.battle.living_enemies().any(func(e: CardEnemy) -> bool: return e.is_boss()):
			arena.advance_step()
			steps += 1
		for i in 30 * 6:
			arena.advance_step()
			arena.battle.lives = maxi(arena.battle.lives, 1)
	print("phase ", arena.waves.phase, " kills ", kills[0], " leaks ", leaks[0], " lives ", arena.battle.lives)
	arena.battle.lives = maxi(arena.battle.lives, 2)
	var selected := arena.battle.board.all_units()[0]
	if select:
		arena.tap_tile(selected.tile_index)
	else:
		arena.selected_tile = -1
	arena._sync_all()
	for i in after:
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out, " wave ", arena.waves.wave, " units ", arena.battle.board.all_units().size(), " enemies ", arena.battle.living_enemies().size())
	quit()
