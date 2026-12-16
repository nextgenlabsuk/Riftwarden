class_name SquadMember
extends Control
## One unit of the Home courtyard squad. Draws the unit standing with its
## feet on `feet` (in its parent's coordinates) at `height` px tall, with a
## ground shadow and a slow idle breath. A tap plays a short hop and emits
## `pressed`; only the body (an ellipse inside the sprite) takes the tap, so
## overlapping neighbours stay easy to hit.
##
## Art, best first: the Home pose (UnitArt.hero), the painted "down" view,
## the 8-direction "down" view, then the card portrait.

signal pressed(card_id: String)

var card_id: String = ""
var still: bool = false
var feet: Vector2 = Vector2.ZERO
var height: float = 200.0
## Vertical hop offset in px (negative is up), animated on tap.
var hop: float = 0.0:
	set(value):
		hop = value
		queue_redraw()

var _texture: Texture2D
var _source: String = ""
var _time: float = 0.0


func setup(id: String, reduce_motion: bool, phase: float = 0.0) -> SquadMember:
	card_id = id
	still = reduce_motion
	_time = phase
	name = "Squad_" + id
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pick_art()
	return self


func art_source() -> String:
	return _source


func _pick_art() -> void:
	_texture = UnitArt.hero(card_id)
	_source = "hero"
	if _texture == null:
		_texture = UnitArt.texture(card_id, "down")
		_source = "down"
	if _texture == null:
		_texture = UnitArt.texture_8(card_id, "down")
		_source = "down8"
	if _texture == null:
		_texture = CardPortraits.get_portrait(card_id)
		_source = "portrait"
	if _texture == null:
		_source = ""


## Places the node over the sprite: feet at `at`, `tall` px high.
func place(at: Vector2, tall: float) -> void:
	feet = at
	height = tall
	var rect := _sprite_rect()
	position = feet + rect.position
	size = rect.size
	queue_redraw()


## The sprite's rect relative to the feet (before hop and breath).
func _sprite_rect() -> Rect2:
	if _texture == null:
		return Rect2(Vector2(-height * 0.3, -height), Vector2(height * 0.6, height))
	var s := _texture.get_size()
	match _source:
		"hero":
			var w := s.x * height / s.y
			return Rect2(Vector2(-w * 0.5, -height), Vector2(w, height))
		"down":
			# CANVAS square, figure ~360 px tall with its feet on BASELINE.
			var k := height / 360.0
			return Rect2(Vector2(-UnitArt.CANVAS * 0.5, -UnitArt.BASELINE) * k, Vector2(UnitArt.CANVAS, UnitArt.CANVAS) * k)
		"down8":
			var k8 := height / 200.0
			return Rect2(Vector2(-UnitArt.CANVAS8 * 0.5, -UnitArt.BASELINE8) * k8, Vector2(UnitArt.CANVAS8, UnitArt.CANVAS8) * k8)
	var side := height * 0.8
	return Rect2(Vector2(-side * 0.5, -side - 8), Vector2(side, side))


## Taps land on the body only: an ellipse filling the middle of the sprite.
func _has_point(point: Vector2) -> bool:
	var body := _body_rect()
	var c := body.get_center()
	var r := body.size * 0.5
	if r.x <= 0.0 or r.y <= 0.0:
		return false
	var d := (point - c) / r
	return d.length_squared() <= 1.0


func _body_rect() -> Rect2:
	var local_feet := feet - position
	var w := minf(size.x * 0.8, height * 0.9)
	return Rect2(Vector2(local_feet.x - w * 0.5, local_feet.y - height * 0.95), Vector2(w, height * 0.95))


func _gui_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.button_index == MOUSE_BUTTON_LEFT and not tap.pressed:
		accept_event()
		jump()
		pressed.emit(card_id)
	var touch := event as InputEventScreenTouch
	if touch != null and not touch.pressed:
		accept_event()


## A quick hop with a squash on landing (skipped with reduce motion).
func jump() -> void:
	if still:
		return
	var tween := create_tween()
	tween.tween_property(self, "hop", -height * 0.14, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "hop", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var local_feet := feet - position
	# Ground shadow shrinks while the unit is in the air.
	var lift := clampf(-hop / maxf(height * 0.14, 1.0), 0.0, 1.0)
	var shadow_w := height * (0.34 if _source != "hero" else 0.3) * (1.0 - lift * 0.3)
	_ellipse(local_feet + Vector2(0, -2), Vector2(shadow_w, shadow_w * 0.22), Color(0.05, 0.04, 0.03, 0.38 * (1.0 - lift * 0.4)))
	if _texture == null:
		return
	var breath := 0.0 if still else sin(_time * 2.1)
	var rect := _sprite_rect()
	var sy := 1.0 + breath * 0.014
	var sx := 1.0 - breath * 0.008
	var drawn := Rect2(Vector2(rect.position.x * sx, rect.position.y * sy), Vector2(rect.size.x * sx, rect.size.y * sy))
	drawn.position += local_feet + Vector2(0, hop)
	if _source == "portrait":
		draw_circle(drawn.get_center(), drawn.size.x * 0.5, Color(MenuTheme.INK, 0.45))
	draw_texture_rect(_texture, drawn, false)


func _ellipse(c: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		points.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)
