class_name GridModel
extends RefCounted
## The 5x3 deployment grid as pure data.
##
## Cells are Vector2i(column, row). Columns run 0..4 left to right as seen by
## the player; rows run 0..2 from the back of the battlefield to the front.
## Each cell holds at most one occupant id (an int), or EMPTY.

signal cell_changed(cell: Vector2i)

const COLUMNS: int = 5
const ROWS: int = 3
const CELL_COUNT: int = COLUMNS * ROWS
const EMPTY: int = -1
const NO_CELL: Vector2i = Vector2i(-1, -1)

const _ORTHOGONAL: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var _occupants: PackedInt32Array


func _init() -> void:
	_occupants = PackedInt32Array()
	_occupants.resize(CELL_COUNT)
	_occupants.fill(EMPTY)


static func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLUMNS and cell.y >= 0 and cell.y < ROWS


static func cell_to_index(cell: Vector2i) -> int:
	if not is_in_bounds(cell):
		return -1
	return cell.y * COLUMNS + cell.x


static func index_to_cell(index: int) -> Vector2i:
	if index < 0 or index >= CELL_COUNT:
		return NO_CELL
	return Vector2i(index % COLUMNS, index / COLUMNS)


## All cells in index order.
static func all_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for i in CELL_COUNT:
		cells.append(index_to_cell(i))
	return cells


## Orthogonally adjacent in-bounds cells (2 for corners, 3 for edges, 4 inside).
static func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not is_in_bounds(cell):
		return result
	for offset in _ORTHOGONAL:
		var n := cell + offset
		if is_in_bounds(n):
			result.append(n)
	return result


func is_occupied(cell: Vector2i) -> bool:
	return get_occupant(cell) != EMPTY


## Occupant id at the cell, or EMPTY (also for out-of-bounds cells).
func get_occupant(cell: Vector2i) -> int:
	var index := cell_to_index(cell)
	if index < 0:
		return EMPTY
	return _occupants[index]


func find_cell_of(occupant: int) -> Vector2i:
	var index := _occupants.find(occupant)
	return NO_CELL if index < 0 else index_to_cell(index)


func empty_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for i in CELL_COUNT:
		if _occupants[i] == EMPTY:
			result.append(index_to_cell(i))
	return result


func occupied_count() -> int:
	return CELL_COUNT - _occupants.count(EMPTY)


## Places an occupant. Returns an ActionResult.Code.
func place(cell: Vector2i, occupant: int) -> int:
	if not is_in_bounds(cell):
		return ActionResult.Code.OUT_OF_BOUNDS
	if is_occupied(cell):
		return ActionResult.Code.TILE_OCCUPIED
	_occupants[cell_to_index(cell)] = occupant
	cell_changed.emit(cell)
	return ActionResult.Code.OK


## Clears a cell. Returns an ActionResult.Code.
func clear(cell: Vector2i) -> int:
	if not is_in_bounds(cell):
		return ActionResult.Code.OUT_OF_BOUNDS
	if not is_occupied(cell):
		return ActionResult.Code.TILE_EMPTY
	_occupants[cell_to_index(cell)] = EMPTY
	cell_changed.emit(cell)
	return ActionResult.Code.OK
