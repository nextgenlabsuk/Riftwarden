class_name UnitView2D
extends Node2D
## A unit on an ArenaMap slot. Units with painted art stand on the tile as a
## full-body sprite: the 8-direction views when the unit has them (it turns
## to face each target, then back toward the camera), else the Home squad
## pose or the painted "down" view, mirrored to face left or right. It has a
## ground shadow and faction ring at the feet, an idle breath, a turn to face
## whatever they shoot, a lunge with squash and stretch on each attack and a
## wobble while stunned. Units without painted art keep the round card
## portrait. The merge-rank badge (RankBadge tiers) sits on the tile corner,
## and glow rings show the selected and merge-twin states.

const SIZE := 96.0
## Full-body height and the feet's drop below the slot centre, in px for the
## standard 112 px tile.
const BODY_HEIGHT := 128.0
const FEET_DROP := 40.0

var unit_id: int = 0
var card_id: String = ""
var faction: String = ""
var rank: int = 1
var selected: bool = false
var twin: bool = false
var stunned: bool = false
## -1 faces left (mirrored), 1 faces right / the camera.
var facing: float = 1.0
## Attack lunge 0..1 (animated), and the direction of the lunge.
var kick: float = 0.0:
	set(value):
		kick = value
		queue_redraw()

var _portrait: Texture2D
var _body: Texture2D
var _body_kind: String = ""
## Current 8-direction view (UnitArt.DIRECTIONS_8) when the unit has them.
var direction: String = "down"
var _views_8: Dictionary = {}
var _face_timer: float = 0.0
## Seconds a unit keeps looking at its last target before turning back.
const FACE_HOLD := 1.6
var _pulse: float = 0.0
var _time: float = 0.0
var _kick_dir: Vector2 = Vector2.UP


func setup(unit: CardUnit) -> UnitView2D:
	unit_id = unit.unit_id
	card_id = unit.card_id
	faction = str(unit.card.get("faction", ""))
	rank = unit.merge_rank
	name = "Unit_%d" % unit.unit_id
	_portrait = CardPortraits.get_portrait(card_id)
	if UnitArt.has_art_8(card_id):
		for view in UnitArt.DIRECTIONS_8:
			_views_8[view] = UnitArt.texture_8(card_id, view)
		_body = _views_8["down"] as Texture2D
		_body_kind = "dir8"
		_time = float(unit_id % 7) * 0.9
		return self
	_body = UnitArt.hero(card_id)
	_body_kind = "hero"
	if _body == null:
		_body = UnitArt.texture(card_id, "down")
		_body_kind = "down"
	if _body == null:
		_body_kind = ""
	_time = float(unit_id % 7) * 0.9  # neighbours breathe out of step
	return self


## True when the unit is drawn as a standing figure (not the round portrait).
func is_full_body() -> bool:
	return _body != null


func sync(unit: CardUnit, is_selected: bool, is_twin: bool, is_stunned: bool) -> void:
	if unit.merge_rank != rank or is_selected != selected or is_twin != twin or is_stunned != stunned:
		rank = unit.merge_rank
		selected = is_selected
		twin = is_twin
		stunned = is_stunned
		queue_redraw()


## Shows the 8-direction view facing `view` (no-op without 8-direction art).
func face(view: String) -> void:
	if _views_8.has(view) and view != direction:
		direction = view
		_body = _views_8[view] as Texture2D
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _face_timer > 0.0:
		_face_timer -= delta
		if _face_timer <= 0.0:
			face("down")
	if twin:
		_pulse = fmod(_pulse + delta * 4.0, TAU)
	if twin or _body != null or stunned:
		queue_redraw()


func get_rank_text() -> String:
	return str(rank)


func play_summon() -> void:
	scale = Vector2(0.2, 0.2)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_merge_in() -> void:
	scale = Vector2(1.35, 1.35)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func play_remove() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(0.1, 0.1), 0.15)
	tween.tween_callback(queue_free)


## Turns toward the target and lunges at it.
func play_attack(toward: Vector2) -> void:
	var aim := toward - global_position
	if not _views_8.is_empty():
		face(UnitArt.direction_8(aim))
		_face_timer = FACE_HOLD
	elif absf(aim.x) > 4.0:
		facing = signf(aim.x)
	_kick_dir = aim.normalized() if aim.length() > 0.1 else Vector2.UP
	var tween := create_tween()
	tween.tween_property(self, "kick", 1.0, 0.06).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "kick", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _draw() -> void:
	if _body != null:
		_draw_figure()
	else:
		_draw_disc()
	_draw_badge(Vector2(SIZE * 0.5 - 14.0, SIZE * 0.5 - 14.0))


func _draw_figure() -> void:
	var colour := MenuTheme.faction_color(faction)
	var feet := Vector2(0, FEET_DROP)
	# Selection and merge-twin rings, then the faction ring and shadow.
	if twin:
		_ellipse(feet, Vector2(46, 15) * (1.0 + sin(_pulse) * 0.05), Color(1.0, 0.85, 0.3, 0.8))
	if selected:
		_ellipse(feet, Vector2(48, 16), Color("#57c4e5"))
	_ellipse(feet, Vector2(40, 12), Color(colour.darkened(0.2), 0.85))
	_ellipse(feet, Vector2(34, 9), Color(0.05, 0.04, 0.03, 0.45))
	var breath := sin(_time * 2.3)
	var wobble := sin(_time * 18.0) * 3.0 if stunned else 0.0
	# Lunge toward the target with a squash, then settle.
	var lunge := _kick_dir * 10.0 * kick
	var sx := (1.0 + 0.06 * kick - 0.008 * breath) * facing
	var sy := 1.0 - 0.08 * kick + 0.016 * breath
	var size := _body_size()
	draw_set_transform(feet + lunge + Vector2(wobble, 0), 0.0, Vector2(sx, sy))
	var rect := Rect2(Vector2(-size.x * 0.5, -size.y), size)
	if _body_kind == "dir8":
		# CANVAS8 square, figure ~200 px tall with its feet on BASELINE8.
		var k8 := BODY_HEIGHT / 200.0
		rect = Rect2(Vector2(-UnitArt.CANVAS8 * 0.5, -UnitArt.BASELINE8) * k8, Vector2(UnitArt.CANVAS8, UnitArt.CANVAS8) * k8)
	elif _body_kind == "down":
		# CANVAS square with the figure (~360 px tall) standing on BASELINE.
		var k := BODY_HEIGHT / 360.0
		rect = Rect2(Vector2(-UnitArt.CANVAS * 0.5, -UnitArt.BASELINE) * k, Vector2(UnitArt.CANVAS, UnitArt.CANVAS) * k)
	var tint := Color(1.0, 0.75, 0.5) if stunned else Color.WHITE
	draw_texture_rect(_body, rect, false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _body_size() -> Vector2:
	var s := _body.get_size()
	var h := BODY_HEIGHT
	# Wide figures (the hound) are kept within the tile.
	var w := s.x * h / s.y
	if w > SIZE * 1.25:
		w = SIZE * 1.25
		h = s.y * w / s.x
	return Vector2(w, h)


func _draw_disc() -> void:
	var r := SIZE * 0.5
	var colour := MenuTheme.faction_color(faction)
	if twin:
		draw_circle(Vector2.ZERO, r + 6.0 + sin(_pulse) * 2.0, Color(1.0, 0.85, 0.3, 0.75))
	if selected:
		draw_circle(Vector2.ZERO, r + 7.0, Color("#57c4e5"))
	var lunge := _kick_dir * 8.0 * kick
	draw_circle(lunge, r, Color("#2b241b"))
	draw_circle(lunge, r - 3.0, colour)
	if _portrait != null:
		draw_texture_rect(_portrait, Rect2(lunge + Vector2(-r + 4.0, -r + 2.0), Vector2(SIZE - 8.0, SIZE - 8.0)), false)
	else:
		draw_string(ThemeDB.fallback_font, Vector2(-r, 10), card_id.get_slice("_", 1).capitalize(),
			HORIZONTAL_ALIGNMENT_CENTER, SIZE, 18, Color.WHITE)
	if stunned:
		draw_circle(Vector2.ZERO, r - 3.0, Color(1.0, 0.6, 0.15, 0.4))


func _draw_badge(at: Vector2) -> void:
	var tier := RankBadge.tier_color(rank)
	draw_circle(at, 17.0, Color("#2b241b"))
	draw_circle(at, 14.0, tier)
	var font := ThemeDB.fallback_font
	draw_string_outline(font, at + Vector2(-17, 7), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, 4, Color("#2b241b"))
	draw_string(font, at + Vector2(-17, 7), str(rank), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, Color.WHITE)


func _ellipse(c: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)
