extends TestCase


func test_grid_is_five_by_three() -> void:
	assert_eq(GridModel.COLUMNS, 5)
	assert_eq(GridModel.ROWS, 3)
	assert_eq(GridModel.all_cells().size(), 15)


func test_index_round_trip_for_every_cell() -> void:
	for i in GridModel.CELL_COUNT:
		var cell := GridModel.index_to_cell(i)
		assert_true(GridModel.is_in_bounds(cell), "cell %s" % cell)
		assert_eq(GridModel.cell_to_index(cell), i)


func test_out_of_bounds() -> void:
	for cell in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(5, 0), Vector2i(0, 3), Vector2i(9, 9)]:
		assert_false(GridModel.is_in_bounds(cell), "cell %s" % cell)
		assert_eq(GridModel.cell_to_index(cell), -1)
	assert_eq(GridModel.index_to_cell(15), GridModel.NO_CELL)
	assert_eq(GridModel.index_to_cell(-1), GridModel.NO_CELL)


func test_neighbours_corner_edge_centre() -> void:
	assert_eq(GridModel.neighbours(Vector2i(0, 0)).size(), 2, "corner")
	assert_eq(GridModel.neighbours(Vector2i(4, 2)).size(), 2, "corner")
	assert_eq(GridModel.neighbours(Vector2i(2, 0)).size(), 3, "edge")
	assert_eq(GridModel.neighbours(Vector2i(0, 1)).size(), 3, "edge")
	var centre := GridModel.neighbours(Vector2i(2, 1))
	assert_eq(centre.size(), 4, "centre")
	for n in [Vector2i(2, 0), Vector2i(3, 1), Vector2i(2, 2), Vector2i(1, 1)]:
		assert_has(centre, n)
	assert_eq(GridModel.neighbours(Vector2i(7, 7)).size(), 0, "out of bounds")


func test_neighbours_are_orthogonal_only() -> void:
	for cell in GridModel.all_cells():
		for n in GridModel.neighbours(cell):
			var d := (n - cell).abs()
			assert_eq(d.x + d.y, 1, "%s -> %s" % [cell, n])


func test_place_and_occupancy() -> void:
	var grid := GridModel.new()
	assert_eq(grid.place(Vector2i(1, 1), 7), ActionResult.Code.OK)
	assert_true(grid.is_occupied(Vector2i(1, 1)))
	assert_eq(grid.get_occupant(Vector2i(1, 1)), 7)
	assert_eq(grid.find_cell_of(7), Vector2i(1, 1))
	assert_eq(grid.occupied_count(), 1)
	assert_eq(grid.empty_cells().size(), 14)


func test_place_rejects_occupied_and_out_of_bounds() -> void:
	var grid := GridModel.new()
	grid.place(Vector2i(0, 0), 1)
	assert_eq(grid.place(Vector2i(0, 0), 2), ActionResult.Code.TILE_OCCUPIED)
	assert_eq(grid.get_occupant(Vector2i(0, 0)), 1, "original occupant kept")
	assert_eq(grid.place(Vector2i(5, 0), 3), ActionResult.Code.OUT_OF_BOUNDS)
	assert_eq(grid.occupied_count(), 1)


func test_clear() -> void:
	var grid := GridModel.new()
	grid.place(Vector2i(4, 2), 9)
	assert_eq(grid.clear(Vector2i(4, 2)), ActionResult.Code.OK)
	assert_false(grid.is_occupied(Vector2i(4, 2)))
	assert_eq(grid.clear(Vector2i(4, 2)), ActionResult.Code.TILE_EMPTY)
	assert_eq(grid.clear(Vector2i(-1, 2)), ActionResult.Code.OUT_OF_BOUNDS)


func test_cell_changed_signal() -> void:
	var grid := GridModel.new()
	var changed: Array[Vector2i] = []
	grid.cell_changed.connect(func(c: Vector2i) -> void: changed.append(c))
	grid.place(Vector2i(3, 0), 1)
	grid.place(Vector2i(3, 0), 2)
	grid.clear(Vector2i(3, 0))
	assert_eq(changed.size(), 2, "only successful changes emit")
