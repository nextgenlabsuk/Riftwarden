class_name EnemyView2D
extends Node2D
## An enemy walking the ArenaMap road: a round body sized by kind and
## coloured by figure family, a health bar, and tints for its statuses
## (poison, bleed, slow, stun ring, mark).

const RADIUS: Dictionary = {"normal": 17.0, "elite": 21.0, "saboteur": 17.0, "miniboss": 26.0, "boss": 36.0}

var enemy_id: int = 0
var kind: String = "normal"
var type_id: String = ""

var _base: Color = Color.WHITE
var _tint: Color = Color.WHITE
var _health: float = 1.0
var _stunned: bool = false
var _marked: bool = false
var _walk: float = 0.0


func setup(enemy: CardEnemy) -> EnemyView2D:
	enemy_id = enemy.enemy_id
	kind = enemy.kind
	type_id = enemy.type_id
	name = "Enemy_%d" % enemy.enemy_id
	var family := CardEnemyView.figure_family(type_id, kind)
	_base = Color(CardEnemyView.FAMILY_COLORS.get(family, (CardEnemyView.KIND_LOOKS.get(kind, CardEnemyView.KIND_LOOKS["normal"]) as Array)[0]))
	_tint = _base
	return self


func radius() -> float:
	return float(RADIUS.get(kind, 17.0))


func sync(enemy: CardEnemy, at: Vector2) -> void:
	if at != position:
		_walk += 0.35
	position = at
	var tint := _base
	if not enemy.poisons.is_empty():
		tint = tint.lerp(Color(0.45, 1.0, 0.3), 0.45)
	if not enemy.bleeds.is_empty():
		tint = tint.lerp(Color(1.0, 0.15, 0.15), 0.4)
	if enemy.slow_percent() > 0.0:
		tint = tint.lerp(Color(0.55, 0.85, 1.0), 0.4)
	if enemy.amp_stacks > 0:
		tint = tint.lerp(Color(0.85, 0.4, 1.0), 0.3)
	_tint = tint
	_health = clampf(enemy.hp / maxf(enemy.max_hp, 0.001), 0.0, 1.0)
	_stunned = enemy.is_stunned()
	_marked = enemy.marked_by != 0
	queue_redraw()


func play_death() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.5, 0.1), 0.18)
	tween.tween_callback(queue_free)


func _draw() -> void:
	var r := radius()
	var bob := Vector2(0, -absf(sin(_walk)) * 3.0)
	var ink := Color("#2b241b")
	draw_circle(Vector2(0, r * 0.75), r * 0.8, Color(0, 0, 0, 0.18))
	draw_circle(bob, r + 3.0, ink)
	draw_circle(bob, r, _tint)
	draw_circle(bob + Vector2(-r * 0.35, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(bob + Vector2(r * 0.35, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(bob + Vector2(-r * 0.3, -r * 0.15), r * 0.1, ink)
	draw_circle(bob + Vector2(r * 0.4, -r * 0.15), r * 0.1, ink)
	if kind == "boss":
		for i in 3:
			var x := (i - 1) * r * 0.45
			draw_colored_polygon(PackedVector2Array([bob + Vector2(x - 7, -r + 2), bob + Vector2(x, -r - 12), bob + Vector2(x + 7, -r + 2)]), Color("#ffd23f"))
	if _stunned:
		draw_arc(bob + Vector2(0, -r - 6), r * 0.6, 0, TAU, 16, Color(1.0, 0.85, 0.3), 3.0)
	if _marked:
		draw_arc(bob, r + 7.0, 0, TAU, 24, Color(0.85, 0.4, 1.0), 3.0)
	var width := maxf(r * 2.2, 34.0)
	var bar := Rect2(-width * 0.5, -r - 16.0, width, 7.0)
	draw_rect(bar.grow(2.0), ink, true)
	draw_rect(bar, Color("#5a1d1d"), true)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _health, bar.size.y)), Color("#e5484d") if kind == "boss" else Color("#7ed957"), true)
