class_name TilePicker
extends RefCounted
## Converts a screen position into a grid cell by intersecting the camera ray
## with the tile surface plane. No physics bodies are needed.


static func screen_to_cell(camera: Camera3D, screen_position: Vector2, geometry: GridGeometry, surface_height: float) -> Vector2i:
	var point: Variant = screen_to_surface(camera, screen_position, surface_height)
	if point == null:
		return GridModel.NO_CELL
	return geometry.world_to_cell(point)


## World point on the horizontal plane at surface_height, or null.
static func screen_to_surface(camera: Camera3D, screen_position: Vector2, surface_height: float) -> Variant:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var plane := Plane(Vector3.UP, surface_height)
	return plane.intersects_ray(origin, direction)
