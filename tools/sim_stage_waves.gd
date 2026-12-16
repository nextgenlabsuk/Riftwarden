extends SceneTree
## Balance check: a greedy bot (summon whenever it can, merge any twins) plays
## a stage's 30 waves headless over several seeds and prints how far it gets.
## Usage: godot --headless --path . -s res://tools/sim_stage_waves.gd -- [--stage=id] [--old-roster] [--seeds=N]

const OLD_POOL := [{"enemy": "clockwork_scrapper", "weight": 3}, {"enemy": "spore_goblin", "weight": 3},
	{"enemy": "bramble_boar", "weight": 1, "from_wave": 2}, {"enemy": "void_beetle", "weight": 1, "from_wave": 3}]
const OLD_MINIBOSSES := ["steam_juggernaut", "thornback_grizzly", "shadow_fiend", "sun_breaker"]


func _initialize() -> void:
	var stage_id := "shattered_crossing"
	var old_roster := false
	var seeds := 6
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage_id = arg.trim_prefix("--stage=")
		elif arg == "--old-roster":
			old_roster = true
		elif arg.begins_with("--seeds="):
			seeds = int(arg.trim_prefix("--seeds="))
	var registry := CardRegistry.load_default()
	var world := WorldData.load_default()
	var deck := PackedStringArray(PlayerProfile.STARTER_DECK)
	var reached: Array[int] = []
	for seed_value in range(1, seeds + 1):
		var battle := CardBattle.new(registry, deck, seed_value)
		var runner := CardWaveRunner.new(battle, world, stage_id)
		if old_roster:
			runner.stage = runner.stage.duplicate()
			runner.stage["minion_pool"] = OLD_POOL
			runner.stage["miniboss_rotation"] = OLD_MINIBOSSES
			runner.stage.erase("scripted_waves")
		var lives_lost_at: Array[int] = []
		var t := 0.0
		while runner.phase != CardWaveRunner.Phase.VICTORY and runner.phase != CardWaveRunner.Phase.DEFEAT and t < 3600.0:
			var lives := battle.lives
			battle.step(CardBattle.STEP)
			runner.step(CardBattle.STEP)
			if battle.lives < lives:
				lives_lost_at.append(runner.wave)
			t += CardBattle.STEP
			if battle.mana >= battle.spawn_cost:
				battle.try_spawn()
			for unit in battle.board.all_units():
				for other in battle.board.all_units():
					if other != unit and other.card_id == unit.card_id and other.merge_rank == unit.merge_rank \
							and unit.merge_rank < CardStats.MAX_RANK and battle.board.empty_tiles().is_empty():
						battle.try_merge(other.tile_index, unit.tile_index)
						break
		reached.append(runner.wave if runner.phase == CardWaveRunner.Phase.DEFEAT else 31)
		print("seed %d: %s, hearts lost on waves %s" % [seed_value,
			"won" if runner.phase == CardWaveRunner.Phase.VICTORY else "lost on wave %d" % runner.wave, str(lives_lost_at)])
	print("%s %s: waves reached %s" % [stage_id, "old roster" if old_roster else "spec roster", str(reached)])
	quit()
