class_name ArenaFx2D
extends Node2D
## 2D battle effects over the ArenaMap: projectiles, bursts, floating text,
## beams, plus the persistent marks the board shows each frame (star and
## ward tiles, stunned and webbed tiles, tethers and road hazards).

## Persistent marks, replaced every sync: [{"at": Vector2, "r": float, "color": Color, "fill": bool}]
var rings: Array[Dictionary] = []
## [{"a": Vector2, "b": Vector2, "color": Color}]
var lines: Array[Dictionary] = []

var _spin: float = 0.0


func set_marks(new_rings: Array[Dictionary], new_lines: Array[Dictionary]) -> void:
	rings = new_rings
	lines = new_lines
	queue_redraw()


func _process(delta: float) -> void:
	_spin = fmod(_spin + delta * 1.5, TAU)
	if not rings.is_empty() or not lines.is_empty():
		queue_redraw()


func _draw() -> void:
	for ring in rings:
		var at: Vector2 = ring["at"]
		var r: float = ring["r"]
		var colour: Color = ring["color"]
		if bool(ring.get("fill", false)):
			draw_circle(at, r, colour)
		else:
			draw_arc(at, r, _spin, _spin + TAU * 0.8, 24, colour, 4.0)
	for line in lines:
		draw_line(line["a"] as Vector2, line["b"] as Vector2, line["color"] as Color, 3.0)


## Plays the full 2D visual for a basic attack of UnitLook `kind`.
func attack(kind: String, from: Vector2, to: Vector2, colour: Color, crit: bool = false) -> void:
	AttackFx2D.spawn(self, kind, from, to, colour, crit)


## A glowing ball flying from `from` to `to`; `arc` lifts it into a lob.
func projectile(from: Vector2, to: Vector2, colour: Color, arc: float = 0.0, size: float = 7.0) -> Node2D:
	var dot := _Shape.new()
	dot.radius = size
	dot.colour = colour
	dot.position = from
	add_child(dot)
	var duration := clampf(from.distance_to(to) / 900.0, 0.08, 0.35)
	var tween := dot.create_tween()
	tween.tween_method(func(t: float) -> void:
		dot.position = from.lerp(to, t) + Vector2(0, -sin(t * PI) * arc), 0.0, 1.0, duration)
	tween.tween_callback(dot.queue_free)
	return dot


## An expanding, fading ring.
func burst(at: Vector2, radius: float, colour: Color) -> void:
	var ring := _Shape.new()
	ring.radius = radius
	ring.colour = colour
	ring.ring = true
	ring.position = at
	ring.scale = Vector2(0.3, 0.3)
	add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector2.ONE, 0.35)
	tween.tween_property(ring, "modulate:a", 0.0, 0.4)
	tween.chain().tween_callback(ring.queue_free)


## A straight beam that fades out.
func beam(a: Vector2, b: Vector2, colour: Color, lifetime: float = 0.3, width: float = 6.0) -> void:
	var node := _Shape.new()
	node.colour = colour
	node.line_to = b - a
	node.radius = width
	node.position = a
	add_child(node)
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, lifetime)
	tween.tween_callback(node.queue_free)


## A flat puddle on the ground that fades out (Spore-Spitter's toxic pool).
func pool(at: Vector2, radius: float, colour: Color, lifetime: float = 1.0) -> void:
	var node := _Shape.new()
	node.radius = radius
	node.colour = colour
	node.flat = true
	node.position = at
	add_child(node)
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, lifetime).set_delay(lifetime * 0.4)
	tween.tween_callback(node.queue_free)


## Shakes the camera for a moment (Rust Juggernaut's slam).
func shake(camera: Camera2D, strength: float = 4.0) -> void:
	var tween := camera.create_tween()
	for i in 4:
		var push := Vector2(strength if i % 2 == 0 else -strength, strength * 0.5 if i < 2 else -strength * 0.5)
		tween.tween_property(camera, "offset", push * (1.0 - i * 0.2), 0.03)
	tween.tween_property(camera, "offset", Vector2.ZERO, 0.04)


## Captions still rising (Label nodes), so a new one never lands on another.
var _captions: Array[Label] = []

## Most captions stacked in one spot; later ones are dropped.
const MAX_STACK := 2
const CAPTION_STEP := 26.0


## A rising caption (ability names, Miss, Crit). If it would overlap one that
## is still rising, it moves up above it; the same words over the same spot,
## or a third caption in one spot, are dropped, so busy fights never pile
## names on top of each other.
func float_text(at: Vector2, text: String, colour: Color) -> void:
	_captions = _captions.filter(func(c: Label) -> bool: return is_instance_valid(c) and not c.is_queued_for_deletion())
	var rect := Rect2(at - Vector2(110, 15), Vector2(220, 30))
	var width := clampf(text.length() * 10.0 + 16.0, 40.0, 220.0)
	var probe := Rect2(at.x - width * 0.5, rect.position.y, width, 26.0)
	var lifted := 0
	var moved := true
	while moved:
		moved = false
		for other in _captions:
			var other_width := clampf(other.text.length() * 10.0 + 16.0, 40.0, 220.0)
			var other_rect := Rect2(other.position.x + 110.0 - other_width * 0.5, other.position.y + 2.0, other_width, 26.0)
			if probe.intersects(other_rect):
				if other.text == text:
					return  # the same words are already rising here
				probe.position.y = other_rect.position.y - CAPTION_STEP
				lifted += 1
				moved = true
				break
		if lifted >= MAX_STACK:
			return
	rect.position.y = probe.position.y
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", Color("#2b241b"))
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = rect.size
	label.position = rect.position
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 36.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)
	_captions.append(label)


## Captions on screen now (tests).
func live_captions() -> Array[Label]:
	_captions = _captions.filter(func(c: Label) -> bool: return is_instance_valid(c) and not c.is_queued_for_deletion())
	return _captions


class _Shape:
	extends Node2D
	var radius: float = 6.0
	var colour: Color = Color.WHITE
	var ring: bool = false
	var flat: bool = false
	var line_to: Vector2 = Vector2.ZERO

	func _draw() -> void:
		if line_to != Vector2.ZERO:
			draw_line(Vector2.ZERO, line_to, colour, radius)
			draw_line(Vector2.ZERO, line_to, Color(1, 1, 1, 0.7), radius * 0.35)
		elif flat:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, radius, colour)
			draw_circle(Vector2(radius * 0.2, -radius * 0.1), radius * 0.4, Color(colour, colour.a * 0.8).lightened(0.3))
			draw_set_transform(Vector2.ZERO)
		elif ring:
			draw_arc(Vector2.ZERO, radius, 0, TAU, 32, colour, 5.0)
		else:
			draw_circle(Vector2.ZERO, radius + 2.0, Color("#2b241b"))
			draw_circle(Vector2.ZERO, radius, colour)
			draw_circle(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.35, Color(1, 1, 1, 0.8))
