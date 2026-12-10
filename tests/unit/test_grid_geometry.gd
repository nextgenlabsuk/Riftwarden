extends TestCase

var geometry: GridGeometry


func before_each() -> void:
	geometry = GridGeometry.new(Fixtures.layout())


func test_cell_centres_round_trip() -> void:
	for cell in GridModel.all_cells():
		assert_eq(geometry.world_to_cell(geometry.cell_to_world(cell)), cell)


func test_columns_increase_with_x_rows_with_z() -> void:
	var a := geometry.cell_to_world(Vector2i(0, 0))
	var b := geometry.cell_to_world(Vector2i(4, 0))
	var c := geometry.cell_to_world(Vector2i(0, 2))
	assert_true(b.x > a.x)
	assert_true(c.z > a.z, "row 2 is nearer the player (+Z)")
	assert_almost_eq(b.x - a.x, geometry.pitch * 4.0, 0.001)


func test_grid_is_centred_on_layout_centre() -> void:
	var centre := geometry.cell_to_world(Vector2i(2, 1))
	assert_true(centre.is_equal_approx(Fixtures.layout().grid_center))


func test_points_in_gaps_belong_to_a_cell() -> void:
	var half_gap := Fixtures.layout().tile_gap * 0.5
	var edge := geometry.cell_to_world(Vector2i(1, 1)) + Vector3(geometry.pitch * 0.5 - half_gap * 0.5, 0, 0)
	assert_eq(geometry.world_to_cell(edge), Vector2i(1, 1))


func test_points_outside_grid_map_to_no_cell() -> void:
	var size := geometry.footprint()
	var centre := Fixtures.layout().grid_center
	for offset in [Vector3(size.x * 0.5 + 0.1, 0, 0), Vector3(-size.x * 0.5 - 0.1, 0, 0),
			Vector3(0, 0, size.y * 0.5 + 0.1), Vector3(0, 0, -size.y * 0.5 - 0.1)]:
		assert_eq(geometry.world_to_cell(centre + offset), GridModel.NO_CELL, "offset %s" % offset)


func test_routes_do_not_cross_the_grid() -> void:
	var layout := Fixtures.layout()
	for route in layout.routes:
		for i in range(route.size() - 1):
			for step in 21:
				var p: Vector3 = route[i].lerp(route[i + 1], step / 20.0)
				assert_eq(geometry.world_to_cell(p), GridModel.NO_CELL, "route point %s" % p)


func test_gameplay_bounds_contain_grid_routes_and_core() -> void:
	var layout := Fixtures.layout()
	var bounds := layout.gameplay_bounds.grow(0.01)
	for cell in GridModel.all_cells():
		assert_true(bounds.has_point(geometry.cell_to_world(cell)), "cell %s" % cell)
	for route in layout.routes:
		for p in route:
			assert_true(bounds.has_point(p), "route point %s" % p)
	assert_true(bounds.has_point(layout.rift_core_position))
