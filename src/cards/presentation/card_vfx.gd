class_name CardVfx
extends Node3D
## The card arena's effects library: projectiles, beams, slashes, cones,
## clouds, lightning, craters and the Merge Burst. Every effect is built from
## primitive meshes and CPU particles (which run on the web build's
## Compatibility renderer), frees itself when done, and holds no rules.
##
## CardArena calls attack() when a unit's attack pose releases, ability()
## when an ability fires, and the channel_* functions for continuous beams.
## Kinds are listed in UnitLook.

## Effects started so far, by kind (for tests and debugging).
var played: Dictionary = {}

var _channels: Dictionary = {}  # unit_id -> Node3D (beam rig)
var _rng := RandomNumberGenerator.new()

static var _dot_meshes: Dictionary = {}


func _init() -> void:
	name = "CardVfx"
	_rng.seed = 1


func count(kind: String) -> int:
	return int(played.get(kind, 0))


func _mark(kind: String) -> void:
	played[kind] = count(kind) + 1


# --- Shared materials and meshes -----------------------------------------------------

static func dot_mesh(radius: float) -> SphereMesh:
	if _dot_meshes.has(radius):
		return _dot_meshes[radius] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	_dot_meshes[radius] = mesh
	return mesh


## Unshaded additive glow that also takes particle vertex colours.
static func additive(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	material.no_depth_test = false
	return material


## Unshaded alpha-blended (smoke, clouds).
static func soft(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	return material


static func lit(color: Color, metallic: float = 0.6, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = 0.35
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material


# --- Entry points --------------------------------------------------------------------

## A basic attack released. to is the target's chest; extra may carry
## "chain" (Array of Vector3, more targets) and "crit" (bool).
func attack(kind: String, from: Vector3, to: Vector3, color: Color, extra: Dictionary = {}) -> void:
	_mark(kind)
	var crit := bool(extra.get("crit", false))
	match kind:
		"wrench_toss":
			_projectile(_wrench_node(), from, to, 0.36, 1.1, 16.0, func() -> void:
				_sparks(to, Color(1.0, 0.85, 0.4), 14, 3.0)
				_flash(to, 0.35, Color(1.0, 0.9, 0.5), 0.15), "ricochet")
		"steam_puff":
			_cone(from, to, 0.5, Color(1.0, 0.6, 0.25, 0.55), 0.3, 10)
		"lightning_arc":
			var points: Array[Vector3] = [from, to]
			for p: Vector3 in extra.get("chain", []) as Array:
				points.append(p)
			for i in points.size() - 1:
				_lightning(points[i], points[i + 1], color, 0.22)
			_flash(to, 0.3, color, 0.15)
		"pendulum_slash":
			_slash(to, 0.85, Color(1.0, 0.82, 0.3), 0.25, -0.6)
			_gears(to, 5)
		"sun_lance":
			var end := to
			for p: Vector3 in extra.get("chain", []) as Array:
				end = p
			var dir := (end - from).normalized()
			_beam(from, end + dir * 0.6, Color(1.0, 0.9, 0.35), 0.11, 0.28)
			_beam(from, end + dir * 0.6, Color(1.0, 0.98, 0.8), 0.04, 0.22)
			_flash(to, 0.4, Color(1.0, 0.9, 0.4), 0.18)
			for p: Vector3 in extra.get("chain", []) as Array:
				_flash(p, 0.3, Color(1.0, 0.85, 0.35), 0.18)
		"puffball":
			var ball := _puffball_node()
			_projectile(ball, from, to, 0.5, 1.6, 6.0, func() -> void:
				_cloud(to, 0.9, Color(0.45, 0.9, 0.3), 1.1, 10)
				_ring(to - Vector3(0, 0.6, 0), 0.9, Color(0.55, 1.0, 0.35), 0.35), "ball")
		"claw_swipe":
			_claws(to, Color(0.95, 0.35, 0.35), 0.7)
			_thorns(to, 6)
		"cannon_volley":
			for i in 3:
				var landing := to + Vector3(_rng.randf_range(-0.45, 0.45), 0, _rng.randf_range(-0.35, 0.35))
				_muzzle_flash(from, Color(1.0, 0.6, 0.2))
				_shell(from, landing, i * 0.09)
		"golden_laser":
			_beam(from, to, Color(1.0, 0.85, 0.35), 0.08, 0.12)
		_:
			_bolt(kind, from, to, color, crit)
	if crit:
		_flash(to, 0.55, Color(1.0, 0.95, 0.6), 0.2)


## An ability fired. ctx: from, target (Vector3 or null), ally (Vector3),
## targets (Array of Vector3), tiles (Array of Vector3), color.
func ability(kind: String, ctx: Dictionary) -> void:
	_mark(kind)
	var from: Vector3 = ctx.get("from", Vector3.ZERO)
	var color: Color = ctx.get("color", Color(1, 1, 1))
	var has_target := ctx.get("target") is Vector3
	var target: Vector3 = ctx.get("target") if has_target else from + Vector3(0, 0, -3)
	match kind:
		"wrench_buff":
			var ally: Vector3 = ctx.get("ally", from)
			for i in 3:
				_projectile(_wrench_node(0.6), from, ally + Vector3(0, 0.4 + i * 0.15, 0), 0.4 + i * 0.07, 1.1, 10.0, func() -> void:
					_sparks(ally + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.4), 8, 2.0))
			_ring(ally + Vector3(0, -1.3, 0), 0.9, Color(1.0, 0.8, 0.35), 0.5)
		"steam_cone":
			if has_target:
				_cone(from, target, 1.1, Color(1.0, 0.5, 0.12, 0.7), 0.55, 26)
				_cloud(target, 0.8, Color(1.0, 0.55, 0.2), 0.8, 8)
		"lightning_web":
			var tiles: Array = ctx.get("tiles", [])
			for tile_pos: Vector3 in tiles:
				_lightning(from, tile_pos, Color(0.55, 0.9, 1.0), 0.4)
				_ring(tile_pos - Vector3(0, 1.1, 0), 0.8, Color(0.5, 0.85, 1.0), 0.4)
		"pendulum_slam":
			if has_target:
				_pendulum(target)
		"crater_blast":
			if has_target:
				_explosion(target - Vector3(0, 0.7, 0), 1.0)
		"poison_cloud":
			if has_target:
				_cloud(target, 1.3, Color(0.4, 0.85, 0.25), 1.6, 16)
		"claw_lunge":
			if has_target:
				_claws(target, Color(1.0, 0.3, 0.3), 1.1)
				_thorns(target, 16)
				_flash(target, 0.6, Color(0.9, 0.3, 0.25), 0.18)
		"root_glow":
			_motes(from - Vector3(0, 1.0, 0), Color(0.6, 1.0, 0.75), 14)
			_ring(from - Vector3(0, 1.1, 0), 1.0, Color(0.6, 1.0, 0.75), 0.5)
		"quill_volley":
			if has_target:
				for i in 5:
					var spread := Vector3((i - 2) * 0.35, 0, _rng.randf_range(-0.2, 0.2))
					_bolt("quill", from, target + spread, color, false, i * 0.04)
		"bark_shield":
			var ally2: Vector3 = ctx.get("ally", from)
			_dome(ally2 - Vector3(0, 0.3, 0), 0.95, Color(0.55, 1.0, 0.45), 0.5)
			_motes(ally2 - Vector3(0, 1.0, 0), Color(0.6, 0.95, 0.4), 10)
		"toll_wave":
			_ring(from - Vector3(0, 1.0, 0), 1.6, Color(0.95, 0.75, 0.4), 0.55)
			for p: Vector3 in _targets(ctx, target):
				_ring(p - Vector3(0, 0.5, 0), 0.8, Color(0.95, 0.75, 0.4), 0.45)
		"rune_stamp":
			for p: Vector3 in _targets(ctx, target):
				_rune(p + Vector3(0, 0.9, 0), Color(0.85, 0.45, 1.0))
		"resonance_burst":
			if has_target:
				_ring(target - Vector3(0, 0.5, 0), 1.4, Color(0.6, 0.8, 1.0), 0.4)
				_ring(target - Vector3(0, 0.3, 0), 0.9, Color(0.75, 0.9, 1.0), 0.3)
				_flash(target, 0.7, Color(0.6, 0.75, 1.0), 0.2)
		"shadow_pocket":
			if has_target:
				_vortex(target, Color(0.65, 0.3, 1.0))
		"choir_sigil":
			if has_target:
				_rune(target + Vector3(0, 1.0, 0), Color(1.0, 0.35, 0.65))
				if bool(ctx.get("execute", false)):
					_flash(target, 0.9, Color(1.0, 0.25, 0.4), 0.25)
		"incense_ring":
			_ring(from - Vector3(0, 1.1, 0), 1.8, Color(1.0, 0.95, 0.85), 0.7)
			_cloud(from - Vector3(0, 0.4, 0), 0.8, Color(1.0, 0.95, 0.85), 1.0, 8)
		"ward_shimmer":
			_dome(from - Vector3(0, 0.3, 0), 1.0, Color(0.95, 0.85, 0.45), 0.5)
			for tile_pos: Vector3 in ctx.get("tiles", []) as Array:
				_dome(tile_pos - Vector3(0, 0.3, 0), 0.8, Color(0.5, 0.8, 1.0), 0.45)
		"star_chart":
			_sparks(from, Color(1.0, 0.92, 0.55), 18, 3.5)
			_ring(from - Vector3(0, 1.1, 0), 1.2, Color(1.0, 0.9, 0.5), 0.5)
		"sun_lance", "golden_laser":
			if has_target:
				_flash(target, 0.6, Color(1.0, 0.9, 0.4), 0.2)
		_:
			_ring(from - Vector3(0, 1.1, 0), 1.0, color, 0.4)


## Keeps a continuous beam between from and to for this unit (Dawnbringer
## Seraph). power 0..1 brightens it as the ramp builds.
func channel(unit_id: int, from: Vector3, to: Vector3, color: Color, power: float = 0.0) -> void:
	var rig := _channels.get(unit_id) as Node3D
	if rig == null:
		_mark("channel_beam")
		rig = _channel_rig(color)
		rig.name = "Channel_%d" % unit_id
		add_child(rig)
		_channels[unit_id] = rig
	var core := rig.get_node(^"Core") as MeshInstance3D
	var glow := rig.get_node(^"Glow") as MeshInstance3D
	var flicker := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.04)
	_orient(core, from, to)
	_orient(glow, from, to)
	var length := from.distance_to(to)
	core.scale = Vector3((1.0 + power) * flicker, length, (1.0 + power) * flicker)
	glow.scale = Vector3((1.0 + 1.5 * power) * flicker, length, (1.0 + 1.5 * power) * flicker)
	var end := rig.get_node(^"End") as Node3D
	end.position = to
	var ground := rig.get_node(^"Ground") as Node3D
	ground.position = Vector3(to.x, to.y - 0.75, to.z)


func stop_channel(unit_id: int) -> void:
	var rig := _channels.get(unit_id) as Node3D
	if rig != null:
		rig.queue_free()
	_channels.erase(unit_id)


func has_channel(unit_id: int) -> bool:
	return _channels.has(unit_id)


## The golden Merge Burst: flash, particle poof, rising rank number and badge.
func merge_burst(at: Vector3, rank: int) -> void:
	_mark("merge_burst")
	var gold := Color(1.0, 0.82, 0.3)
	_flash(at + Vector3(0, 1.0, 0), 1.4, Color(1.0, 0.9, 0.5), 0.35)
	_dome(at + Vector3(0, 0.2, 0), 1.2, gold, 0.45)
	_ring(at + Vector3(0, 0.08, 0), 1.6, gold, 0.5)
	_ring(at + Vector3(0, 0.08, 0), 1.0, Color(1.0, 0.95, 0.75), 0.35)
	_sparks(at + Vector3(0, 0.9, 0), gold, 28, 4.5)
	_cloud(at + Vector3(0, 0.4, 0), 0.7, Color(1.0, 0.92, 0.7), 0.6, 10)
	var badge := RankBadge.new(rank)
	badge.name = "MergeRank"
	badge.position = at + Vector3(0, 2.2, 0)
	add_child(badge)
	badge.scale = Vector3.ONE * 0.2
	var tween := badge.create_tween()
	tween.tween_property(badge, "scale", Vector3.ONE * 2.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(badge, "position:y", at.y + 4.4, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(badge, "scale", Vector3.ONE * 1.4, 0.8)
	tween.tween_callback(badge.queue_free)


## A glowing crater with ember smoke, for Aether Dreadnought's craters.
func crater_node(radius: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Crater"
	var rim := CylinderMesh.new()
	rim.top_radius = radius
	rim.bottom_radius = radius * 1.05
	rim.height = 0.06
	var rim_node := MeshInstance3D.new()
	rim_node.mesh = rim
	rim_node.material_override = lit(Color(0.12, 0.08, 0.06), 0.0)
	rim_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(rim_node)
	var core := CylinderMesh.new()
	core.top_radius = radius * 0.7
	core.bottom_radius = radius * 0.7
	core.height = 0.02
	var core_node := MeshInstance3D.new()
	core_node.name = "Embers"
	core_node.mesh = core
	core_node.material_override = additive(Color(1.0, 0.4, 0.1, 0.35))
	core_node.position.y = 0.04
	node.add_child(core_node)
	var smoke := _particles(Color(0.35, 0.32, 0.3, 0.6), 8, 1.8, 0.11, false)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = radius * 0.6
	smoke.direction = Vector3.UP
	smoke.spread = 15.0
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 0.6
	smoke.gravity = Vector3(0, 0.1, 0)
	node.add_child(smoke)
	var tween := core_node.create_tween().set_loops()
	tween.tween_property(core_node, "scale", Vector3(1.15, 1, 1.15), 0.5)
	tween.tween_property(core_node, "scale", Vector3.ONE, 0.5)
	return node


## A sun-scorched patch for Dawnbringer Seraph's scorch trail.
func scorch_node(radius: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Scorch"
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	var mesh := MeshInstance3D.new()
	mesh.mesh = disc
	mesh.material_override = additive(Color(1.0, 0.7, 0.2, 0.45))
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mesh)
	var embers := _particles(Color(1.0, 0.75, 0.3), 6, 0.9, 0.035, false)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = radius * 0.8
	embers.direction = Vector3.UP
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 0.9
	embers.gravity = Vector3.ZERO
	node.add_child(embers)
	return node


func explosion(at: Vector3, radius: float) -> void:
	_mark("explosion")
	_explosion(at, radius)


# --- Effect pieces ---------------------------------------------------------------------

func _bolt(kind: String, from: Vector3, to: Vector3, color: Color, crit: bool, delay: float = 0.0) -> void:
	var node := Node3D.new()
	var speed := 0.22
	var arc := 0.25
	var spin := 0.0
	var style := "magic"
	var tint := color.lightened(0.2)
	match kind:
		"quill":
			# The cone points along local Y, which "dart" aims along the velocity.
			_child_mesh(node, _cone_mesh(0.05, 0.32), lit(Color(0.9, 0.85, 0.55), 0.2, 0.4), Vector3.ZERO)
			speed = 0.2
			arc = 0.45
			style = "dart"
		"leaf_bolt":
			_child_mesh(node, dot_mesh(0.12), lit(Color(0.45, 0.85, 0.3), 0.0, 0.8), Vector3.ZERO, Vector3(1.0, 0.25, 1.8))
			speed = 0.34
			arc = 0.5
			style = "flutter"
		"spore_seed", "ember":
			var seed_color := Color(0.75, 0.6, 0.35) if kind == "spore_seed" else Color(1.0, 0.55, 0.2)
			_child_mesh(node, dot_mesh(0.1), lit(seed_color, 0.0, 0.9 if kind == "ember" else 0.2), Vector3.ZERO)
			speed = 0.34
			arc = 1.0
			spin = 10.0
			style = "ball"
		"sound_ring", "sonic_wave":
			var torus := TorusMesh.new()
			torus.inner_radius = 0.16
			torus.outer_radius = 0.22
			_child_mesh(node, torus, additive(tint), Vector3(PI / 2, 0, 0))
			arc = 0.0
			speed = 0.26
			style = ""
		"rune_bolt", "sigil_bolt":
			var box := BoxMesh.new()
			box.size = Vector3(0.24, 0.24, 0.03)
			_child_mesh(node, box, additive(tint), Vector3(0, 0, PI / 4))
			spin = 9.0
		"void_orb":
			_child_mesh(node, dot_mesh(0.14), lit(Color(0.1, 0.05, 0.15), 0.0), Vector3.ZERO)
			_child_mesh(node, dot_mesh(0.2), additive(Color(color, 0.5)), Vector3.ZERO)
			speed = 0.42
			arc = 1.1
			spin = 5.0
			style = "ball"
		"star_dart":
			var prism := PrismMesh.new()
			prism.size = Vector3(0.22, 0.22, 0.05)
			_child_mesh(node, prism, additive(Color(1.0, 0.92, 0.55)), Vector3.ZERO)
			spin = 14.0
			style = ""
		_:
			_child_mesh(node, dot_mesh(0.12), additive(tint), Vector3.ZERO)
	_trail(node, tint)
	var on_arrive := func() -> void:
		_flash(to, 0.3 if not crit else 0.5, tint, 0.14)
		if kind == "sound_ring" or kind == "sonic_wave":
			_ring(to - Vector3(0, 0.5, 0), 0.7, tint, 0.3)
	if delay > 0.0:
		node.visible = false
		add_child(node)
		node.position = from
		var wait := node.create_tween()
		wait.tween_interval(delay)
		wait.tween_callback(func() -> void:
			node.visible = true
			_launch(node, from, to, speed, arc, spin, on_arrive, style))
	else:
		_projectile(node, from, to, speed, arc, spin, on_arrive, style)


func _projectile(node: Node3D, from: Vector3, to: Vector3, duration: float, arc: float, spin: float, on_arrive: Callable,
		style: String = "") -> void:
	add_child(node)
	node.position = from
	_launch(node, from, to, duration, arc, spin, on_arrive, style)


## Flies node from -> to in a ballistic arc (constant horizontal speed under
## gravity; arc is the apex height above the straight line), then calls
## on_arrive. Styles add motion on top:
##   ball      tumbles about its flight axis, stretches with speed, squashes on
##             impact and bounces twice along the ground before fading.
##   ricochet  spins end over end and glances off the target, up and away.
##   dart      points along its velocity the whole way (nose dips as it falls).
##   flutter   sways side to side and rocks, like a leaf.
##   magic     curves out to one side and homes back in.
func _launch(node: Node3D, from: Vector3, to: Vector3, duration: float, arc: float, spin: float, on_arrive: Callable,
		style: String = "") -> void:
	var dir := to - from
	if Vector2(dir.x, dir.z).length() > 0.01:
		node.rotation.y = atan2(dir.x, dir.z)
	var flat := Vector3(dir.x, 0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.01 else Vector3.FORWARD
	var side := flat.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var base_scale := node.scale
	var previous := [from]
	var fly := func(t: float) -> void:
		var p := ProjectileMotion.point(from, to, arc, t)
		match style:
			"flutter":
				p += side * sin(t * TAU * 1.5) * 0.25 * (1.0 - t)
				node.rotation.z = sin(t * TAU * 1.5) * 0.7
			"magic":
				p += side * sin(PI * t) * minf(dir.length() * 0.18, 1.2)
		var velocity := p - (previous[0] as Vector3)
		previous[0] = p
		node.position = p
		match style:
			"dart", "magic":
				if velocity.length() > 0.0001:
					node.look_at(p + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)
					node.rotate_object_local(Vector3.RIGHT, -PI / 2)
			"ball":
				node.rotation.x = t * spin
				var stretch := clampf(velocity.length() / maxf(dir.length() * 0.05, 0.001), 1.0, 1.35)
				node.scale = base_scale * Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))
			_:
				if spin != 0.0:
					node.rotation.x = t * spin
	var land := func() -> void:
		on_arrive.call()
		match style:
			"ball":
				_bounce_away(node, to, flat, base_scale)
			"ricochet":
				_ricochet(node, to, flat, side, spin)
			_:
				node.queue_free()
	var tween := node.create_tween()
	tween.tween_method(fly, 0.0, 1.0, duration)
	tween.tween_callback(land)


## After a ball hits: squash, drop to the ground and bounce twice, each hop
## lower and shorter (restitution ~0.45), then shrink away.
func _bounce_away(node: Node3D, at: Vector3, flat: Vector3, base_scale: Vector3) -> void:
	var ground := at - Vector3(0, 0.75, 0)
	var hops: Array[Vector3] = [ground + flat * 0.5, ground + flat * 0.85, ground + flat * 1.0]
	var heights: Array[float] = [0.0, 0.35, 0.15]
	var tween := node.create_tween()
	tween.tween_property(node, "scale", base_scale * Vector3(1.35, 0.6, 1.35), 0.05)
	tween.tween_property(node, "scale", base_scale, 0.08)
	var start := at
	for i in hops.size():
		var a := start
		var b := hops[i]
		var h := heights[i]
		tween.tween_method(func(t: float) -> void: node.position = ProjectileMotion.point(a, b, h, t), 0.0, 1.0, 0.12 + h * 0.3)
		tween.tween_property(node, "scale", base_scale * Vector3(1.25, 0.7, 1.25), 0.04)
		tween.tween_property(node, "scale", base_scale, 0.05)
		start = b
	tween.tween_property(node, "scale", Vector3.ONE * 0.01, 0.18)
	tween.tween_callback(node.queue_free)


## A thrown tool glances off the target: up, back and to one side, spinning,
## then falls out of sight.
func _ricochet(node: Node3D, at: Vector3, flat: Vector3, side: Vector3, spin: float) -> void:
	var land := at - flat * 0.6 + side * 0.9 - Vector3(0, 0.75, 0)
	var fly := func(t: float) -> void:
		node.position = ProjectileMotion.point(at, land, 0.9, t)
		node.rotation.x = spin * (1.0 + t * 0.6)
	var tween := node.create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.32)
	tween.tween_property(node, "scale", Vector3.ONE * 0.01, 0.12)
	tween.tween_callback(node.queue_free)


func _wrench_node(scale_factor: float = 1.0) -> Node3D:
	var node := Node3D.new()
	var steel := lit(Color(0.78, 0.8, 0.86), 0.9, 0.3)
	var handle := BoxMesh.new()
	handle.size = Vector3(0.06, 0.38, 0.04)
	_child_mesh(node, handle, steel, Vector3.ZERO)
	var jaw := TorusMesh.new()
	jaw.inner_radius = 0.05
	jaw.outer_radius = 0.1
	var jaw_node := _child_mesh(node, jaw, steel, Vector3(0, 0, PI / 2))
	jaw_node.position.y = 0.22
	node.scale = Vector3.ONE * scale_factor
	return node


func _puffball_node() -> Node3D:
	var node := Node3D.new()
	_child_mesh(node, dot_mesh(0.18), lit(Color(0.7, 0.9, 0.45), 0.0, 0.3), Vector3.ZERO)
	for i in 4:
		var spot := _child_mesh(node, dot_mesh(0.05), lit(Color(0.95, 1.0, 0.7), 0.0, 0.5), Vector3.ZERO)
		spot.position = Vector3(cos(i * 1.6) * 0.15, 0.08 * (i % 2), sin(i * 1.6) * 0.15)
	_trail(node, Color(0.55, 0.95, 0.35))
	return node


func _shell(from: Vector3, to: Vector3, delay: float) -> void:
	var node := Node3D.new()
	_child_mesh(node, dot_mesh(0.13), lit(Color(0.15, 0.15, 0.18), 0.8), Vector3.ZERO)
	_child_mesh(node, dot_mesh(0.18), additive(Color(1.0, 0.55, 0.2, 0.45)), Vector3.ZERO)
	_trail(node, Color(0.5, 0.48, 0.45), 0.09)
	var ground := to - Vector3(0, 0.75, 0)
	add_child(node)
	node.position = from
	node.visible = delay <= 0.0
	var wait := node.create_tween()
	wait.tween_interval(maxf(delay, 0.001))
	wait.tween_callback(func() -> void:
		node.visible = true
		_launch(node, from, ground, 0.5, 2.2, 6.0, func() -> void: _explosion(ground, 0.55), "dart"))


func _explosion(at: Vector3, radius: float) -> void:
	_flash(at + Vector3(0, 0.3, 0), radius, Color(1.0, 0.6, 0.2), 0.22)
	_ring(at + Vector3(0, 0.05, 0), radius * 1.3, Color(1.0, 0.5, 0.15), 0.35)
	_sparks(at + Vector3(0, 0.2, 0), Color(1.0, 0.6, 0.2), 10, 3.0)
	_cloud(at + Vector3(0, 0.4, 0), radius * 0.6, Color(0.35, 0.32, 0.3), 1.2, 6)


func _muzzle_flash(at: Vector3, color: Color) -> void:
	_flash(at, 0.3, color, 0.1)
	_cloud(at, 0.2, Color(0.5, 0.48, 0.45), 0.6, 3)


## A flat steam or fire cone from a nozzle toward a point.
func _cone(from: Vector3, to: Vector3, width: float, color: Color, life: float, puffs: int) -> void:
	var length := from.distance_to(to) + 0.4
	var mesh := CylinderMesh.new()
	mesh.top_radius = width
	mesh.bottom_radius = 0.06
	mesh.height = length
	mesh.radial_segments = 12
	mesh.cap_top = false
	mesh.cap_bottom = false
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := additive(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var dir := (to - from).normalized()
	_orient(node, from, from + dir * length)
	var tween := node.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)
	var steam := _particles(Color(1.0, 0.7, 0.4, 0.7), puffs, life * 1.6, 0.12, true)
	steam.position = from
	steam.direction = dir
	steam.spread = rad_to_deg(atan2(width, length))
	steam.initial_velocity_min = length / (life * 1.6) * 1.4
	steam.initial_velocity_max = length / (life * 1.6) * 2.0
	steam.damping_min = 1.0
	steam.damping_max = 2.0
	steam.gravity = Vector3(0, 0.5, 0)
	steam.explosiveness = 0.6
	_grow(steam, 0.6, 2.2)
	add_child(steam)
	_free_after(steam, life * 1.6 + 0.2)


func _lightning(a: Vector3, b: Vector3, color: Color, life: float) -> void:
	var node := Node3D.new()
	node.name = "Lightning"
	add_child(node)
	var segments := 7
	var points: Array[Vector3] = [a]
	var side := (b - a).cross(Vector3.UP).normalized()
	for i in range(1, segments):
		var t := float(i) / segments
		var jitter := side * _rng.randf_range(-0.3, 0.3) + Vector3(0, _rng.randf_range(-0.22, 0.22), 0)
		points.append(a.lerp(b, t) + jitter)
	points.append(b)
	var core := additive(Color(0.9, 0.97, 1.0))
	var glow := additive(Color(color, 0.45))
	for i in points.size() - 1:
		node.add_child(_segment(points[i], points[i + 1], 0.025, core))
		node.add_child(_segment(points[i], points[i + 1], 0.07, glow))
	var tween := node.create_tween().set_parallel()
	tween.tween_property(core, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_EXPO)
	tween.tween_property(glow, "albedo_color:a", 0.0, life)
	tween.chain().tween_callback(node.queue_free)


## A static jagged lightning line, kept by the caller (Coil Weaver tethers).
func lightning_line(a: Vector3, b: Vector3, color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = "Tether"
	var points: Array[Vector3] = [a]
	var side := (b - a).cross(Vector3.UP).normalized()
	for i in range(1, 6):
		points.append(a.lerp(b, i / 6.0) + side * _rng.randf_range(-0.18, 0.18) + Vector3(0, _rng.randf_range(-0.12, 0.12), 0))
	points.append(b)
	var core := additive(Color(0.85, 0.97, 1.0, 0.95))
	var glow := additive(Color(color, 0.35))
	for i in points.size() - 1:
		node.add_child(_segment(points[i], points[i + 1], 0.02, core))
		node.add_child(_segment(points[i], points[i + 1], 0.06, glow))
	add_child(node)
	return node


func _segment(a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 1.0
	mesh.radial_segments = 5
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orient(node, a, b)
	return node


## Points a unit-height Y-axis mesh from a to b (scaling its height).
func _orient(node: Node3D, a: Vector3, b: Vector3) -> void:
	var up := b - a
	var length := up.length()
	if length < 0.001:
		return
	up /= length
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var height := 1.0
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh is CylinderMesh:
		height = (mesh_node.mesh as CylinderMesh).height
	node.basis = Basis(side, up * (length / height), side.cross(up))
	node.position = (a + b) * 0.5


func _beam(a: Vector3, b: Vector3, color: Color, radius: float, life: float) -> void:
	var material := additive(color)
	var node := _segment(a, b, radius, material)
	add_child(node)
	var tween := node.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)


func _channel_rig(color: Color) -> Node3D:
	var rig := Node3D.new()
	var core := _segment(Vector3.ZERO, Vector3.UP, 0.05, additive(Color(1.0, 0.98, 0.85)))
	core.name = "Core"
	rig.add_child(core)
	var glow := _segment(Vector3.ZERO, Vector3.UP, 0.14, additive(Color(color, 0.45)))
	glow.name = "Glow"
	rig.add_child(glow)
	var end := _particles(Color(1.0, 0.85, 0.4), 14, 0.4, 0.04, false)
	end.name = "End"
	end.direction = Vector3.UP
	end.spread = 80.0
	end.initial_velocity_min = 1.5
	end.initial_velocity_max = 3.0
	end.gravity = Vector3(0, -5, 0)
	rig.add_child(end)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.55
	disc.bottom_radius = 0.55
	disc.height = 0.02
	ground.mesh = disc
	ground.material_override = additive(Color(1.0, 0.75, 0.25, 0.5))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(ground)
	return rig


## A crescent slash ribbon facing the camera side (+Z), centred on at.
func _slash(at: Vector3, radius: float, color: Color, life: float, tilt: float) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 14
	for i in steps + 1:
		var t := float(i) / steps
		var angle := lerpf(-1.2, 1.2, t)
		var thickness := 0.22 * sin(t * PI)
		var dir := Vector3(sin(angle), cos(angle), 0)
		mesh.surface_set_color(Color(color, sin(t * PI)))
		mesh.surface_add_vertex(dir * radius)
		mesh.surface_set_color(Color(color, 0.0))
		mesh.surface_add_vertex(dir * (radius - thickness))
	mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := additive(Color(1, 1, 1))
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.rotation = Vector3(0, 0, tilt)
	add_child(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "rotation:z", tilt + 1.4, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life).set_delay(life * 0.3)
	tween.chain().tween_callback(node.queue_free)


func _claws(at: Vector3, color: Color, size: float) -> void:
	for i in 3:
		var offset := Vector3((i - 1) * 0.16 * size, 0, 0.05)
		_slash(at + offset, size * 0.6, color, 0.22, 0.5 + i * 0.05)


func _pendulum(target: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.name = "Pendulum"
	pivot.position = target + Vector3(0, 2.6, 0)
	add_child(pivot)
	var brass := lit(Color(1.0, 0.8, 0.3), 0.9, 0.6)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.035
	rod.bottom_radius = 0.035
	rod.height = 2.2
	var rod_node := _child_mesh(pivot, rod, brass, Vector3.ZERO)
	rod_node.position.y = -1.1
	var bob := CylinderMesh.new()
	bob.top_radius = 0.38
	bob.bottom_radius = 0.38
	bob.height = 0.08
	var bob_node := _child_mesh(pivot, bob, brass, Vector3(PI / 2, 0, 0))
	bob_node.position.y = -2.2
	pivot.rotation.z = -1.3
	var tween := pivot.create_tween()
	tween.tween_property(pivot, "rotation:z", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_slash(target, 1.2, Color(1.0, 0.85, 0.35), 0.3, -0.8)
		_ring(target - Vector3(0, 0.6, 0), 1.2, Color(1.0, 0.82, 0.3), 0.35)
		_gears(target, 10))
	tween.tween_property(pivot, "rotation:z", 1.0, 0.25).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(pivot, "scale", Vector3(0.01, 0.01, 0.01), 0.25).set_delay(0.05)
	tween.tween_callback(pivot.queue_free)


func _gears(at: Vector3, amount: int) -> void:
	var gear := CylinderMesh.new()
	gear.top_radius = 0.07
	gear.bottom_radius = 0.07
	gear.height = 0.025
	gear.radial_segments = 8
	var particles := _particles(Color(1.0, 0.82, 0.35), amount, 0.6, 0.0, true)
	particles.mesh = gear
	particles.material_override = lit(Color(1.0, 0.8, 0.3), 0.9, 0.8)
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 3.5
	particles.gravity = Vector3(0, -8, 0)
	particles.angular_velocity_min = -540.0
	particles.angular_velocity_max = 540.0
	particles.position = at
	add_child(particles)
	_free_after(particles, 0.8)


func _thorns(at: Vector3, amount: int) -> void:
	var particles := _particles(Color(0.8, 0.15, 0.2), amount, 0.5, 0.0, true)
	particles.mesh = _cone_mesh(0.03, 0.12)
	particles.material_override = lit(Color(0.75, 0.15, 0.2), 0.1, 0.5)
	particles.direction = Vector3(0, 0.6, 1)
	particles.spread = 80.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 3.0
	particles.gravity = Vector3(0, -7, 0)
	particles.position = at
	add_child(particles)
	_free_after(particles, 0.7)
	_sparks(at, Color(0.5, 0.9, 0.3), amount / 2, 2.0)


func _sparks(at: Vector3, color: Color, amount: int, speed: float) -> void:
	var particles := _particles(color, maxi(amount, 1), 0.45, 0.04, true)
	particles.direction = Vector3.UP
	particles.spread = 90.0
	particles.initial_velocity_min = speed * 0.5
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0, -6, 0)
	particles.position = at
	add_child(particles)
	_free_after(particles, 0.6)


func _motes(at: Vector3, color: Color, amount: int) -> void:
	var particles := _particles(color, amount, 1.0, 0.05, true)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.6
	particles.direction = Vector3.UP
	particles.spread = 10.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 1.8
	particles.gravity = Vector3.ZERO
	particles.explosiveness = 0.5
	particles.position = at
	add_child(particles)
	_free_after(particles, 1.3)


func _cloud(at: Vector3, radius: float, color: Color, life: float, amount: int) -> void:
	var particles := _particles(Color(color, 0.55), amount, life, 0.16, true, true)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius * 0.5
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = radius * 0.3
	particles.initial_velocity_max = radius * 0.9
	particles.damping_min = 1.0
	particles.damping_max = 2.0
	particles.gravity = Vector3(0, 0.2, 0)
	_grow(particles, 0.8, 2.2 * maxf(radius, 0.5))
	particles.position = at
	add_child(particles)
	_free_after(particles, life + 0.2)


func _vortex(at: Vector3, color: Color) -> void:
	var node := Node3D.new()
	node.position = at - Vector3(0, 0.6, 0)
	add_child(node)
	for i in 3:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.3 + i * 0.22
		torus.outer_radius = 0.36 + i * 0.22
		var ring := _child_mesh(node, torus, additive(Color(color, 0.7 - i * 0.15)), Vector3.ZERO)
		ring.position.y = i * 0.08
	_child_mesh(node, dot_mesh(0.25), lit(Color(0.05, 0.02, 0.08), 0.0), Vector3.ZERO)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "rotation:y", 6.0, 0.6)
	tween.tween_property(node, "scale", Vector3(0.05, 1.0, 0.05), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)


func _rune(at: Vector3, color: Color) -> void:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.24
	torus.outer_radius = 0.29
	var material := additive(color)
	_child_mesh(node, torus, material, Vector3(PI / 2, 0, 0))
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.3, 0.02)
	_child_mesh(node, box, material, Vector3(0, 0, PI / 4))
	_child_mesh(node, box, material, Vector3.ZERO)
	node.scale = Vector3.ONE * 0.3
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation:z", PI / 2, 0.6)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.tween_callback(node.queue_free)


func _flash(at: Vector3, radius: float, color: Color, life: float) -> void:
	var material := additive(Color(color, 0.85))
	var node := MeshInstance3D.new()
	node.mesh = dot_mesh(1.0)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3.ONE * radius * 0.3
	add_child(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * radius, life).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life)
	tween.chain().tween_callback(node.queue_free)


func _dome(at: Vector3, radius: float, color: Color, life: float) -> void:
	var material := additive(Color(color, 0.35))
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 1.0
	mesh.is_hemisphere = true
	mesh.radial_segments = 20
	mesh.rings = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3.ONE * radius * 0.5
	add_child(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3.ONE * radius, life * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life).set_delay(life * 0.3)
	tween.chain().tween_callback(node.queue_free)


func _ring(at: Vector3, radius: float, color: Color, life: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var material := additive(color)
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.scale = Vector3(radius * 0.2, 1.0, radius * 0.2)
	add_child(node)
	var tween := node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(radius, 1.0, radius), life).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, life)
	tween.chain().tween_callback(node.queue_free)


func _trail(node: Node3D, color: Color, size: float = 0.06) -> void:
	var trail := _particles(Color(color, 0.7), 12, 0.3, size, false)
	trail.local_coords = false
	trail.direction = Vector3.UP
	trail.spread = 180.0
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.2
	trail.gravity = Vector3.ZERO
	_grow(trail, 1.0, 0.2)
	node.add_child(trail)


func _particles(color: Color, amount: int, life: float, size: float, one_shot: bool, smoky: bool = false) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = maxi(amount, 1)
	particles.lifetime = life
	particles.one_shot = one_shot
	particles.explosiveness = 1.0 if one_shot else 0.0
	particles.mesh = dot_mesh(size if size > 0.0 else 0.04)
	particles.material_override = soft(Color(1, 1, 1)) if smoky else additive(Color(1, 1, 1))
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	particles.color_ramp = ramp
	particles.emitting = true
	return particles


func _grow(particles: CPUParticles3D, start: float, end: float) -> void:
	var curve := Curve.new()
	curve.max_value = maxf(start, end)
	curve.add_point(Vector2(0, start))
	curve.add_point(Vector2(1, end))
	particles.scale_amount_curve = curve


func _free_after(node: Node3D, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)


func _child_mesh(parent: Node3D, mesh: Mesh, material: Material, rot: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.rotation = rot
	node.scale = scl
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _cone_mesh(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh


func _targets(ctx: Dictionary, fallback: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector3 in ctx.get("targets", []) as Array:
		out.append(p)
	if out.is_empty() and ctx.get("target") is Vector3:
		out.append(fallback)
	return out
