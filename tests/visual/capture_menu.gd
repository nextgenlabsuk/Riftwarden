extends SceneTree
## Renders the portrait menu and saves a PNG.
## Usage: godot --path . --resolution 1080x1920 -s res://tests/visual/capture_menu.gd --
##   --out=<file.png> [--tab=N] [--inspect=<card_id>] [--rank=N] [--filter=<faction>] [--swap=<card_id>]
##   [--scope=<faction>] [--reveal=<chest type>] [--scroll=<px>] [--settings] [--quests]
##   [--mockup]   a new player with Luke's Home mockup squad (Pip, Brute, Hound,
##                Sporeling, Hex Scribe), 0 trophies, 955 gold, 90 gems
##   [--tap=<slot>]  tap squad unit <slot> (0..4) on Home, opening its card


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/menu.png"
	var tab := 0
	var inspect := ""
	var rank := 1
	var filter := "All"
	var swap := ""
	var scope := ""
	var reveal := ""
	var scroll := -1
	var settings := false
	var mockup := false
	var tap := -1
	var show_quests := false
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
		elif arg.begins_with("--scope="):
			scope = arg.trim_prefix("--scope=")
		elif arg.begins_with("--reveal="):
			reveal = arg.trim_prefix("--reveal=")
		elif arg == "--settings":
			settings = true
		elif arg == "--mockup":
			mockup = true
		elif arg.begins_with("--tap="):
			tap = int(arg.trim_prefix("--tap="))
		elif arg == "--quests":
			show_quests = true
		elif arg.begins_with("--scroll="):
			scroll = int(arg.trim_prefix("--scroll="))
	var registry := CardRegistry.load_default()
	var profile := PlayerProfile.create_new(registry)
	# Sample progress so bars and claim buttons show their states.
	profile.trophies = 260
	profile.add_card("vw_mycelium_sage")
	profile.add_card("ig_aether_dreadnought")
	profile.add_card("sf_dawn_lancer", 2)
	profile.add_card("vw_sporeling", 12)
	profile.levels["vw_sporeling"] = 4
	profile.add_card("ac_bellringer", 3)
	profile.levels["ac_bellringer"] = 3
	profile.levels["ig_tinkerer_pip"] = 2
	profile.add_card("ig_tinkerer_pip", 4)
	profile.add_card("sf_censer_bearer", 9)
	profile.gold = 2400
	profile.xp = 260
	profile.gems = 240
	profile.road_claimed = PackedStringArray(["road_25", "road_50"])
	var now := 1765800000.0
	profile.grant_chest(ChestSystem.GOLD)
	profile.grant_chest(ChestSystem.BRONZE)
	profile.grant_chest("faction_sunforged")
	profile.chests[0]["unlock_at"] = now + 5400.0
	profile.chests[1]["unlock_at"] = now - 10.0
	if mockup:
		profile = PlayerProfile.create_new(registry)
		for id in ["ig_tinkerer_pip", "ig_bellows_brute", "vw_bramble_hound", "vw_sporeling", "ac_hex_scribe"]:
			profile.add_card(id)
		profile.deck = PackedStringArray(["ig_tinkerer_pip", "ig_bellows_brute", "vw_bramble_hound", "vw_sporeling", "ac_hex_scribe"])
		profile.gold = 955
		profile.gems = 90
		profile.xp = 32
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.registry = registry
	menu.profile = profile
	menu.autosave = false
	menu.clock = func() -> float: return now
	menu.board_scope = scope
	root.add_child(menu)
	await process_frame
	menu.quests.record("crater_detonated", 10)
	menu.quests.record("unit_summoned", 23)
	menu.quests.record("unit_merged", 61)
	menu.quests.record("star_line_merge", 4)
	menu.deck_filter = filter
	menu.swap_card = swap
	menu.show_tab(tab, false)
	if not reveal.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var chests := ChestSystem.new(registry, profile)
		menu.show_chest_reveal(reveal, chests.roll(reveal, rng))
	if scroll >= 0:
		await process_frame
		await process_frame
		(menu._pages[tab].get_node("Scroll") as ScrollContainer).scroll_vertical = scroll
	if tap >= 0:
		await process_frame
		menu._courtyard.member_at(tap).jump()
		menu.inspect(menu._courtyard.member_at(tap).card_id)
	if settings:
		menu.open_settings()
	if show_quests:
		menu.show_quests()
	if not inspect.is_empty():
		var inspector := menu.inspect(inspect)
		inspector.set_rank(rank)
	for i in 30:
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out)
	quit()
