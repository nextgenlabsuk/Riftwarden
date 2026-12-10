extends TestCase


func test_length_and_endpoints() -> void:
	var route := RoutePath.new(PackedVector3Array([Vector3(0, 0, 0), Vector3(3, 0, 0), Vector3(3, 0, 4)]))
	assert_almost_eq(route.length, 7.0, 0.0001)
	assert_true(route.sample(0.0).is_equal_approx(Vector3(0, 0, 0)))
	assert_true(route.sample(7.0).is_equal_approx(Vector3(3, 0, 4)))
	assert_true(route.sample(-5.0).is_equal_approx(Vector3(0, 0, 0)), "clamped at start")
	assert_true(route.sample(99.0).is_equal_approx(Vector3(3, 0, 4)), "clamped at end")


func test_sampling_across_segments() -> void:
	var route := RoutePath.new(PackedVector3Array([Vector3(0, 0, 0), Vector3(3, 0, 0), Vector3(3, 0, 4)]))
	assert_true(route.sample(1.5).is_equal_approx(Vector3(1.5, 0, 0)))
	assert_true(route.sample(3.0).is_equal_approx(Vector3(3, 0, 0)))
	assert_true(route.sample(5.0).is_equal_approx(Vector3(3, 0, 2)))


func test_direction() -> void:
	var route := RoutePath.new(PackedVector3Array([Vector3(0, 0, 0), Vector3(3, 0, 0), Vector3(3, 0, 4)]))
	assert_true(route.direction_at(1.0).is_equal_approx(Vector3(1, 0, 0)))
	assert_true(route.direction_at(5.0).is_equal_approx(Vector3(0, 0, 1)))
	assert_true(route.direction_at(7.0).is_equal_approx(Vector3(0, 0, 1)), "at the end")


func test_game_routes_start_at_rifts_and_end_at_core() -> void:
	var layout := Fixtures.layout()
	assert_eq(layout.routes.size(), 2)
	for points in layout.routes:
		var route := RoutePath.new(points)
		assert_true(route.length > 10.0)
		var end := route.sample(route.length)
		assert_true(end.distance_to(layout.rift_core_position) < 2.5, "route ends at the Core")
