extends SceneTree
## Renders the card arena with chosen units mid-fight, to check the unit
## figures, rank badges, idle loops and attack VFX.
## Usage: godot --path . --resolution WxH -s res://tests/visual/capture_units.gd -- --out=<file.png> [--set=a|b|merge|badges]

const SET_A: PackedStringArray = [
	"ig_tinkerer_pip", "ig_bellows_brute", "ig_coil_weaver", "ig_clockwork_sentinel", "ig_aether_dreadnought",
	"vw_sporeling", "vw_bramble_hound", "vw_mycelium_sage", "vw_thornback_pangolin", "vw_sylvan_archdruid",
	"sf_dawn_lancer", "sf_dawnbringer_seraph", "sf_censer_bearer", "sf_aegis_warden", "sf_solar_cartographer",
]
const SET_B: PackedStringArray = [
	"ac_bellringer", "ac_hex_scribe", "ac_hollow_cantor", "ac_rift_shepherd", "ac_vespers_sovereign",
	"sf_dawnbringer_seraph", "ig_bellows_brute", "vw_sporeling", "sf_dawn_lancer", "ig_coil_weaver",
	"ig_clockwork_sentinel", "vw_bramble_hound", "ig_aether_dreadnought", "ig_tinkerer_pip", "ac_vespers_sovereign",
]


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/units.png"
	var which := "a"
	var frames := 40
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--set="):
			which = arg.trim_prefix("--set=")
		elif arg.begins_with("--frames="):
			frames = int(arg.trim_prefix("--frames="))
	root.content_scale_size = Vector2i(1920, 1080)
	var arena := (load("res://scenes/card_arena.tscn") as PackedScene).instantiate() as CardArena
	arena.random_seed = 11
	var ids := SET_B if which == "b" else SET_A
	arena.deck = PackedStringArray(ids.slice(0, 5))
	root.add_child(arena)
	arena.set_process(false)
	for i in 3:
		await process_frame
	match which:
		"merge":
			arena.battle.add_unit("vw_sporeling", 6, 2)
			arena.battle.add_unit("vw_sporeling", 8, 2)
			arena.battle.add_unit("vw_sporeling", 12, 2)
			arena.battle.add_unit("ig_bellows_brute", 1, 3)
			arena.battle.add_unit("ac_bellringer", 3, 1)
			arena.battle.add_unit("sf_aegis_warden", 10, 4)
			arena.battle.add_unit("ac_hex_scribe", 13, 1)
			for i in 30:
				await process_frame
			arena.tap_tile(6)
			for i in 10:
				await process_frame
			if OS.get_cmdline_user_args().has("--burst"):
				arena.merge(8, 12)
				for i in 2:
					await process_frame
			_save(out, arena)
			return
		"badges":
			for tile in 7:
				arena.battle.add_unit(SET_A[tile], tile, tile + 1)
			for tile in range(7, 14):
				arena.battle.add_unit(SET_B[tile - 7], tile, tile - 6)
		_:
			for tile in ids.size():
				arena.battle.add_unit(ids[tile], tile, 1 + (tile * 3) % 7)
	arena.battle.enemy_spawned.connect(func(e: CardEnemy) -> void:
		e.max_hp *= 400.0
		e.hp = e.max_hp)
	arena.waves.begin_now()
	for i in 30 * 5:
		arena.advance_step()
	# Animate in real frames so poses and effects play out.
	arena.set_process(true)
	for i in frames:
		await process_frame
	_save(out, arena)


func _save(out: String, arena: CardArena) -> void:
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out, " units ", arena.battle.board.all_units().size(), " enemies ", arena.battle.living_enemies().size(), " fx ", arena.vfx.played)
	quit()
