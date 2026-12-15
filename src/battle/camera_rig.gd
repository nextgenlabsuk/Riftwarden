class_name CameraRig
extends Node3D
## Fixed elevated three-quarter camera that frames the battlefield.
##
## The camera angle never changes. On every resize it solves for the camera
## position that fits every corner of the gameplay bounds inside the screen
## rectangle the HUD leaves free, so no aspect ratio hides the grid or routes.

## Downward tilt of the camera in degrees.
@export_range(20.0, 85.0) var pitch_degrees: float = 56.0
## Vertical field of view in degrees.
@export_range(15.0, 90.0) var fov_degrees: float = 36.0
## Extra space around the bounds, as a fraction of the free rectangle.
@export_range(0.0, 0.3) var padding: float = 0.03
## When the bounds leave spare height, sit them on the bottom of the free
## rectangle (spare room goes to the sky above) instead of centring them.
@export var align_bottom: bool = false

var camera: Camera3D
var bounds: AABB = AABB(Vector3(-10, 0, -6), Vector3(20, 2, 12))

const _MIN_DISTANCE: float = 4.0
const _MAX_DISTANCE: float = 400.0


func _ready() -> void:
	camera = get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = fov_degrees
	camera.current = true
	camera.rotation_degrees = Vector3(-pitch_degrees, 0.0, 0.0)


## Positions the camera so the bounds fit inside free_rect (pixels) of a
## viewport of the given size.
func fit(viewport_size: Vector2, free_rect: Rect2) -> void:
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0 or free_rect.size.x <= 0.0 or free_rect.size.y <= 0.0:
		return
	camera.fov = fov_degrees
	camera.rotation_degrees = Vector3(-pitch_degrees, 0.0, 0.0)
	var cam_basis := camera.global_transform.basis
	var right := cam_basis.x
	var up := cam_basis.y
	var forward := -cam_basis.z
	var tan_v := tan(deg_to_rad(fov_degrees) * 0.5)
	var tan_h := tan_v * viewport_size.x / viewport_size.y

	# Target rectangle in normalised device coordinates (y up).
	var pad := free_rect.size * padding
	var rect := free_rect.grow_individual(-pad.x, -pad.y, -pad.x, -pad.y)
	var target_min := Vector2(rect.position.x / viewport_size.x * 2.0 - 1.0, 1.0 - rect.end.y / viewport_size.y * 2.0)
	var target_max := Vector2(rect.end.x / viewport_size.x * 2.0 - 1.0, 1.0 - rect.position.y / viewport_size.y * 2.0)
	var target_size := target_max - target_min
	var target_centre := (target_min + target_max) * 0.5

	var corners := _corners()
	var focus := bounds.get_center()
	var distance := 30.0
	for iteration in 8:
		distance = _solve_distance(corners, focus, forward, right, up, tan_h, tan_v, target_size)
		var cam_pos := focus - forward * distance
		var extent := _ndc_extent(corners, cam_pos, forward, right, up, tan_h, tan_v)
		var centre: Vector2 = (extent[0] + extent[1]) * 0.5
		var error: Vector2 = target_centre - centre
		if align_bottom:
			error.y = target_min.y - (extent[0] as Vector2).y
		if error.length() < 0.0005:
			break
		var depth := distance
		focus -= right * error.x * depth * tan_h
		focus -= up * error.y * depth * tan_v

	camera.global_position = focus - forward * distance


## Screen position of a world point (pixels, y down) for the fitted camera.
func world_to_screen(point: Vector3) -> Vector2:
	return camera.unproject_position(point)


func _corners() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for i in 8:
		result.append(bounds.get_endpoint(i))
	return result


func _solve_distance(corners: Array[Vector3], focus: Vector3, forward: Vector3, right: Vector3, up: Vector3,
		tan_h: float, tan_v: float, target_size: Vector2) -> float:
	var low := _MIN_DISTANCE
	var high := _MAX_DISTANCE
	for step in 40:
		var mid := (low + high) * 0.5
		var extent := _ndc_extent(corners, focus - forward * mid, forward, right, up, tan_h, tan_v)
		var size: Vector2 = extent[1] - extent[0]
		if extent[2] or size.x > target_size.x or size.y > target_size.y:
			low = mid
		else:
			high = mid
	return high


## Returns [min: Vector2, max: Vector2, any_point_behind: bool] in NDC.
func _ndc_extent(corners: Array[Vector3], cam_pos: Vector3, forward: Vector3, right: Vector3, up: Vector3,
		tan_h: float, tan_v: float) -> Array:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var behind := false
	for corner in corners:
		var rel := corner - cam_pos
		var depth := rel.dot(forward)
		if depth <= 0.1:
			behind = true
			continue
		var ndc := Vector2(rel.dot(right) / (depth * tan_h), rel.dot(up) / (depth * tan_v))
		lo = Vector2(minf(lo.x, ndc.x), minf(lo.y, ndc.y))
		hi = Vector2(maxf(hi.x, ndc.x), maxf(hi.y, ndc.y))
	return [lo, hi, behind]
