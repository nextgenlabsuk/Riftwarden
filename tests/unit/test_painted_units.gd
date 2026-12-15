extends TestCase
## The first painted units: four directional sprites each, standardised, and
## wired to their card ids.

const PAINTED: Array[String] = ["ig_tinkerer_pip", "vw_sporeling", "ac_bellringer"]


func test_painted_units_have_all_four_views_and_a_portrait() -> void:
	for card_id in PAINTED:
		assert_true(UnitArt.has_art(card_id), card_id)
		assert_not_null(UnitArt.portrait(card_id), card_id + " portrait")
		assert_eq(CardPortraits.get_portrait(card_id), UnitArt.portrait(card_id), card_id + " card shows the painting")
		assert_true(UnitArt.folder(card_id).contains("/" + card_id + "/"), "own folder")


func test_views_share_canvas_baseline_and_scale() -> void:
	for card_id in PAINTED:
		var heights: Array[int] = []
		for view in UnitArt.DIRECTIONS:
			var image := UnitArt.texture(card_id, view).get_image()
			image.decompress()
			assert_eq(image.get_size(), Vector2i(UnitArt.CANVAS, UnitArt.CANVAS), card_id + " " + view)
			var used := image.get_used_rect()
			assert_eq(used.end.y, UnitArt.BASELINE, card_id + " " + view + " feet on the baseline")
			assert_true(used.position.x > 0 and used.end.x < UnitArt.CANVAS and used.position.y > 0, card_id + " " + view + " not cropped")
			assert_eq(image.get_pixel(2, 2).a, 0.0, card_id + " " + view + " transparent background")
			heights.append(used.size.y)
		assert_true(heights.max() - heights.min() <= 30, card_id + " views are the same size: %s" % [heights])


func test_view_follows_facing() -> void:
	assert_eq(UnitArt.view_for_yaw(0.0), "down")
	assert_eq(UnitArt.view_for_yaw(PI / 2.0), "right")
	assert_eq(UnitArt.view_for_yaw(-PI / 2.0), "left")
	assert_eq(UnitArt.view_for_yaw(PI), "up")
	assert_eq(UnitArt.view_for_yaw(-PI * 0.9), "up")
	assert_eq(UnitArt.view_for_yaw(0.6), "down")
