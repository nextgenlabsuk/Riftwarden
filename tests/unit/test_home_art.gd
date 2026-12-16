extends TestCase
## Luke's Home-screen art (tools/slice_ui_kit.py, tools/build_home_courtyard.py):
## squad poses, 8-direction views, the UI kit and the courtyard formation.

const SQUAD: Array[String] = ["ig_tinkerer_pip", "ig_bellows_brute", "vw_bramble_hound", "vw_sporeling", "ac_hex_scribe"]


func test_squad_units_are_real_cards_with_home_poses() -> void:
	var registry := CardRegistry.load_default()
	for id in SQUAD:
		assert_false(registry.get_card(id).is_empty(), id + " is in character_cards.json")
		assert_not_null(UnitArt.hero(id), id + " has a Home pose")
		assert_true(UnitArt.has_art(id), id + " has four battle views")
		assert_not_null(UnitArt.portrait(id), id + " has a card portrait")


func test_eight_directions_load_on_one_canvas() -> void:
	for id in SQUAD:
		assert_true(UnitArt.has_art_8(id), id)
		for direction in UnitArt.DIRECTIONS_8:
			var texture := UnitArt.texture_8(id, direction)
			assert_eq(texture.get_size(), Vector2(UnitArt.CANVAS8, UnitArt.CANVAS8), id + " " + direction)
	assert_false(UnitArt.has_art_8("sf_dawn_lancer"), "units without the sheet have none")


func test_direction_8_from_a_screen_vector() -> void:
	assert_eq(UnitArt.direction_8(Vector2(0, 1)), "down")
	assert_eq(UnitArt.direction_8(Vector2(1, 1)), "down_right")
	assert_eq(UnitArt.direction_8(Vector2(1, 0)), "right")
	assert_eq(UnitArt.direction_8(Vector2(1, -1)), "up_right")
	assert_eq(UnitArt.direction_8(Vector2(0, -1)), "up")
	assert_eq(UnitArt.direction_8(Vector2(-1, -1)), "up_left")
	assert_eq(UnitArt.direction_8(Vector2(-1, 0)), "left")
	assert_eq(UnitArt.direction_8(Vector2(-1, 1)), "down_left")
	assert_eq(UnitArt.direction_8(Vector2(0.2, 1)), "down", "snaps to the nearest of eight")
	assert_eq(UnitArt.direction_8(Vector2.ZERO), "down", "no motion faces the camera")


func test_ui_kit_icons_emblems_and_chests() -> void:
	for kind: String in UiKit.ICONS.keys():
		assert_not_null(UiKit.icon(kind), kind)
	for faction: String in UiKit.FACTION_FILES.keys():
		assert_not_null(UiKit.emblem(faction), faction)
	for type in ChestSystem.TYPES.keys():
		assert_not_null(UiKit.chest(str(type)), str(type))
	assert_null(UiKit.icon("home"), "the kit has no house icon, so Home stays drawn")
	assert_not_null(UiKit.texture("button_play"))


func test_drawn_fallbacks_when_the_kit_is_off() -> void:
	UiKit.enabled = false
	assert_null(UiKit.icon("trophy"))
	assert_null(UiKit.chest("bronze"))
	UiKit.enabled = true
	assert_not_null(UiKit.icon("trophy"))


func test_courtyard_formation_is_a_v_with_pip_in_front() -> void:
	var f := HomeCourtyard.FORMATION
	assert_eq(f.size(), 5)
	var front := f[0]["feet"] as Vector2
	for i in range(1, 5):
		assert_true((f[i]["feet"] as Vector2).y < front.y, "slot 1 stands furthest forward")
	assert_true((f[1]["feet"] as Vector2).x < front.x and (f[2]["feet"] as Vector2).x < front.x, "slots 2 and 3 on the left")
	assert_true((f[3]["feet"] as Vector2).x > front.x and (f[4]["feet"] as Vector2).x > front.x, "slots 4 and 5 on the right")
	assert_true((f[1]["feet"] as Vector2).y < (f[2]["feet"] as Vector2).y, "back left behind front left")
	assert_true((f[4]["feet"] as Vector2).y < (f[3]["feet"] as Vector2).y, "back right behind front right")
	var portal_center := HomeCourtyard.PORTAL_RECT.get_center()
	assert_true(absf(portal_center.x - front.x) < 20.0, "the front unit stands before the portal")


func test_courtyard_scales_with_width_and_fills_tall_screens() -> void:
	var yard := HomeCourtyard.new(true)
	add_child(yard)
	yard.size = Vector2(720, 1400)
	yard.set_deck(PackedStringArray(SQUAD))
	await wait_frames(1)
	var k := 720.0 / HomeCourtyard.SOURCE_SIZE.x
	assert_almost_eq(yard.scale_factor(), k, 0.0001)
	var pip := yard.member_at(0)
	assert_eq(pip.feet, (HomeCourtyard.FORMATION[0]["feet"] as Vector2) * k)
	assert_true(pip.get_rect().has_point(pip.feet - Vector2(0, pip.height * 0.5)), "the node covers the sprite")
	yard.queue_free()
