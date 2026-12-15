extends TestCase
## The unit-painting importer keys the background and lines units up.

const Importer := preload("res://tools/import_unit_art.gd")


func _painting() -> Image:
	# A 600x800 green-screen image with a red "character" and a soft edge.
	var image := Image.create(600, 800, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 1, 0))
	image.fill_rect(Rect2i(200, 150, 200, 500), Color(0.8, 0.2, 0.2))
	image.fill_rect(Rect2i(199, 150, 1, 500), Color(0.4, 0.6, 0.1))  # half-green edge
	return image


func test_background_is_keyed_and_unit_sits_on_the_baseline() -> void:
	var sprite := Importer.process(_painting())
	assert_eq(sprite.get_width(), Importer.CANVAS)
	assert_eq(sprite.get_pixel(5, 5).a, 0.0, "background is transparent")
	var used := sprite.get_used_rect()
	assert_eq(used.end.y, Importer.BASELINE, "feet on the baseline")
	assert_true(absi(used.size.y - Importer.TARGET_HEIGHT) <= 1, "consistent height")
	assert_true(absi(used.get_center().x - Importer.CANVAS / 2) <= 2, "centred")
	var middle := sprite.get_pixel(Importer.CANVAS / 2, Importer.BASELINE - 100)
	assert_true(middle.r > 0.7 and middle.g < 0.3 and middle.a > 0.99, "character colour kept")


func test_edge_pixels_lose_their_green_spill() -> void:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 1, 0))
	image.set_pixel(1, 1, Color(0.08, 0.55, 0.04))  # dark outline half over green
	image.set_pixel(2, 2, Color(0.45, 0.75, 0.2))   # goblin-green skin
	Importer.key_background(image, Color(0, 1, 0))
	var edge := image.get_pixel(1, 1)
	assert_true(edge.a > 0.0 and edge.a < 1.0, "soft edge")
	assert_true(edge.g < 0.45, "less green after despill")
	assert_eq(image.get_pixel(2, 2).a, 1.0, "green characters stay solid")
	assert_eq(image.get_pixel(0, 0).a, 0.0)


func test_missing_art_falls_back() -> void:
	assert_null(UnitArt.texture("not_a_card"))
	assert_false(UnitArt.has_art("not_a_card"))
	assert_false(UnitArt.has_art("sf_dawn_lancer"), "no painted art yet")
	assert_eq(UnitArt.feet_offset_3d(), Vector2(0, 192))
