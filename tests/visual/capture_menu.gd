extends SceneTree
## Renders the portrait menu and saves a PNG.
## Usage: godot --path . --resolution 1080x1920 -s res://tests/visual/capture_menu.gd --
##   --out=<file.png> [--tab=N] [--inspect=<card_id>] [--rank=N] [--filter=<faction>] [--swap=<card_id>]


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/menu.png"
	var tab := 0
	var inspect := ""
	var rank := 1
	var filter := "All"
	var swap := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tab="):
			tab = int(arg.trim_prefix("--tab="))
		elif arg.begins_with("--inspect="):
			inspect = arg.trim_prefix("--inspect=")
		elif arg.begins_with("--rank="):
			rank = int(arg.trim_prefix("--rank="))
		elif arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
		elif arg.begins_with("--swap="):
			swap = arg.trim_prefix("--swap=")
	var registry := CardRegistry.load_default()
	var profile := PlayerProfile.create_new(registry)
	# Sample progress so bars and claim buttons show their states.
	profile.trophies = 260
	profile.add_card("vw_mycelium_sage")
	profile.add_card("ig_aether_dreadnought")
	profile.add_card("sf_dawn_lancer", 2)
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.registry = registry
	menu.profile = profile
	menu.autosave = false
	root.add_child(menu)
	await process_frame
	menu.quests.record("crater_detonated", 10)
	menu.quests.record("unit_summoned", 23)
	menu.quests.record("unit_merged", 61)
	menu.quests.record("star_line_merge", 4)
	menu.deck_filter = filter
	menu.swap_card = swap
	menu.show_tab(tab, false)
	if not inspect.is_empty():
		var inspector := menu.inspect(inspect)
		inspector.set_rank(rank)
	for i in 30:
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out)
	quit()
