class_name EnemyFacing
extends RefCounted
## 8-way facing for enemies walking the arena road (Stage 1 enemy spec).
##
## Each step the enemy faces the next waypoint: dx, dy from where it stands to
## that waypoint give an angle in degrees (0 = east, 90 = south, because
## screen y grows downwards), and the angle picks one of eight 45° sectors:
##
##   [337.5, 22.5)  RIGHT        [157.5, 202.5) LEFT
##   [22.5, 67.5)   DOWN_RIGHT   [202.5, 247.5) UP_LEFT
##   [67.5, 112.5)  DOWN         [247.5, 292.5) UP
##   [112.5, 157.5) DOWN_LEFT    [292.5, 337.5) UP_RIGHT
##
## Near a corner the heading blends into the next leg, so an enemy turning
## from UP to RIGHT shows UP_RIGHT for a moment instead of snapping.
##
## Dir values double as the sprite-sheet column (see EnemyArt): the sheet's
## columns run DOWN, DOWN_RIGHT, RIGHT, UP_RIGHT, UP, UP_LEFT, LEFT,
## DOWN_LEFT, the same order as UnitArt.DIRECTIONS_8.

enum Dir { DOWN, DOWN_RIGHT, RIGHT, UP_RIGHT, UP, UP_LEFT, LEFT, DOWN_LEFT }

const NAMES: Array[String] = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
## Compass sector (0 = east, counting clockwise on screen) -> Dir.
const SECTOR_TO_DIR: Array[Dir] = [Dir.RIGHT, Dir.DOWN_RIGHT, Dir.DOWN, Dir.DOWN_LEFT, Dir.LEFT, Dir.UP_LEFT, Dir.UP, Dir.UP_RIGHT]
## The mirror image of each direction (used when a sheet lacks a column).
const MIRROR: Array[Dir] = [Dir.DOWN, Dir.DOWN_LEFT, Dir.LEFT, Dir.UP_LEFT, Dir.UP, Dir.UP_RIGHT, Dir.RIGHT, Dir.DOWN_RIGHT]


## (atan2(dy, dx) in degrees + 360) % 360, as in the spec.
static func angle_deg(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return fmod(rad_to_deg(atan2(d.y, d.x)) + 360.0, 360.0)


static func from_angle(angle: float) -> Dir:
	var sector := int(floor(fposmod(angle + 22.5, 360.0) / 45.0)) % 8
	return SECTOR_TO_DIR[sector]


## The direction of a screen-space vector; `fallback` when it is zero.
static func from_vector(v: Vector2, fallback: Dir = Dir.DOWN) -> Dir:
	if v.length_squared() < 0.000001:
		return fallback
	return from_angle(angle_deg(Vector2.ZERO, v))


static func dir_name(dir: Dir) -> String:
	return NAMES[dir]


## Where an enemy `distance` pixels along the waypoint path stands.
static func point_on_path(waypoints: PackedVector2Array, distance: float) -> Vector2:
	if waypoints.is_empty():
		return Vector2.ZERO
	var left := maxf(distance, 0.0)
	for i in waypoints.size() - 1:
		var leg := waypoints[i].distance_to(waypoints[i + 1])
		if left <= leg:
			return waypoints[i].lerp(waypoints[i + 1], left / maxf(leg, 0.0001))
		left -= leg
	return waypoints[waypoints.size() - 1]


## Index of the waypoint the enemy is heading for (1..size-1).
static func next_waypoint_index(waypoints: PackedVector2Array, distance: float) -> int:
	var left := maxf(distance, 0.0)
	for i in waypoints.size() - 1:
		var leg := waypoints[i].distance_to(waypoints[i + 1])
		if left < leg:
			return i + 1
		left -= leg
	return waypoints.size() - 1


## The movement vector toward the next waypoint. Within `corner` pixels of
## that waypoint it turns gradually toward the leg after it.
static func heading_on_path(waypoints: PackedVector2Array, distance: float, corner: float = 40.0) -> Vector2:
	if waypoints.size() < 2:
		return Vector2.DOWN
	var next := next_waypoint_index(waypoints, distance)
	var here := point_on_path(waypoints, distance)
	var to_next := waypoints[next] - here
	if to_next.length_squared() < 0.0001:
		to_next = waypoints[next] - waypoints[next - 1]
	var heading := to_next.normalized()
	if next + 1 < waypoints.size() and corner > 0.0:
		var remaining := here.distance_to(waypoints[next])
		if remaining < corner:
			var after := (waypoints[next + 1] - waypoints[next]).normalized()
			var t := 1.0 - remaining / corner
			heading = heading.lerp(after, t * 0.5)
	return heading
