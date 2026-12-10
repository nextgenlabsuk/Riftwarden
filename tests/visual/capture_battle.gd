extends SceneTree
## Renders the battle scene with a few Wardens deployed and saves a PNG.
## Run through tools/screenshot.sh, which sets the window resolution.
## Usage: godot --path . --resolution WxH -s res://tests/visual/capture_battle.gd -- --out=<file.png> [--combat]
## --combat fast-forwards 25 seconds into wave 1 to show enemies under fire.


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/battle.png"
	var combat := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--combat":
			combat = true
	var battle := (load("res://scenes/battle.tscn") as PackedScene).instantiate() as BattleController
	root.add_child(battle)
	for i in 5:
		await process_frame
	battle.state.economy.add(999)
	var placements := [[&"pyra", Vector2i(0, 0)], [&"glacien", Vector2i(1, 1)], [&"volt", Vector2i(2, 2)],
		[&"thorn", Vector2i(3, 0)], [&"solara", Vector2i(4, 1)], [&"pyra", Vector2i(4, 2)]]
	for p in placements:
		battle.state.try_place(p[0], p[1])
	if combat:
		battle.set_process(false)
		battle.simulation.waves.begin_now()
		for i in 30 * 25:
			battle.simulation.step()
			battle.combat_presenter.sync_tick()
		battle.combat_presenter.interpolate(1.0)
		battle.hud.refresh_waves()
		await process_frame
		battle.simulation.step()
		battle.combat_presenter.sync_tick()
		battle.combat_presenter.interpolate(1.0)
	else:
		battle.flow.tap_cell(Vector2i(1, 1))
		battle.select_card(&"volt")
	for i in 40:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out))
	print("Saved %s (%dx%d), visible rect %s" % [out, image.get_width(), image.get_height(), root.get_visible_rect().size])
	quit(0)
