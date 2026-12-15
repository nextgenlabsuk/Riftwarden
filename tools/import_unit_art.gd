extends SceneTree
## Turns generated unit paintings into game-ready sprites.
##
## Drop single paintings into assets/units/source/<card_id>_<view>.png (or
## .jpg/.webp), view = up, down, left or right (no suffix = right): the
## character whole in frame on a flat background (pure green #00FF00 keys
## best; any flat colour works). For 2 x 2 turnaround sheets use
## tools/slice_unit_sheet.py instead.
##
## For each file this tool:
##   1. keys out the background (colour sampled from the image corners), with
##      a soft edge so outlines stay clean, and removes background colour
##      spill from the edge pixels;
##   2. trims to the visible character;
##   3. scales it so its height is TARGET_HEIGHT (big units up to MAX_SIZE wide)
##      on a CANVAS x CANVAS transparent canvas, centred on x, feet on BASELINE;
##   4. writes UnitArt.path(card_id, view), i.e.
##      assets/units/<faction>/<card_id>/<card_id>_<view>.png.
##
## Run (no display needed):
##   godot --headless --path . -s res://tools/import_unit_art.gd [-- --only=<card_id>]

const SOURCE_DIR := "res://assets/units/source/"
const CANVAS := 512
const BASELINE := 448     # feet line, in pixels from the top
const TARGET_HEIGHT := 360
const MAX_SIZE := 464     # never closer than 24 px to the canvas edge
const KEY_INNER := 0.12   # colour distance that is fully background
const KEY_OUTER := 0.28   # colour distance that is fully character
const GREEN_SOLID := 0.35  # green excess up to this stays fully opaque
const GREEN_CLEAR := 0.85  # green excess from this is fully background
const EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]


func _initialize() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var count := 0
	for file in DirAccess.get_files_at(SOURCE_DIR):
		var ext := file.get_extension().to_lower()
		if not EXTENSIONS.has(ext) or file.ends_with(".import"):
			continue
		var card_id := file.get_basename()
		var view := "right"
		for direction in UnitArt.DIRECTIONS:
			if card_id.ends_with("_" + direction):
				view = direction
				card_id = card_id.trim_suffix("_" + direction)
		if only != "" and card_id != only:
			continue
		var source := Image.load_from_file(ProjectSettings.globalize_path(SOURCE_DIR + file))
		if source == null:
			push_warning("Could not read %s" % file)
			continue
		var sprite := process(source)
		var out := ProjectSettings.globalize_path(UnitArt.path(card_id, view))
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		sprite.save_png(out)
		print("  %s (%s)" % [card_id, view])
		count += 1
	print("Imported %d unit painting(s) to %s" % [count, UnitArt.DIR])
	quit()


## The whole pipeline for one image (static so tests can call it).
static func process(source: Image) -> Image:
	var image := source.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	key_background(image, background_colour(image))
	var used := image.get_used_rect()
	if not used.has_area():
		return Image.create(CANVAS, CANVAS, false, Image.FORMAT_RGBA8)
	var figure := image.get_region(used)
	var scale := float(TARGET_HEIGHT) / figure.get_height()
	scale = minf(scale, float(MAX_SIZE) / figure.get_width())
	scale = minf(scale, float(BASELINE - 24) / figure.get_height())
	var size := Vector2i(maxi(1, roundi(figure.get_width() * scale)), maxi(1, roundi(figure.get_height() * scale)))
	figure.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var canvas := Image.create(CANVAS, CANVAS, false, Image.FORMAT_RGBA8)
	var at := Vector2i((CANVAS - size.x) / 2, BASELINE - size.y)
	canvas.blend_rect(figure, Rect2i(Vector2i.ZERO, size), at)
	return canvas


## The flat background: the median of the four corner patches.
static func background_colour(image: Image) -> Color:
	var samples: Array[Color] = []
	var w := image.get_width()
	var h := image.get_height()
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(w - 8, 0), Vector2i(0, h - 8), Vector2i(w - 8, h - 8)]:
		for y in 8:
			for x in 8:
				samples.append(image.get_pixel(corner.x + x, corner.y + y))
	samples.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return samples[samples.size() / 2]


## Soft chroma key with spill removal. Pixels already transparent stay so.
static func key_background(image: Image, key: Color) -> void:
	var key_v := Vector3(key.r, key.g, key.b)
	# A green screen keys on "how much greener than red or blue", which keeps
	# green characters (goblins, leaves) solid; other flat colours key on
	# colour distance.
	var green_screen := key.g - maxf(key.r, key.b) > 0.5
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var alpha := 1.0
			if green_screen:
				var excess := c.g - maxf(c.r, c.b)
				alpha = clampf((GREEN_CLEAR - excess) / (GREEN_CLEAR - GREEN_SOLID), 0.0, 1.0)
			else:
				var d := Vector3(c.r, c.g, c.b).distance_to(key_v)
				alpha = clampf((d - KEY_INNER) / (KEY_OUTER - KEY_INNER), 0.0, 1.0)
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if alpha < 1.0:
				# Remove the background's share of the edge colour (despill).
				var keep := Vector3(c.r, c.g, c.b) - key_v * (1.0 - alpha)
				keep = (keep / alpha).clamp(Vector3.ZERO, Vector3.ONE)
				c = Color(keep.x, keep.y, keep.z, alpha * c.a)
			image.set_pixel(x, y, c)
