extends TestCase
## ArenaMap: the 2D portrait arena built from data/arenas/enchanted_courtyard.json.

var map: ArenaMap
var data: Dictionary


func before_each() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ArenaMap.DEFAULT_MAP))
	data = parsed as Dictionary
	map = (load("res://scenes/ArenaMap.tscn") as PackedScene).instantiate() as ArenaMap
	add_child(map)
	await wait_frames(2)


func after_each() -> void:
	map.queue_free()
	await wait_frames(1)


func test_spawns_fifteen_slots_at_the_json_coordinates() -> void:
	var entries: Array = data["grid_config"]["slots"]
	assert_eq(map.slots.size(), 15)
	assert_eq(map.slot_layer.get_child_count(), 15)
	for entry: Dictionary in entries:
		var slot := map.get_slot(int(entry["row"]), int(entry["col"]))
		assert_not_null(slot, str(entry["id"]))
		assert_eq(slot.slot_id, str(entry["id"]))
		assert_eq(slot.position, Vector2(float(entry["x"]), float(entry["y"])))
		assert_almost_eq(slot.tile_size, 112.0, 0.001)
	assert_null(map.get_slot(3, 0), "only 3 rows")
	assert_null(map.get_slot(0, 5), "only 5 columns")


func test_path_follows_the_waypoints() -> void:
	var curve := map.enemy_path.curve
	var points: Array = data["enemy_path"]["waypoints"]
	assert_eq(curve.point_count, points.size())
	for i in points.size():
		var p: Dictionary = points[i]
		assert_eq(curve.get_point_position(i), Vector2(float(p["x"]), float(p["y"])))
	assert_almost_eq(map.get_path_length(), float(data["enemy_path"]["total_path_length_px"]), 1.0)
	assert_eq(map.spawn_point.position, Vector2(44, 930))
	assert_eq(map.goal_point.position, Vector2(676, 930))


func test_follower_walks_from_portal_to_gate() -> void:
	var follower := map.spawn_follower()
	assert_true(follower.position.distance_to(Vector2(44, 930)) < 0.5)
	follower.progress = map.get_path_length()
	assert_true(follower.position.distance_to(Vector2(676, 930)) < 0.5)


func test_tapping_selects_and_tapping_again_clears() -> void:
	var slot := map.get_slot(1, 2)
	var other := map.get_slot(2, 4)
	var pressed: Array[ArenaSlot] = []
	map.slot_pressed.connect(func(s: ArenaSlot) -> void: pressed.append(s))
	slot.press()
	assert_eq(map.selected_slot, slot)
	assert_true(slot.selected)
	other.press()
	assert_eq(map.selected_slot, other)
	assert_false(slot.selected)
	other.press()
	assert_null(map.selected_slot)
	assert_false(other.selected)
	assert_eq(pressed.size(), 3)


func test_slot_at_hit_tests_tiles_and_gaps() -> void:
	assert_eq(map.slot_at(Vector2(136, 596)), map.get_slot(0, 0))
	assert_eq(map.slot_at(Vector2(600 + 55, 828 + 55)), map.get_slot(2, 4))
	assert_null(map.slot_at(Vector2(194, 596)), "4 px gap between tiles")
	assert_null(map.slot_at(Vector2(44, 700)), "the road is not a slot")


func test_units_park_on_slots() -> void:
	var slot := map.get_slot(0, 3)
	var unit := Node2D.new()
	assert_true(slot.place_unit(unit))
	assert_false(slot.is_empty())
	assert_eq(unit.get_parent(), slot)
	var second := Node2D.new()
	assert_false(slot.place_unit(second), "one unit per slot")
	second.free()
	assert_eq(map.get_empty_slots().size(), 14)
	assert_eq(slot.take_unit(), unit)
	assert_true(slot.is_empty())
	unit.free()


func test_textures_replace_placeholders() -> void:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var tex := ImageTexture.create_from_image(image)
	map.portal_texture = tex
	map.slot_selected_texture = tex
	assert_true(map.portal_sprite.visible)
	assert_eq(map.portal_sprite.scale, map.portal_size / 32.0)
	assert_eq(map.get_slot(0, 0).selected_texture, tex)
	map.portal_texture = null
	assert_false(map.portal_sprite.visible)


func test_ui_zones_and_hearts_come_from_the_json() -> void:
	assert_eq(map.get_ui_zone("summon_and_mana_dock"), Rect2(40, 980, 640, 260))
	assert_eq(map.max_hearts, 3)
	assert_eq(map.hearts, 3)


func test_corner_rotation_matches_each_turn() -> void:
	assert_almost_eq(ArenaMap.corner_rotation(Vector2.UP, Vector2.RIGHT), 0.0, 0.001, "top-left")
	assert_almost_eq(ArenaMap.corner_rotation(Vector2.RIGHT, Vector2.DOWN), PI * 0.5, 0.001, "top-right")
