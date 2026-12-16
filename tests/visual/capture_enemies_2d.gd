extends SceneTree
## Renders the Stage 1 spec enemies on the 2D arena road: every type, walking
## each leg (so their 8-way facing shows), a Spore-Spitter shooting at the
## gate, a stunned Gear Grunt and a Bell-Wraith pulse.
## Usage: godot --path . --resolution 720x1280 -s res://tests/visual/capture_enemies_2d.gd -- --out=<file.png>


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/enemies_2d.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	root.content_scale_size = MainMenu.BATTLE_SCALE_SIZE
	var arena := (load("res://scenes/card_arena_2d.tscn") as PackedScene).instantiate() as CardArena2D
	arena.random_seed = 3
	arena.stage_id = "shattered_crossing"
	arena.deck = PackedStringArray(PlayerProfile.STARTER_DECK)
	root.add_child(arena)
	arena.set_process(false)
	for i in 3:
		await process_frame
	arena.waves.wave = 5
	arena.waves.phase = CardWaveRunner.Phase.FIGHTING
	var length := arena.battle.track_length
	var placed := [
		["rift_creeper", 1.0], ["rift_creeper", 1.6], ["rift_creeper", 2.2],
		["gear_grunt", 4.0], ["bell_wraith", 5.6], ["rust_juggernaut", 7.0],
		["gear_grunt", 9.5], ["spore_spitter", 11.5], ["gear_grunt", 14.0],
		["spore_spitter", length - 4.6], ["gear_grunt", length - 0.9],
	]
	var enemies: Array[CardEnemy] = []
	for entry: Array in placed:
		var enemy := WorldEnemies.spawn(arena.world, arena.battle, str(entry[0]), 70.0 * 30.0, 1.1)
		enemy.progress = float(entry[1])
		enemies.append(enemy)
	for enemy in enemies:
		if enemy.type_id != "spore_spitter":
			enemy.base_speed = 0.0
	enemies[8].hp *= 0.45
	arena.battle.stun(enemies[8], 5.0)
	enemies[6].hp *= 0.7
	arena.battle.mana = 200.0
	for i in 4:
		arena.summon()
	for i in 6:
		arena.advance_step()
	arena._sync_all()
	arena.battle.bell_pulse(enemies[4])
	for i in 8:
		await process_frame
	arena._sync_all()
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out)
	quit()
