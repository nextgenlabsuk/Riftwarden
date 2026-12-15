class_name ProjectileMotion
extends RefCounted
## Ballistic flight used by attack effects: constant horizontal speed with
## constant gravity, so the path is a true parabola. arc is the apex height
## above the straight line from start to end (0 = straight).


## Position at t (0..1) of a flight from a to b with the given apex height.
static func point(a: Vector3, b: Vector3, arc: float, t: float) -> Vector3:
	return a.lerp(b, t) + Vector3(0, 4.0 * arc * t * (1.0 - t), 0)


## Vertical speed (per unit of t) at t: positive rising, negative falling.
static func vertical_speed(a: Vector3, b: Vector3, arc: float, t: float) -> float:
	return (b.y - a.y) + 4.0 * arc * (1.0 - 2.0 * t)
