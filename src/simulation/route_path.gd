class_name RoutePath
extends RefCounted
## A route as a polyline with arc-length sampling. Enemies store only the
## distance travelled; their position is sampled from the route.

var points: PackedVector3Array
var length: float = 0.0

var _cumulative: PackedFloat32Array


func _init(p_points: PackedVector3Array) -> void:
	assert(p_points.size() >= 2, "A route needs at least two points")
	points = p_points
	_cumulative = PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		_cumulative.append(length)


## Position after travelling the given distance (clamped to the route).
func sample(distance: float) -> Vector3:
	if distance <= 0.0:
		return points[0]
	if distance >= length:
		return points[points.size() - 1]
	var segment := _cumulative.bsearch(distance) - 1
	segment = clampi(segment, 0, points.size() - 2)
	var seg_start := _cumulative[segment]
	var seg_length := _cumulative[segment + 1] - seg_start
	var t := 0.0 if seg_length <= 0.0 else (distance - seg_start) / seg_length
	return points[segment].lerp(points[segment + 1], t)


## Unit direction of travel at the given distance.
func direction_at(distance: float) -> Vector3:
	var a := sample(distance)
	var b := sample(minf(distance + 0.1, length))
	if a.is_equal_approx(b):
		return (points[points.size() - 1] - points[points.size() - 2]).normalized()
	return (b - a).normalized()
