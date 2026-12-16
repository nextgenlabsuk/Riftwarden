class_name AttackFx2D
extends RefCounted
## The 2D battlefield look of every basic attack in UnitLook. Each kind in
## UnitLook.LOOKS["attack"] gets its own read at a glance: what leaves the
## unit, how it travels and what lands on the target. Everything is drawn with
## primitives on top of the ArenaMap, in the same dark-outlined style as the
## rest of the 2D board, so no art assets are needed.
##
## Usage: AttackFx2D.spawn(fx_layer, kind, from, to, colour, crit).

## Extra size and sparkle an attack gets when it crits.
const CRIT_SCALE := 1.45


## Plays the attack `kind` from `from` to `to` as children of `host`.
static func spawn(host: Node2D, kind: String, from: Vector2, to: Vector2, colour: Color, crit: bool = false) -> void:
	var s := CRIT_SCALE if crit else 1.0
	match kind:
		"wrench_toss":
			var t := _lob(host, from, to, colour, "wrench", 11.0 * s, 70.0, 11.0)
			_after(host, t, func() -> void: _clang(host, to, colour, s))
		"cannon_volley":
			for i in 3:
				_after(host, 0.07 * i, func() -> void:
					var t := _lob(host, from, to + Vector2(randf_range(-16.0, 16.0), 0.0), colour, "shell", 11.0 * s, 84.0, 6.0)
					_after(host, t, func() -> void: _blast(host, to, colour, s)))
			_muzzle(host, from, colour, s)
		"puffball":
			var t := _lob(host, from, to, colour, "puff", 13.0 * s, 52.0, 1.6)
			_after(host, t, func() -> void: _spore_pop(host, to, colour, s))
		"spore_seed":
			var t := _lob(host, from, to, colour, "seed", 8.0 * s, 58.0, 5.0)
			_after(host, t, func() -> void: _spore_pop(host, to, colour, s * 0.9))
		"steam_puff":
			_steam(host, from, to, colour, s)
		"quill":
			for i in 3:
				_after(host, 0.05 * i, func() -> void:
					var spread := Vector2(0.0, (i - 1) * 16.0)
					_straight(host, from, to + spread, colour, "quill", 9.0 * s, 0.1, 0.0)
					_after(host, 0.1, func() -> void: _needle_hit(host, to + spread, colour, s)))
		"leaf_bolt":
			_straight(host, from, to, colour, "leaf", 10.0 * s, 0.2, 7.0, true)
			_after(host, 0.2, func() -> void: _leaf_scatter(host, to, colour, s))
		"ember":
			_straight(host, from, to, colour, "ember", 9.0 * s, 0.24, 0.0, true)
			_after(host, 0.24, func() -> void: _warm_bloom(host, to, colour, s))
		"star_dart":
			_straight(host, from, to, colour, "star", 10.0 * s, 0.16, 8.0, true)
			_after(host, 0.16, func() -> void: _twinkle(host, to, colour, s))
		"rune_bolt":
			_straight(host, from, to, colour, "rune", 10.0 * s, 0.22, 4.0, true)
			_after(host, 0.22, func() -> void: _rune_burst(host, to, colour, s))
		"golden_bolt":
			_straight(host, from, to, colour, "orb", 9.0 * s, 0.18, 0.0, true)
			_after(host, 0.18, func() -> void: _radiant(host, to, colour, s))
		"void_orb":
			_straight(host, from, to, colour, "void", 12.0 * s, 0.28, -5.0, true)
			_after(host, 0.28, func() -> void: _implode(host, to, colour, s))
		"sigil_bolt":
			_straight(host, from, to, colour, "sigil", 11.0 * s, 0.22, 6.0, true)
			_after(host, 0.22, func() -> void: _sigil_bloom(host, to, colour, s))
		"sound_ring":
			_ripple(host, from, to, colour, s)
		"sonic_wave", "sound_ring_wave":
			_shriek(host, from, to, colour, s)
		"lightning_arc":
			_fork(host, from, to, colour, s)
		"sun_lance":
			_lance(host, from, to, colour, s)
		"golden_laser":
			_beam_channel(host, from, to, colour, s)
		"pendulum_slash":
			_pendulum(host, to, colour, s)
		"claw_swipe":
			_claws(host, to, colour, s)
		_:
			_straight(host, from, to, colour, "orb", 8.0 * s, 0.18, 0.0, true)
			_after(host, 0.18, func() -> void: _flash(host, to, colour, 18.0 * s, 0.22))


# --------------------------------------------------------------------- movers

## A lobbed shot: rises on an arc, spins, and trails as it goes.
static func _lob(host: Node2D, from: Vector2, to: Vector2, colour: Color, style: String,
		size: float, arc: float, spin: float) -> float:
	var node := _spawn_shape(host, from, style, colour, size)
	node.stretch = 0.55
	var travel := clampf(from.distance_to(to) / 760.0, 0.14, 0.4)
	var step := func(t: float) -> void:
		node.position = from.lerp(to, t) + Vector2(0.0, -sin(t * PI) * arc)
		node.rotation = t * PI * 1.4
	var tween := node.create_tween()
	tween.tween_method(step, 0.0, 1.0, travel)
	tween.tween_callback(node.fade_out)
	_trail(host, node, colour, size * 0.5, travel)
	return travel


## A shot that flies straight, optionally leaving a trail.
static func _straight(host: Node2D, from: Vector2, to: Vector2, colour: Color, style: String,
		size: float, travel: float, spin: float, trail: bool = false) -> void:
	var node := _spawn_shape(host, from, style, colour, size)
	node.spin = spin
	node.stretch = 1.25
	node.rotation = (to - from).angle()
	var tween := node.create_tween()
	tween.tween_method(func(t: float) -> void: node.position = from.lerp(to, t), 0.0, 1.0, travel)
	tween.tween_callback(node.fade_out)
	if trail:
		_trail(host, node, colour, size * 0.55, travel)


## A shockwave ring that travels outward to the target and lands on it.
static func _ripple(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	for i in 3:
		_after(host, 0.08 * i, func() -> void:
			var node := _spawn_shape(host, from, "wave", colour, 4.0)
			var travel := clampf(from.distance_to(to) / 620.0, 0.12, 0.34)
			var grow := node.create_tween().set_parallel()
			grow.tween_method(func(t: float) -> void: node.position = from.lerp(to, t), 0.0, 1.0, travel)
			grow.tween_property(node, "radius", 26.0 * s, travel)
			grow.tween_property(node, "modulate:a", 0.0, travel).set_delay(travel * 0.55)
			grow.chain().tween_callback(node.queue_free)
			_after(host, travel, func() -> void: _shimmer(host, to, colour, s)))


## A wide cone of rings shoved from the unit toward its target.
static func _shriek(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	var dir := (to - from).normalized()
	for i in 4:
		_after(host, 0.05 * i, func() -> void:
			var at := from + dir * (16.0 + 26.0 * i)
			var node := _spawn_shape(host, at, "cone", colour, 16.0 * s)
			node.rotation = dir.angle()
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "radius", 46.0 * s, 0.34)
			tween.tween_property(node, "modulate:a", 0.0, 0.34).set_delay(0.1)
			tween.tween_property(node, "scale", Vector2(0.7, 1.0), 0.34)
			tween.chain().tween_callback(node.queue_free))
	_after(host, 0.3, func() -> void:
		_flash(host, to, colour, 30.0 * s, 0.3)
		_sparks(host, to, colour, 8, 150.0, s))


## A jagged bolt that snaps to the target, with a fork and a hard flash.
static func _fork(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, from, "bolt", colour, 6.0 * s)
	node.line_to = to - from
	var tween := node.create_tween()
	tween.tween_property(node, "modulate:a", 0.0, 0.22)
	tween.tween_callback(node.queue_free)
	_after(host, 0.02, func() -> void:
		_flash(host, to, colour, 24.0 * s, 0.16)
		_sparks(host, to, colour, 10, 190.0, s)
		_glow_ring(host, to, colour, 16.0 * s))


## A hot lance of light that punches straight through the target.
static func _lance(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, from, "lance", colour, 7.0 * s)
	node.line_to = to - from
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "modulate:a", 0.0, 0.2).set_delay(0.04)
	tween.tween_property(node, "radius", 12.0 * s, 0.16)
	tween.chain().tween_callback(node.queue_free)
	_after(host, 0.05, func() -> void:
		_flash(host, to, colour, 34.0 * s, 0.3)
		_sparks(host, to, colour, 9, 210.0, s))


## A sustained beam with a bright core and motes drifting up the line.
static func _beam_channel(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, from, "beam", colour, 9.0 * s)
	node.line_to = to - from
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "modulate:a", 0.0, 0.24).set_delay(0.08)
	tween.chain().tween_callback(node.queue_free)
	_after(host, 0.04, func() -> void:
		_flash(host, to, colour, 30.0 * s, 0.36)
		_motes(host, to, colour, 7, 0.4))
	_after(host, 0.14, func() -> void: _flash(host, from, colour, 22.0 * s, 0.16))
	_motes(host, from.lerp(to, 0.5), colour, 5, 0.34)


## A clockwork pendulum that swings down onto the target.
static func _pendulum(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, to + Vector2(0.0, -6.0 * s), "slash", colour, 40.0 * s)
	node.rotation = -0.6
	var tween := node.create_tween()
	tween.tween_property(node, "rotation", 0.7, 0.14)
	tween.parallel().tween_property(node, "scale", Vector2(1.1, 1.0), 0.14)
	tween.tween_property(node, "modulate:a", 0.0, 0.2)
	tween.tween_callback(node.queue_free)
	_after(host, 0.06, func() -> void:
		_gear(host, to + Vector2(-14.0, -10.0), colour, s)
		_gear(host, to + Vector2(16.0, 6.0), colour, s * 0.7))
	_after(host, 0.12, func() -> void: _sparks(host, to, colour, 8, 170.0, s))


## Three claw rakes dragged across the target.
static func _claws(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	for i in 3:
		_after(host, 0.045 * i, func() -> void:
			var node := _spawn_shape(host, to + Vector2((i - 1) * 11.0 * s, (i - 1) * -5.0 * s), "claw", colour, 30.0 * s)
			node.rotation = -0.35
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "scale", Vector2(1.15, 1.0), 0.1)
			tween.tween_property(node, "modulate:a", 0.0, 0.22).set_delay(0.06)
			tween.chain().tween_callback(node.queue_free))
	_after(host, 0.1, func() -> void:
		_sparks(host, to, colour, 9, 200.0, s)
		_flash(host, to, colour, 16.0 * s, 0.16))


## A billow of steam that rolls from the unit across the target.
static func _steam(host: Node2D, from: Vector2, to: Vector2, colour: Color, s: float) -> void:
	var dir := (to - from).normalized()
	var pale := colour.lerp(Color(0.96, 0.97, 0.98), 0.55)
	for i in 6:
		_after(host, 0.05 * i, func() -> void:
			var at := from + dir * (14.0 + 22.0 * i) + Vector2(randf_range(-9.0, 9.0), randf_range(-16.0, 2.0))
			var node := _spawn_shape(host, at, "puff", pale, (13.0 + 3.0 * i) * s)
			node.modulate.a = 0.0
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "modulate:a", 0.75, 0.1)
			tween.tween_property(node, "scale", Vector2(2.1, 1.9), 0.5)
			tween.tween_property(node, "position:y", at.y - 26.0, 0.5)
			tween.tween_property(node, "modulate:a", 0.0, 0.26).set_delay(0.24)
			tween.chain().tween_callback(node.queue_free))
	_after(host, 0.26, func() -> void:
		_cloud(host, to, pale, 34.0 * s, 0.45, 0.6)
		_sparks(host, to, colour, 5, 120.0, s))


# -------------------------------------------------------------------- impacts

## Wrench: a metal clang, ring plus a scatter of gold sparks.
static func _clang(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 20.0 * s, 0.2)
	_glow_ring(host, to, colour, 18.0 * s)
	_sparks(host, to, colour, 10, 190.0, s)


## Cannon: a heavy burst with a bright core, smoke and debris.
static func _blast(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 34.0 * s, 0.26)
	_glow_ring(host, to, colour, 30.0 * s)
	_cloud(host, to, Color(0.35, 0.33, 0.32), 26.0 * s, 0.55)
	_sparks(host, to, colour, 12, 260.0, s)


## Spores: a soft green pop with drifting motes.
static func _spore_pop(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 18.0 * s, 0.22)
	_cloud(host, to, colour, 24.0 * s, 0.5)
	_motes(host, to, colour, 7, 0.5)


## Quill: a tiny hard needle hit.
static func _needle_hit(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 12.0 * s, 0.14)
	_sparks(host, to, colour, 4, 150.0, s * 0.8)


## Leaf: leaves spin away from the hit.
static func _leaf_scatter(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 16.0 * s, 0.2)
	for i in 4:
		_after(host, 0.03 * i, func() -> void:
			var node := _spawn_shape(host, to, "leaf", colour, 7.0 * s)
			var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 0.4)).normalized()
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "position", to + dir * 34.0 * s, 0.4)
			tween.tween_property(node, "rotation", randf_range(-4.0, 4.0), 0.4)
			tween.tween_property(node, "modulate:a", 0.0, 0.24).set_delay(0.08)
			tween.chain().tween_callback(node.queue_free))


## Ember: a warm bloom with sparks rising.
static func _warm_bloom(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 22.0 * s, 0.26)
	_glow_ring(host, to, colour, 16.0 * s)
	_motes(host, to + Vector2(0.0, 6.0), colour, 6, 0.5)


## Star: a twinkle that snaps and fades.
static func _twinkle(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 18.0 * s, 0.16)
	var node := _spawn_shape(host, to, "sparkle", colour, 22.0 * s)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(1.6, 1.6), 0.22)
	tween.tween_property(node, "modulate:a", 0.0, 0.22)
	tween.chain().tween_callback(node.queue_free)
	_sparks(host, to, colour, 6, 160.0, s)


## Rune: a hard sigil stamps onto the target.
static func _rune_burst(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 20.0 * s, 0.2)
	_glow_ring(host, to, colour, 20.0 * s)
	var node := _spawn_shape(host, to, "glyph", colour, 20.0 * s)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "rotation", 0.9, 0.3)
	tween.tween_property(node, "modulate:a", 0.0, 0.3).set_delay(0.08)
	tween.chain().tween_callback(node.queue_free)
	_sparks(host, to, colour, 6, 170.0, s)


## Golden bolt: a radiant cross-flare.
static func _radiant(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 24.0 * s, 0.22)
	var node := _spawn_shape(host, to, "flare", colour, 30.0 * s)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(1.5, 1.5), 0.24)
	tween.tween_property(node, "modulate:a", 0.0, 0.24)
	tween.chain().tween_callback(node.queue_free)
	_motes(host, to, colour, 6, 0.4)


## Void: the orb collapses inward before it bursts.
static func _implode(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, to, "void", colour, 26.0 * s)
	node.scale = Vector2(2.0, 2.0)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(0.2, 0.2), 0.18)
	tween.tween_property(node, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(node.queue_free)
	_after(host, 0.16, func() -> void:
		_flash(host, to, colour, 28.0 * s, 0.24)
		_sparks(host, to, colour, 10, 210.0, s))


## Sigil: a ring of glyphs blooms open on the target.
static func _sigil_bloom(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_flash(host, to, colour, 20.0 * s, 0.24)
	for i in 3:
		_after(host, 0.04 * i, func() -> void:
			var node := _spawn_shape(host, to, "sigil", colour, (16.0 + 5.0 * i) * s)
			node.spin = 3.0 * (1 if i % 2 == 0 else -1)
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "modulate:a", 0.0, 0.3).set_delay(0.06)
			tween.tween_property(node, "scale", Vector2(1.3, 1.3), 0.3)
			tween.chain().tween_callback(node.queue_free))


## Sound: soft shimmer rings wash over the target.
static func _shimmer(host: Node2D, to: Vector2, colour: Color, s: float) -> void:
	_glow_ring(host, to, colour, 14.0 * s)
	_flash(host, to, colour, 14.0 * s, 0.18)


# ------------------------------------------------------------------ fragments

## Scatters short sparks outward from a point.
static func _sparks(host: Node2D, at: Vector2, colour: Color, count: int, speed: float, s: float) -> void:
	for i in count:
		var angle := TAU * float(i) / float(count) + randf_range(-0.3, 0.3)
		var dir := Vector2(cos(angle), sin(angle) * 0.7)
		var node := _spawn_shape(host, at, "spark", colour, randf_range(2.4, 4.0) * s)
		node.rotation = dir.angle()
		var tween := node.create_tween().set_parallel()
		tween.tween_property(node, "position", at + dir * speed * randf_range(0.6, 1.0) * 0.28, 0.28)
		tween.tween_property(node, "scale", Vector2(0.4, 0.4), 0.28)
		tween.tween_property(node, "modulate:a", 0.0, 0.28).set_delay(0.06)
		tween.chain().tween_callback(node.queue_free)


## Small glowing specks that drift upward and fade.
static func _motes(host: Node2D, at: Vector2, colour: Color, count: int, life: float) -> void:
	for i in count:
		var node := _spawn_shape(host, at + Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 10.0)), "mote", colour, randf_range(1.8, 3.2))
		var tween := node.create_tween().set_parallel()
		tween.tween_property(node, "position:y", node.position.y - randf_range(18.0, 40.0), life)
		tween.tween_property(node, "modulate:a", 0.0, life).set_delay(life * 0.3)
		tween.chain().tween_callback(node.queue_free)


## A ring that swells and fades on the spot.
static func _glow_ring(host: Node2D, at: Vector2, colour: Color, radius: float) -> void:
	var node := _spawn_shape(host, at, "wave", colour, radius * 0.4)
	node.scale = Vector2(0.4, 0.4)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(1.2, 1.2), 0.3)
	tween.tween_property(node, "modulate:a", 0.0, 0.3)
	tween.chain().tween_callback(node.queue_free)


## A soft expanding disc of light at the impact point.
static func _flash(host: Node2D, at: Vector2, colour: Color, radius: float, life: float) -> void:
	var node := _spawn_shape(host, at, "flash", colour, radius * 0.45)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(1.35, 1.35), life)
	tween.tween_property(node, "modulate:a", 0.0, life)
	tween.chain().tween_callback(node.queue_free)


## A puff of smoke or spore cloud.
static func _cloud(host: Node2D, at: Vector2, colour: Color, radius: float, life: float, alpha: float = 1.0) -> void:
	var node := _spawn_shape(host, at, "puff", colour, radius * 0.5)
	node.modulate.a = alpha
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector2(1.9, 1.7), life)
	tween.tween_property(node, "modulate:a", 0.0, life).set_delay(life * 0.2)
	tween.chain().tween_callback(node.queue_free)


## A puff of smoke at the unit's hands when it fires.
static func _muzzle(host: Node2D, at: Vector2, colour: Color, s: float) -> void:
	_flash(host, at, colour, 9.0 * s, 0.12)
	for i in 3:
		var node := _spawn_shape(host, at + Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 3.0)), "puff", Color(0.62, 0.6, 0.57), randf_range(5.0, 8.0))
		node.modulate.a = 0.5
		var tween := node.create_tween().set_parallel()
		tween.tween_property(node, "position:y", node.position.y - 14.0, 0.3)
		tween.tween_property(node, "modulate:a", 0.0, 0.3)
		tween.chain().tween_callback(node.queue_free)


## A spinning cog thrown clear of the hit (clockwork flavour).
static func _gear(host: Node2D, at: Vector2, colour: Color, s: float) -> void:
	var node := _spawn_shape(host, at, "gear", colour, 9.0 * s)
	node.spin = 7.0
	var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, -0.2)).normalized()
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "position", at + dir * 30.0 * s, 0.4)
	tween.tween_property(node, "scale", Vector2(0.5, 0.5), 0.4)
	tween.tween_property(node, "modulate:a", 0.0, 0.4).set_delay(0.1)
	tween.chain().tween_callback(node.queue_free)


## A soft smudge that lingers where a shot lands.
static func _trail(host: Node2D, mover: Node2D, colour: Color, size: float, travel: float) -> void:
	var steps := 5
	for i in steps:
		_after(host, travel * float(i) / float(steps), func() -> void:
			if not is_instance_valid(mover):
				return
			var node := _spawn_shape(host, mover.position, "mote", colour, size * 0.55)
			var tween := node.create_tween().set_parallel()
			tween.tween_property(node, "modulate:a", 0.0, 0.22)
			tween.tween_property(node, "scale", Vector2(0.3, 0.3), 0.22)
			tween.chain().tween_callback(node.queue_free))


# -------------------------------------------------------------------- plumbing

## Runs `fn` after `seconds` on the host's tree timer.
static func _after(host: Node2D, seconds: float, fn: Callable) -> void:
	if seconds <= 0.0:
		fn.call()
		return
	var tree := host.get_tree()
	if tree == null:
		return
	# The battle can end mid-flight, so skip the follow-up if the layer is gone.
	var ref: WeakRef = weakref(host)
	tree.create_timer(seconds).timeout.connect(func() -> void:
		if ref.get_ref() != null:
			fn.call())


static func _spawn_shape(host: Node2D, at: Vector2, style: String, colour: Color, size: float) -> FxShape:
	var node := FxShape.new()
	node.style = style
	node.colour = colour
	node.radius = size
	node.position = at
	host.add_child(node)
	return node


## One drawn piece of an attack. `style` picks the silhouette; the node spins
## itself and fades out when its tween ends.
class FxShape:
	extends Node2D

	var style: String = "orb"
	var colour: Color = Color.WHITE
	var radius: float = 8.0
	## Degrees per second of self-rotation (0 = none).
	var spin: float = 0.0
	## How stretched the shape is along its travel direction.
	var stretch: float = 1.0
	var line_to: Vector2 = Vector2.ZERO
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if spin != 0.0:
			rotation += spin * delta
		queue_redraw()

	## Fades the node out over `time`, then frees it.
	func fade_out(time: float = 0.12) -> void:
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, time)
		tween.tween_callback(queue_free)

	func _draw() -> void:
		match style:
			"orb": _draw_orb()
			"void": _draw_void()
			"flash": _draw_flash()
			"wave": _draw_wave()
			"cone": _draw_cone()
			"spark": _draw_spark()
			"mote": _draw_mote()
			"puff": _draw_puff()
			"wrench": _draw_wrench()
			"shell": _draw_shell()
			"seed": _draw_seed()
			"leaf": _draw_leaf()
			"quill": _draw_quill()
			"star": _draw_star()
			"sparkle": _draw_sparkle()
			"rune": _draw_rune()
			"sigil": _draw_sigil()
			"glyph": _draw_glyph()
			"flare": _draw_flare()
			"ember": _draw_ember()
			"bolt": _draw_bolt()
			"lance": _draw_lance()
			"beam": _draw_beam()
			"slash": _draw_slash()
			"claw": _draw_claw()
			"gear": _draw_gear()
			_: _draw_orb()

	# --- light ------------------------------------------------------------
	func _draw_orb() -> void:
		draw_circle(Vector2.ZERO, radius * 1.7, Color(colour, 0.16))
		draw_circle(Vector2.ZERO, radius * 1.25, Color(colour, 0.3))
		draw_circle(Vector2.ZERO, radius, Color("#2b241b"))
		draw_circle(Vector2.ZERO, radius * 0.86, colour)
		draw_circle(Vector2(-radius * 0.26, -radius * 0.26), radius * 0.42, Color(1, 1, 1, 0.85))

	func _draw_void() -> void:
		draw_circle(Vector2.ZERO, radius * 1.6, Color(colour, 0.14))
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.9))
		draw_circle(Vector2.ZERO, radius * 0.78, Color("#150d1f"))
		for i in 3:
			var a := _t * 3.0 + TAU * float(i) / 3.0
			var at := Vector2(cos(a), sin(a)) * radius * 1.3
			draw_circle(at, radius * 0.22, Color(colour, 0.8))

	func _draw_flash() -> void:
		draw_circle(Vector2.ZERO, radius * 2.1, Color(colour, 0.2))
		draw_circle(Vector2.ZERO, radius * 1.5, Color(colour, 0.35))
		draw_circle(Vector2.ZERO, radius * 0.85, Color(colour.lightened(0.2), 0.75))
		draw_circle(Vector2.ZERO, radius * 0.4, Color(1, 1, 1, 0.85))

	func _draw_wave() -> void:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color("#2b241b"), 5.0, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, colour, 3.0, true)

	func _draw_cone() -> void:
		draw_arc(Vector2.ZERO, radius, -0.9, 0.9, 20, Color("#2b241b"), 4.0, true)
		draw_arc(Vector2.ZERO, radius, -0.9, 0.9, 20, Color(colour, 0.9), 2.4, true)
		draw_arc(Vector2.ZERO, radius * 0.6, -0.8, 0.8, 16, Color(colour, 0.4), 2.0, true)

	func _draw_spark() -> void:
		draw_line(Vector2(-radius * 2.2, 0), Vector2(radius * 2.2, 0), Color(colour, 0.35), radius * 0.8)
		draw_line(Vector2(-radius, 0), Vector2(radius, 0), colour, radius * 0.5)
		draw_circle(Vector2.ZERO, radius * 0.45, Color(1, 1, 1, 0.9))

	func _draw_mote() -> void:
		draw_circle(Vector2.ZERO, radius * 1.8, Color(colour, 0.18))
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.8))

	func _draw_puff() -> void:
		draw_circle(Vector2.ZERO, radius, Color(colour, 0.2))
		draw_circle(Vector2(-radius * 0.5, -radius * 0.16), radius * 0.74, Color(colour, 0.18))
		draw_circle(Vector2(radius * 0.54, radius * 0.2), radius * 0.62, Color(colour, 0.16))
		draw_circle(Vector2(radius * 0.1, -radius * 0.5), radius * 0.54, Color(colour, 0.15))
		draw_circle(Vector2(-radius * 0.2, radius * 0.42), radius * 0.46, Color(colour, 0.13))

	# --- thrown objects ---------------------------------------------------
	func _draw_wrench() -> void:
		var w := radius * 0.5
		draw_line(Vector2(-radius, 0), Vector2(radius * 0.4, 0), Color("#2b241b"), w * 1.7, true)
		draw_line(Vector2(-radius, 0), Vector2(radius * 0.4, 0), Color(colour, 0.95), w, true)
		draw_arc(Vector2(radius * 0.55, 0), w * 1.25, -1.1, 1.1, 12, Color("#2b241b"), w * 1.3, true)
		draw_arc(Vector2(radius * 0.55, 0), w * 1.25, -1.1, 1.1, 12, colour, w * 0.8, true)

	func _draw_shell() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(stretch, 1.0))
		draw_circle(Vector2.ZERO, radius, Color("#2b241b"))
		draw_circle(Vector2.ZERO, radius * 0.82, Color(colour, 0.95))
		draw_circle(Vector2(-radius * 0.2, -radius * 0.2), radius * 0.38, Color(colour.lightened(0.4), 0.9))
		draw_set_transform(Vector2.ZERO)

	func _draw_seed() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.35, 1.0))
		draw_circle(Vector2.ZERO, radius, Color("#2b241b"))
		draw_circle(Vector2.ZERO, radius * 0.8, colour)
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(radius * 0.4, -radius * 0.4), Vector2(radius * 1.1, -radius * 1.2), Color(colour.lightened(0.3), 0.9), 2.0, true)

	func _draw_leaf() -> void:
		var r := radius
		var pts := PackedVector2Array([
			Vector2(-r, 0), Vector2(-r * 0.3, -r * 0.66), Vector2(r * 0.75, -r * 0.3),
			Vector2(r, 0), Vector2(r * 0.75, r * 0.3), Vector2(-r * 0.3, r * 0.66),
		])
		draw_colored_polygon(pts, Color("#2b241b"))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(p * 0.78)
		draw_colored_polygon(inner, colour)
		draw_line(Vector2(-r * 0.8, 0), Vector2(r * 0.8, 0), Color(colour.darkened(0.35), 0.8), 1.6, true)

	func _draw_quill() -> void:
		var r := radius
		draw_line(Vector2(-r * 2.4, 0), Vector2(r * 0.9, 0), Color(colour, 0.3), 2.0, true)
		var pts := PackedVector2Array([Vector2(-r * 0.9, r * 0.42), Vector2(r * 1.3, 0), Vector2(-r * 0.9, -r * 0.42)])
		draw_colored_polygon(pts, Color("#2b241b"))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(p * 0.72)
		draw_colored_polygon(inner, colour)

	func _draw_star() -> void:
		var r := radius
		for i in 4:
			var a := TAU * float(i) / 4.0
			var dir := Vector2(cos(a), sin(a))
			draw_line(Vector2.ZERO, dir * r * 1.8, Color(colour, 0.25), r * 0.7, true)
		var pts := PackedVector2Array()
		for i in 8:
			var a := TAU * float(i) / 8.0 - PI * 0.5
			var rr := r if i % 2 == 0 else r * 0.42
			pts.append(Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color("#2b241b"))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(p * 0.76)
		draw_colored_polygon(inner, colour)

	func _draw_sparkle() -> void:
		for i in 4:
			var a := TAU * float(i) / 4.0 + 0.78
			draw_line(Vector2.ZERO, Vector2(cos(a), sin(a)) * radius, Color(colour, 0.85), 2.4, true)
		draw_circle(Vector2.ZERO, radius * 0.22, Color(1, 1, 1, 0.95))

	# --- magic ------------------------------------------------------------
	func _draw_rune() -> void:
		_draw_orb()
		for i in 3:
			var a := _t * 2.4 + TAU * float(i) / 3.0
			var at := Vector2(cos(a), sin(a)) * radius * 1.65
			var d := PackedVector2Array([at + Vector2(0, -3.4), at + Vector2(3.4, 0), at + Vector2(0, 3.4), at + Vector2(-3.4, 0)])
			draw_colored_polygon(d, Color(colour.lightened(0.4), 0.9))

	func _draw_sigil() -> void:
		var r := radius
		draw_circle(Vector2.ZERO, r * 0.55, Color("#2b241b"))
		draw_circle(Vector2.ZERO, r * 0.42, colour)
		for i in 3:
			var a0 := _t * 2.0 + TAU * float(i) / 3.0
			var p := PackedVector2Array()
			for k in 3:
				var a := a0 + TAU * float(k) / 3.0
				p.append(Vector2(cos(a), sin(a)) * r)
			draw_polyline(p + PackedVector2Array([p[0]]), Color(colour, 0.85), 2.2, true)

	func _draw_glyph() -> void:
		var r := radius
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(colour, 0.9), 2.6, true)
		draw_line(Vector2(-r * 0.45, -r * 0.45), Vector2.ZERO, Color(colour, 0.95), 3.0, true)
		draw_line(Vector2(r * 0.45, -r * 0.45), Vector2.ZERO, Color(colour, 0.95), 3.0, true)
		draw_line(Vector2.ZERO, Vector2(0, r * 0.6), Color(colour, 0.95), 3.0, true)

	func _draw_flare() -> void:
		var r := radius
		for i in 2:
			var a := float(i) * PI * 0.5
			var dir := Vector2(cos(a), sin(a))
			var p := PackedVector2Array([dir * r, -dir * r * 0.22 + dir.orthogonal() * r * 0.16, -dir * r * 0.22 - dir.orthogonal() * r * 0.16])
			draw_colored_polygon(p, Color(colour, 0.55))
			draw_colored_polygon(p, Color(1, 1, 1, 0.25))
		draw_circle(Vector2.ZERO, r * 0.3, Color(1, 1, 1, 0.9))

	func _draw_ember() -> void:
		var flicker := 0.8 + 0.2 * sin(_t * 22.0)
		draw_circle(Vector2.ZERO, radius * 1.9, Color(colour, 0.14))
		draw_circle(Vector2.ZERO, radius * 1.15, Color(colour, 0.3))
		draw_circle(Vector2.ZERO, radius * 0.75 * flicker, Color(colour.lightened(0.4), 0.95))
		draw_circle(Vector2(0, -radius * 0.5), radius * 0.4 * flicker, Color(1, 1, 0.85, 0.8))

	# --- beams ------------------------------------------------------------
	func _draw_bolt() -> void:
		var pts := PackedVector2Array([Vector2.ZERO])
		var length := line_to.length()
		var dir := line_to.normalized()
		var side := dir.orthogonal()
		var steps := 7
		for i in range(1, steps):
			var t := float(i) / float(steps)
			var jag := randf_range(-1.0, 1.0) * minf(9.0, length * 0.08)
			pts.append(dir * length * t + side * jag)
		pts.append(line_to)
		draw_polyline(pts, Color(colour, 0.25), radius * 2.2, true)
		draw_polyline(pts, Color("#2b241b"), radius * 0.9, true)
		draw_polyline(pts, colour, radius * 0.5, true)
		draw_polyline(pts, Color(1, 1, 1, 0.85), radius * 0.18, true)

	func _draw_lance() -> void:
		_draw_taper(radius, 0.3, 0.95)

	func _draw_beam() -> void:
		var pulse := 0.86 + 0.14 * sin(_t * 26.0)
		_draw_taper(radius * 1.5 * pulse, 0.5, 0.9)
		# Bright packets running down the beam so it reads as energy, not a rod.
		for i in 3:
			var t := fposmod(_t * 1.5 + float(i) / 3.0, 1.0)
			var at := line_to * t
			draw_circle(at, radius * 0.9, Color(colour, 0.16))
			draw_circle(at, radius * 0.42, Color(colour.lightened(0.5), 0.5))

	## A beam tapering to nothing at both ends, in soft, mid and white layers.
	func _draw_taper(width: float, alpha: float, core: float) -> void:
		var segments := 16
		for i in segments:
			var t0 := float(i) / float(segments)
			var t1 := float(i + 1) / float(segments)
			var taper := maxf(0.06, sin(PI * (t0 + t1) * 0.5))
			var a := Vector2(0, 0).lerp(line_to, t0)
			var b := Vector2(0, 0).lerp(line_to, t1)
			draw_line(a, b, Color(colour, 0.14 * alpha), width * 3.0 * taper, true)
			draw_line(a, b, Color(colour, 0.4 * alpha), width * 1.5 * taper, true)
			draw_line(a, b, Color(colour.lightened(0.35), core), width * 0.6 * taper, true)
			draw_line(a, b, Color(1, 1, 1, core * 0.6), width * 0.2 * taper, true)


	# --- melee ------------------------------------------------------------
	func _draw_slash() -> void:
		_draw_crescent(radius, 4.2, -1.5, 1.15)

	func _draw_claw() -> void:
		_draw_crescent(radius, 2.6, -0.85, 0.85)

	## A crescent blade that tapers to a point at both tips.
	func _draw_crescent(r: float, width: float, from_angle: float, to_angle: float) -> void:
		var steps := 10
		for i in steps:
			var t := float(i) / float(steps)
			var a0 := lerpf(from_angle, to_angle, t)
			var a1 := lerpf(from_angle, to_angle, t + 1.0 / float(steps))
			var w := width * maxf(0.08, sin(PI * (t + 0.5 / float(steps))))
			var hub := Vector2(-r, 0)
			draw_arc(hub, r, a0, a1, 4, Color("#2b241b"), w * 2.1, true)
			draw_arc(hub, r, a0, a1, 4, Color(colour, 0.55), w * 1.4, true)
			draw_arc(hub, r, a0, a1, 4, colour.lightened(0.55), w * 0.7, true)

	func _draw_gear() -> void:
		var r := radius
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU * float(i) / 16.0
			var rr := r if i % 2 == 0 else r * 0.72
			pts.append(Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, Color("#2b241b"))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(p * 0.78)
		draw_colored_polygon(inner, colour)
		draw_circle(Vector2.ZERO, r * 0.26, Color("#2b241b"))


