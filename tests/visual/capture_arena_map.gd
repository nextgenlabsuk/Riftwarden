extends SceneTree
## Renders scenes/ArenaMap.tscn and saves a PNG.
## Usage: godot --path . --resolution 720x1280 -s res://tests/visual/capture_arena_map.gd -- --out=<file.png> [--art] [--debug]
## --art fills every texture slot with generated stand-in textures, to check
## how real art will be tiled and rotated.


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/arena_map.png"
	var with_art := false
	var debug := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--art":
			with_art = true
		elif arg == "--debug":
			debug = true
	if not OS.get_cmdline_user_args().has("--window"):
		root.content_scale_size = Vector2i(720, 1280)
	var map := (load("res://scenes/ArenaMap.tscn") as PackedScene).instantiate() as ArenaMap
	root.add_child(map)
	await process_frame
	map.show_path_debug = debug
	if with_art:
		map.grass_texture = _checker(Color("#7cbf3c"), Color("#86c945"), 32)
		map.courtyard_texture = _checker(Color("#a6d86a"), Color("#9ccf60"), 28)
		map.path_straight_texture = _stripes(Color("#d8b77c"), Color("#b8945c"), 64)
		map.path_corner_texture = _corner(64)
		map.border_texture = _stripes(Color("#8f8778"), Color("#6f685c"), 14)
		map.slot_empty_texture = _framed(Color("#a39a8a"), Color("#2b241b"))
		map.slot_selected_texture = _framed(Color("#a7e3f5"), Color("#57c4e5"))
	map.get_slot(0, 1).press()
	map.hearts = 2
	for i in 4:
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out)
	quit()


func _checker(a: Color, b: Color, cell: int) -> ImageTexture:
	var image := Image.create(cell * 2, cell * 2, false, Image.FORMAT_RGBA8)
	for y in cell * 2:
		for x in cell * 2:
			image.set_pixel(x, y, a if (x / cell + y / cell) % 2 == 0 else b)
	return ImageTexture.create_from_image(image)


## Stripes across the road's width, so tiling along the length shows.
func _stripes(a: Color, b: Color, size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			image.set_pixel(x, y, a if (x / 8) % 2 == 0 else b)
	return ImageTexture.create_from_image(image)


## A ┌ corner: road colour with a dark notch on the top-left (outer) side.
func _corner(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color("#d8b77c"))
	image.fill_rect(Rect2i(0, 0, size / 3, size / 3), Color("#5a3a22"))
	return ImageTexture.create_from_image(image)


func _framed(fill: Color, edge: Color) -> ImageTexture:
	var image := Image.create(112, 112, false, Image.FORMAT_RGBA8)
	image.fill(edge)
	image.fill_rect(Rect2i(6, 6, 100, 100), fill)
	return ImageTexture.create_from_image(image)
