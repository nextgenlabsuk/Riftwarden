class_name GridGeometry
extends RefCounted
## Converts between grid cells and battlefield positions for a layout.
##
## Every point within a cell's pitch square (tile plus half the gap on each
## side) belongs to that cell, so taps in the narrow gaps still register.

var layout: BattlefieldLayout
var pitch: float


func _init(p_layout: BattlefieldLayout) -> void:
	layout = p_layout
	pitch = layout.tile_size + layout.tile_gap


## Centre of the cell at tile-top height.
func cell_to_world(cell: Vector2i) -> Vector3:
	var x := (cell.x - (GridModel.COLUMNS - 1) * 0.5) * pitch
	var z := (cell.y - (GridModel.ROWS - 1) * 0.5) * pitch
	return layout.grid_center + Vector3(x, 0.0, z)


## Cell containing the point (Y ignored), or GridModel.NO_CELL.
func world_to_cell(point: Vector3) -> Vector2i:
	var local := point - layout.grid_center
	var col_f := local.x / pitch + GridModel.COLUMNS * 0.5
	var row_f := local.z / pitch + GridModel.ROWS * 0.5
	if col_f < 0.0 or row_f < 0.0:
		return GridModel.NO_CELL
	var cell := Vector2i(int(col_f), int(row_f))
	return cell if GridModel.is_in_bounds(cell) else GridModel.NO_CELL


## Size of the whole grid footprint in metres (X, Z).
func footprint() -> Vector2:
	return Vector2(GridModel.COLUMNS * pitch, GridModel.ROWS * pitch)
