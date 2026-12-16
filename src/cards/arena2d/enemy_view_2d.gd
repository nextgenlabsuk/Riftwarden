class_name EnemyView2D
extends Node2D
## An enemy walking the ArenaMap road, with a health bar and tints for its
## statuses (poison, bleed, slow, haste, stun, mark).
##
## Enemies with 8-direction art (EnemyArt: the Stage 1 roster) draw the sheet
## frame for their facing (EnemyFacing) over a soft ground shadow, and
## animate by state: a walking bob, a lunge or recoil per attack, stars and a
## grey tint when stunned, and a sink-and-fade when dying. Hovering enemies
## float above a smaller shadow. Other enemies are still drawn as round
## bodies coloured by figure family.

const RADIUS: Dictionary = {"normal": 17.0, "elite": 21.0, "saboteur": 17.0, "miniboss": 26.0, "boss": 36.0}
## On-map scale of the 160 px atlas cells, per enemy type.
const SPRITE_SCALE: Dictionary = {"gear_grunt": 0.68, "spore_spitter": 0.66, "rift_creeper": 0.62, "bell_wraith": 0.7, "rust_juggernaut": 0.9}
## Pixels the feet sit below the road's centre line.
const FEET_OFFSET := 14.0
const HOVER_HEIGHT := 14.0
const INK := Color("#2b241b")
## Screen angle of each EnemyFacing.Dir (0 = east, 90 = south).
const FACING_DEGREES: Array[float] = [90.0, 45.0, 0.0, -45.0, -90.0, -135.0, 180.0, 135.0]

var enemy_id: int = 0
var kind: String = "normal"
var type_id: String = ""
var facing: EnemyFacing.Dir = EnemyFacing.Dir.DOWN
var state: CardEnemy.State = CardEnemy.State.WALKING
var hovers: bool = false

var _base: Color = Color.WHITE
var _tint: Color = Color.WHITE
var _health: float = 1.0
var _stunned: bool = false
var _marked: bool = false
var _hasted: bool = false
var _walk: float = 0.0
var _time: float = 0.0
## Attack pose: offset along the facing, set by a tween in play_attack().
var lunge: float = 0.0
var _sprite: bool = false
## False for the approach preview figures (no health bar).
var show_health: bool = true


func setup(enemy: CardEnemy) -> EnemyView2D:
	enemy_id = enemy.enemy_id
	kind = enemy.kind
	type_id = enemy.type_id
	hovers = enemy.hovers
	name = "Enemy_%d" % enemy.enemy_id
	_sprite = EnemyArt.has(type_id)
	var family := CardEnemyView.figure_family(type_id, kind)
	_base = Color.WHITE if _sprite else Color(CardEnemyView.FAMILY_COLORS.get(family, (CardEnemyView.KIND_LOOKS.get(kind, CardEnemyView.KIND_LOOKS["normal"]) as Array)[0]))
	_tint = _base
	return self


## A preview figure walking the approach path (ApproachScenery): no battle
## enemy behind it, so no health bar.
func setup_preview(enemy_type: String, enemy_kind: String, hovering: bool) -> EnemyView2D:
	enemy_id = 0
	kind = enemy_kind
	type_id = enemy_type
	hovers = hovering
	show_health = false
	_sprite = EnemyArt.has(type_id)
	var family := CardEnemyView.figure_family(type_id, kind)
	_base = Color.WHITE if _sprite else Color(CardEnemyView.FAMILY_COLORS.get(family, (CardEnemyView.KIND_LOOKS.get(kind, CardEnemyView.KIND_LOOKS["normal"]) as Array)[0]))
	_tint = _base
	queue_redraw()
	return self


## Moves a preview figure, bobbing and turning like a walking enemy.
func walk_to(at: Vector2, heading: Vector2) -> void:
	if at.distance_to(position) > 0.05:
		_walk += 0.35
	position = at
	facing = EnemyFacing.from_vector(heading, facing)
	queue_redraw()


func has_sprite() -> bool:
	return _sprite


func radius() -> float:
	return float(RADIUS.get(kind, 17.0))


func sprite_scale() -> float:
	return float(SPRITE_SCALE.get(type_id, 0.6))


## Height of the drawn figure above its feet, for the health bar.
func figure_height() -> float:
	if _sprite:
		return EnemyArt.baseline() * sprite_scale() * 0.82 + (HOVER_HEIGHT if hovers else 0.0)
	return radius()


func sync(enemy: CardEnemy, at: Vector2, heading: Vector2 = Vector2.ZERO) -> void:
	if at != position:
		_walk += 0.35 * (1.6 if type_id == "rift_creeper" else 1.0)
	position = at
	facing = EnemyFacing.from_vector(heading, facing)
	state = enemy.state()
	var tint := _base
	if not enemy.poisons.is_empty():
		tint = tint.lerp(Color(0.45, 1.0, 0.3), 0.45)
	if not enemy.bleeds.is_empty():
		tint = tint.lerp(Color(1.0, 0.15, 0.15), 0.4)
	if enemy.slow_percent() > 0.0:
		tint = tint.lerp(Color(0.55, 0.85, 1.0), 0.4)
	if enemy.amp_stacks > 0:
		tint = tint.lerp(Color(0.85, 0.4, 1.0), 0.3)
	if _sprite and enemy.is_stunned():
		tint = tint.lerp(Color(0.55, 0.55, 0.6), 0.45)
	_tint = tint
	_health = clampf(enemy.hp / maxf(enemy.max_hp, 0.001), 0.0, 1.0)
	_stunned = enemy.is_stunned()
	_marked = enemy.marked_by != 0
	_hasted = enemy.speed_buff() > 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _sprite and (hovers or _stunned):
		queue_redraw()


## A strike toward the facing: a quick lunge for melee, a recoil for ranged.
func play_attack(style: String) -> void:
	var reach := -6.0 if style == CardEnemy.ATTACK_RANGED else (16.0 if style == CardEnemy.ATTACK_SLAM else 10.0)
	var tween := create_tween()
	tween.tween_property(self, "lunge", reach, 0.09)
	tween.tween_property(self, "lunge", 0.0, 0.2)
	tween.tween_callback(queue_redraw)


func play_death() -> void:
	state = CardEnemy.State.DYING
	var tween := create_tween()
	if _sprite:
		tween.set_parallel()
		tween.tween_property(self, "scale", Vector2(1.15, 0.35), 0.35)
		tween.tween_property(self, "modulate", Color(1.0, 0.55, 0.45, 0.0), 0.35)
		tween.tween_property(self, "rotation", 0.25 if facing >= EnemyFacing.Dir.UP else -0.25, 0.35)
		tween.chain().tween_callback(queue_free)
	else:
		tween.tween_property(self, "scale", Vector2(1.5, 0.1), 0.18)
		tween.tween_callback(queue_free)


func _draw() -> void:
	if _sprite:
		_draw_sprite()
	else:
		_draw_body()


func _facing_vector() -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(FACING_DEGREES[facing]))


func _draw_sprite() -> void:
	var s := sprite_scale()
	var feet := Vector2(0, FEET_OFFSET)
	var lift := 0.0
	var squash := 1.0
	if hovers:
		lift = HOVER_HEIGHT + sin(_time * 2.4 + enemy_id) * 4.0
	elif state == CardEnemy.State.WALKING:
		lift = absf(sin(_walk)) * 3.0
		squash = 1.0 - absf(cos(_walk)) * 0.03
	var push := _facing_vector() * lunge
	# Soft ground shadow: smaller and lighter under a hovering enemy.
	var shadow_w := EnemyArt.cell() * s * (0.26 if hovers else 0.34)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, shadow_w, Color(0, 0, 0, 0.16 if hovers else 0.26))
	draw_circle(Vector2.ZERO, shadow_w * 0.62, Color(0, 0, 0, 0.12))
	draw_set_transform(Vector2.ZERO)
	var frame := EnemyArt.frame(type_id, facing)
	var src: Rect2 = frame["rect"]
	var size := src.size * s
	var top_left := feet + push + Vector2(-size.x * 0.5, -EnemyArt.baseline() * s * squash - lift)
	var dest := Rect2(top_left, Vector2(size.x, size.y * squash))
	if bool(frame["flip_h"]):
		draw_set_transform(Vector2(top_left.x * 2.0 + size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
	draw_texture_rect_region(EnemyArt.texture(), dest, src, _tint)
	draw_set_transform(Vector2.ZERO)
	var head := feet + Vector2(0, -figure_height())
	if _hasted:
		for i in 3:
			var y := head.y + 18.0 + i * 9.0
			draw_line(Vector2(-size.x * 0.42, y), Vector2(-size.x * 0.42 - 10.0, y), Color(0.85, 0.6, 1.0, 0.8), 2.0)
	if _stunned:
		for i in 3:
			var a := _time * 4.0 + i * TAU / 3.0
			draw_circle(head + Vector2(cos(a) * 14.0, sin(a) * 5.0 - 4.0), 3.5, Color(1.0, 0.85, 0.3))
	if _marked:
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, shadow_w + 6.0, 0, TAU, 24, Color(0.85, 0.4, 1.0), 4.0)
		draw_set_transform(Vector2.ZERO)
	_draw_health_bar(head.y - 10.0, maxf(size.x * 0.5, 34.0))


func _draw_body() -> void:
	var r := radius()
	var bob := Vector2(0, -absf(sin(_walk)) * 3.0) + _facing_vector() * lunge
	draw_circle(Vector2(0, r * 0.75), r * 0.8, Color(0, 0, 0, 0.18))
	draw_circle(bob, r + 3.0, INK)
	draw_circle(bob, r, _tint)
	draw_circle(bob + Vector2(-r * 0.35, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(bob + Vector2(r * 0.35, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(bob + Vector2(-r * 0.3, -r * 0.15), r * 0.1, INK)
	draw_circle(bob + Vector2(r * 0.4, -r * 0.15), r * 0.1, INK)
	if kind == "boss":
		for i in 3:
			var x := (i - 1) * r * 0.45
			draw_colored_polygon(PackedVector2Array([bob + Vector2(x - 7, -r + 2), bob + Vector2(x, -r - 12), bob + Vector2(x + 7, -r + 2)]), Color("#ffd23f"))
	if _stunned:
		draw_arc(bob + Vector2(0, -r - 6), r * 0.6, 0, TAU, 16, Color(1.0, 0.85, 0.3), 3.0)
	if _marked:
		draw_arc(bob, r + 7.0, 0, TAU, 24, Color(0.85, 0.4, 1.0), 3.0)
	_draw_health_bar(-r - 16.0, maxf(r * 2.2, 34.0))


func _draw_health_bar(y: float, width: float) -> void:
	if not show_health:
		return
	var bar := Rect2(-width * 0.5, y, width, 7.0)
	draw_rect(bar.grow(2.0), INK, true)
	draw_rect(bar, Color("#5a1d1d"), true)
	var fill := Color("#e5484d") if kind == "boss" else (Color("#ffb347") if kind == "miniboss" else Color("#7ed957"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _health, bar.size.y)), fill, true)
