class_name UnitRig
extends Node3D
## A procedural chibi figure for one card, built from primitive meshes, with
## its idle loop and attack poses. Every one of the 20 cards has its own
## builder below; all art is original and drawn in code.
##
## Parts that animate are registered by name (body, head, arm, prop, back,
## halo, wing_l, wing_r, tail, spin, orb). Each frame the rig resets them to
## their rest transforms, adds the idle loop, then the pose for the current
## UnitAnimState. The figure faces +Z (the camera) at rest and turns toward
## its target while attacking.

const S := UnitAnimState.State
## Chibi proportions: heads are scaled up and lifted after each figure is
## built, so every card gets the big-headed look.
const HEAD_SCALE: float = 1.3
const HEAD_LIFT: float = 0.08
## The whole figure is drawn a bit bigger so units fill their tiles.
const FIGURE_SCALE: float = 1.15
## Thick dark outline drawn as an inverted hull (metres of growth).
const OUTLINE_WIDTH: float = 0.028
const OUTLINE_COLOR: Color = Color(0.09, 0.06, 0.05)
## Colours are pushed a little brighter and more saturated for a toy look.
const SATURATION_BOOST: float = 1.18

static var _outline: StandardMaterial3D

var look: Dictionary = {}
var figure: String = "generic"
var idle_style: String = "breathe"
var pose: String = "cast"

var _parts: Dictionary = {}       # name -> Node3D
var _rest: Dictionary = {}        # name -> Transform3D
var _idle: Array[Array] = []      # [part name, channel, amplitude, frequency, phase]
var _glow: Array[StandardMaterial3D] = []
var _glow_base: Array[float] = []
var _muzzle: Marker3D
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _yaw: float = 0.0
var _target_yaw: float = 0.0
var _last_tap: int = -1
var _primary: Color
var _secondary: Color
var _accent: Color


func _init(card_look: Dictionary = {}) -> void:
	name = "Rig"
	look = card_look
	figure = str(look.get("figure", "generic"))
	idle_style = str(look.get("idle", "breathe"))
	pose = str(look.get("pose", "cast"))


func _ready() -> void:
	_primary = UnitLook.color(look, 0)
	_secondary = UnitLook.color(look, 1)
	_accent = UnitLook.color(look, 2)
	var body := _pivot("body", Vector3.ZERO, self)
	_muzzle = Marker3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, 1.1, 0.3)
	body.add_child(_muzzle)
	var builder := "_build_" + figure
	if has_method(builder):
		call(builder, body)
	else:
		_build_generic(body)
	_chibi_head()
	_stylise(self)
	scale = Vector3.ONE * FIGURE_SCALE
	_breath()


## Where projectiles and beams leave the figure, in world space.
func muzzle_position() -> Vector3:
	return _muzzle.global_position


func has_part(part: String) -> bool:
	return _parts.has(part)


## Turns toward a world point while attacking (yaw only).
func face(world_point: Vector3) -> void:
	var local := world_point - global_position
	if Vector2(local.x, local.z).length() > 0.05:
		_target_yaw = atan2(local.x, local.z)


func face_front() -> void:
	_target_yaw = 0.0


## Poses the figure for this frame.
func animate(time: float, anim: UnitAnimState, delta: float) -> void:
	for part: String in _rest:
		(_parts[part] as Node3D).transform = _rest[part] as Transform3D
	for entry in _idle:
		_apply(str(entry[0]), str(entry[1]), float(entry[2]) * sin(TAU * float(entry[3]) * time + float(entry[4])))
	_idle_extras(time)
	var swing := _swing(anim)
	var glow := 0.0
	match anim.state:
		S.WINDUP, S.STRIKE, S.RECOVER:
			_pose(swing)
			glow = absf(swing)
		S.CAST:
			var pulse := sin(PI * anim.progress())
			_pose(pulse)
			_apply("body", "py", 0.18 * pulse)
			_apply("body", "s", 0.1 * pulse)
			glow = pulse
		S.CHANNEL:
			_pose(0.8 + 0.08 * sin(time * 18.0))
			_apply("body", "py", 0.12)
			_apply("halo", "ry", time * 6.0)
			glow = 0.9 + 0.1 * sin(time * 25.0)
		S.JAMMED:
			_apply("body", "rz", 0.07 * sin(time * 38.0))
	if not anim.is_attacking() and anim.state != S.CHANNEL:
		_target_yaw = lerpf(_target_yaw, 0.0, minf(delta * 1.5, 1.0))
	_yaw = lerp_angle(_yaw, _target_yaw, minf(delta * 12.0, 1.0))
	rotation.y = _yaw
	for i in _glow.size():
		_glow[i].emission_energy_multiplier = _glow_base[i] * (1.0 + 2.2 * glow)


## -1 (wound back) .. +1 (follow-through) across windup, strike and recover.
func _swing(anim: UnitAnimState) -> float:
	var p := anim.progress()
	match anim.state:
		S.WINDUP:
			return -ease(p, 0.6)
		S.STRIKE:
			return lerpf(-1.0, 1.0, ease(p, 0.4))
		S.RECOVER:
			return 1.0 - ease(p, 1.6)
	return 0.0


func _pose(a: float) -> void:
	var fwd := maxf(a, 0.0)
	var back := maxf(-a, 0.0)
	match pose:
		"throw":
			_apply("arm", "rx", -a * 1.5)
			_apply("body", "rx", a * 0.12)
		"pump":
			_apply("body", "sy", -0.14 * fwd + 0.08 * back)
			_apply("back", "sz", -0.45 * fwd + 0.2 * back)
			_apply("arm", "rx", -a * 0.6)
		"zap":
			_apply("arm", "rz", 0.9 * fwd)
			_apply("spin", "ry", a * 3.0)
			_apply("body", "py", 0.08 * absf(a))
		"swing":
			_apply("prop", "rz", -a * 1.5)
			_apply("body", "ry", a * 0.25)
		"thrust":
			_apply("prop", "pz", a * 0.55)
			_apply("body", "pz", a * 0.15)
			_apply("body", "rx", a * 0.12)
		"lob":
			_apply("body", "sy", -0.22 * back + 0.12 * fwd)
			_apply("body", "py", 0.18 * fwd)
		"lunge":
			_apply("body", "pz", 0.75 * fwd - 0.12 * back)
			_apply("body", "rx", 0.3 * fwd - 0.15 * back)
			_apply("head", "rx", -0.3 * fwd)
		"recoil":
			_apply("body", "pz", -0.25 * fwd + 0.05 * back)
			_apply("prop", "rx", -0.25 * fwd)
			_apply("body", "sy", -0.06 * fwd)
		"cast":
			_apply("arm", "rx", -1.3 * fwd + 0.3 * back)
			_apply("prop", "rx", -0.5 * fwd)
			_apply("orb", "s", 0.45 * fwd)
		"toll":
			_apply("prop", "rz", a * 0.9)
			_apply("arm", "rz", a * 0.4)
		"quill":
			_apply("arm", "rx", -a * 0.9)
			_apply("body", "rx", a * 0.08)
		"croon":
			_apply("head", "rx", -0.35 * absf(a))
			_apply("body", "s", 0.07 * absf(a))
			_apply("orb", "s", 0.5 * fwd)
		"channel":
			_apply("arm", "rx", -1.6 * absf(a))
			_apply("wing_l", "rz", 0.35 * absf(a))
			_apply("wing_r", "rz", -0.35 * absf(a))
			_apply("orb", "s", 0.6 * absf(a))


## Idle details that are not plain sine waves.
func _idle_extras(time: float) -> void:
	match idle_style:
		"tinker":
			# Hammer taps: sharp strikes about 1.4 times a second, with sparks.
			var cycle := fmod(time * 1.4, 1.0)
			_apply("arm", "rx", -0.9 * pow(maxf(sin(cycle * TAU), 0.0), 3.0))
			var tap := int(floor(time * 1.4))
			if cycle > 0.5 and tap != _last_tap and _sparks != null:
				_last_tap = tap
				_sparks.restart()
		"bounce":
			var hop := absf(sin(time * PI * 1.2))
			_apply("body", "py", 0.1 * hop)
			_apply("body", "sy", 0.06 * (hop - 0.5))
		"hover", "crackle":
			_apply("spin", "ry", time * (9.0 if idle_style == "hover" else 2.5))
		"channel":
			_apply("halo", "ry", time * 1.2)


func _breath() -> void:
	match idle_style:
		"bounce", "hover":
			pass
		"channel":
			_idle.append(["body", "py", 0.06, 0.4, 0.0])
			_idle.append(["orb", "s", 0.12, 1.1, 0.0])
			_idle.append(["wing_l", "rz", 0.12, 0.45, 0.0])
			_idle.append(["wing_r", "rz", -0.12, 0.45, 0.0])
		"smoke":
			_idle.append(["body", "sy", 0.035, 0.35, 0.0])
			_idle.append(["back", "sz", 0.12, 0.35, 0.0])
		"sway":
			_idle.append(["body", "sy", 0.02, 0.5, 0.0])
			_idle.append(["prop", "rz", 0.18, 0.35, 0.0])
			_idle.append(["pendulum", "rz", 0.55, 0.5, 0.0])
		"sniff":
			_idle.append(["body", "sy", 0.03, 0.7, 0.0])
			_idle.append(["head", "rx", 0.12, 1.4, 0.0])
			_idle.append(["tail", "ry", 0.45, 2.0, 0.0])
		"ring":
			_idle.append(["body", "sy", 0.025, 0.5, 0.0])
			_idle.append(["prop", "rz", 0.3, 0.75, 0.0])
		"write":
			_idle.append(["body", "sy", 0.025, 0.5, 0.0])
			_idle.append(["arm", "rx", 0.22, 1.8, 0.0])
			_idle.append(["head", "rx", 0.06, 0.5, 1.0])
		"crackle":
			_idle.append(["body", "sy", 0.025, 0.6, 0.0])
			_idle.append(["orb", "s", 0.15, 3.0, 0.0])
		_:
			_idle.append(["body", "sy", 0.03, 0.5, 0.0])
			_idle.append(["head", "rz", 0.05, 0.3, 0.0])
	if idle_style == "hover":
		_idle.append(["body", "py", 0.08, 0.5, 0.0])
		_idle.append(["body", "rz", 0.03, 0.3, 0.0])


func _apply(part: String, channel: String, value: float) -> void:
	var node := _parts.get(part) as Node3D
	if node == null:
		return
	match channel:
		"rx": node.rotate_object_local(Vector3.RIGHT, value)
		"ry": node.rotate_object_local(Vector3.UP, value)
		"rz": node.rotate_object_local(Vector3.BACK, value)
		"px": node.position.x += value
		"py": node.position.y += value
		"pz": node.position.z += value
		"sy": node.scale.y *= 1.0 + value
		"sz": node.scale.z *= 1.0 + value
		"s": node.scale *= 1.0 + value


# --- Cartoon style -----------------------------------------------------------------

func _chibi_head() -> void:
	var head := _parts.get("head") as Node3D
	if head == null:
		return
	head.scale = Vector3.ONE * HEAD_SCALE
	head.position.y += HEAD_LIFT
	_rest["head"] = head.transform


## Toon shading, a rim light, brighter colours and a dark outline on every
## solid part of the figure.
func _stylise(node: Node) -> void:
	for child in node.get_children():
		_stylise(child)
	var mesh := node as MeshInstance3D
	if mesh == null:
		return
	var material := mesh.material_override as StandardMaterial3D
	if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	if material.next_pass != null:
		return  # shared by several parts and already styled
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.specular_mode = BaseMaterial3D.SPECULAR_TOON
	material.rim_enabled = true
	material.rim = 0.35
	material.rim_tint = 0.6
	material.metallic = minf(material.metallic, 0.35)
	var c := material.albedo_color
	material.albedo_color = Color.from_hsv(c.h, clampf(c.s * SATURATION_BOOST, 0.0, 1.0), clampf(c.v * 1.06, 0.0, 1.0), c.a)
	material.next_pass = outline_material()


static func outline_material() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.albedo_color = OUTLINE_COLOR
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = OUTLINE_WIDTH
	return _outline


# --- Building blocks -------------------------------------------------------------

func _pivot(part: String, at: Vector3, parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.name = part.capitalize().replace(" ", "")
	node.position = at
	parent.add_child(node)
	_parts[part] = node
	_rest[part] = node.transform
	return node


func _mat(color: Color, metallic: float = 0.1, roughness: float = 0.6) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _glow_mat(color: Color, energy: float = 1.2) -> StandardMaterial3D:
	var material := _mat(color.lightened(0.2), 0.0, 0.4)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	_glow.append(material)
	_glow_base.append(energy)
	return material


func _add(mesh: Mesh, at: Vector3, material: Material, parent: Node3D, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = rot
	node.scale = scl
	parent.add_child(node)
	return node


func _sphere(radius: float, at: Vector3, material: Material, parent: Node3D, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _add(mesh, at, material, parent, Vector3.ZERO, scl)


func _cyl(top: float, bottom: float, height: float, at: Vector3, material: Material, parent: Node3D, rot: Vector3 = Vector3.ZERO, segments: int = 14) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return _add(mesh, at, material, parent, rot)


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, material, parent, rot)


func _torus(inner: float, outer: float, at: Vector3, material: Material, parent: Node3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 20
	mesh.ring_segments = 8
	return _add(mesh, at, material, parent, rot)


## A head with two dark eyes and a glint, facing +Z.
func _head(radius: float, at: Vector3, color: Color, parent: Node3D, eye_color: Color = Color(0.3, 0.2, 0.12), mood: String = "calm") -> Node3D:
	var head := _pivot("head", at, parent)
	_sphere(radius, Vector3.ZERO, _mat(color, 0.0, 0.7), head)
	_face(head, radius, color, eye_color, mood)
	_sphere(radius * 0.13, Vector3(0, -radius * 0.12, radius * 0.95), _mat(color.darkened(0.06), 0.0, 0.7), head, Vector3(1.0, 0.85, 0.8))  # nose
	for side: float in [-1.0, 1.0]:
		_sphere(radius * 0.13, Vector3(side * radius * 0.55, -radius * 0.22, radius * 0.78), _mat(Color(0.95, 0.55, 0.5), 0.0, 0.8), head, Vector3(1.0, 0.6, 0.3))  # blush
	return head


func _arm(at: Vector3, parent: Node3D, color: Color, length: float = 0.42, skin: Color = Color(0.96, 0.78, 0.62)) -> Node3D:
	var arm := _pivot("arm", at, parent)
	_sphere(0.1, Vector3.ZERO, _mat(color), arm)  # shoulder
	_cyl(0.075, 0.1, length, Vector3(0, -length * 0.5, 0), _mat(color), arm)  # sleeve
	_torus(0.06, 0.1, Vector3(0, -length + 0.03, 0), _mat(color.darkened(0.25), 0.3, 0.5), arm)  # cuff
	_sphere(0.085, Vector3(0, -length - 0.04, 0.01), _mat(skin, 0.0, 0.7), arm, Vector3(1.0, 1.1, 0.9))  # hand
	return arm


func _robe(parent: Node3D, color: Color, trim: Color, height: float = 0.95, radius: float = 0.44) -> void:
	var cloth := _mat(color, 0.05, 0.75)
	var trim_mat := _mat(trim, 0.6, 0.35)
	_cyl(radius * 0.5, radius, height, Vector3(0, height * 0.5 + 0.02, 0), cloth, parent)
	_box(Vector3(radius * 0.55, height * 0.8, 0.04), Vector3(0, height * 0.42, radius * 0.72), _mat(color.darkened(0.25), 0.05, 0.75), parent, Vector3(0.32, 0, 0))  # front panel
	_torus(radius - 0.06, radius + 0.03, Vector3(0, 0.06, 0), trim_mat, parent)  # hem
	_torus(radius * 0.52, radius * 0.64, Vector3(0, height * 0.6, 0), _mat(trim.darkened(0.15), 0.3, 0.5), parent)  # sash
	_sphere(0.05, Vector3(0, height * 0.6, radius * 0.6), trim_mat, parent, Vector3(1.0, 1.0, 0.6))  # sash clasp
	_cyl(radius * 0.5, radius * 0.62, 0.1, Vector3(0, height - 0.02, 0), trim_mat, parent)  # collar
	for side: float in [-1.0, 1.0]:
		_sphere(0.09, Vector3(side * 0.13, 0.05, radius * 0.82), _mat(Color(0.33, 0.21, 0.13), 0.0, 0.5), parent, Vector3(0.9, 0.6, 1.3))  # boots
	# Shoulders and a resting off-hand, so robed figures read as people, not cones.
	_sphere(radius * 0.62, Vector3(0, height - 0.1, 0), cloth, parent, Vector3(1.25, 0.55, 0.9))
	var off := _pivot("arm_l", Vector3(-radius * 0.72, height - 0.12, 0.03), parent)
	_cyl(0.075, 0.11, 0.36, Vector3(-0.02, -0.17, 0.04), cloth, off, Vector3(0.25, 0, -0.12))
	_torus(0.07, 0.11, Vector3(-0.04, -0.34, 0.09), trim_mat, off, Vector3(0.25, 0, -0.12))
	_sphere(0.075, Vector3(-0.04, -0.4, 0.11), _mat(Color(0.96, 0.78, 0.62), 0.0, 0.7), off)


func _hood(head: Node3D, radius: float, color: Color) -> void:
	_sphere(radius * 1.12, Vector3(0, radius * 0.12, -radius * 0.18), _mat(color, 0.05, 0.8), head, Vector3(1.0, 1.05, 0.95))
	_torus(radius * 0.85, radius * 1.08, Vector3(0, radius * 0.1, radius * 0.45), _mat(color.darkened(0.2), 0.05, 0.8), head, Vector3(PI / 2 - 0.2, 0, 0))  # hood rim
	_cyl(0.0, radius * 0.4, radius * 0.9, Vector3(0, radius * 0.6, -radius * 0.95), _mat(color, 0.05, 0.8), head, Vector3(-1.1, 0, 0))  # hood tip


func _halo(at: Vector3, parent: Node3D, color: Color, radius: float = 0.28) -> void:
	var halo := _pivot("halo", at, parent)
	_torus(radius - 0.04, radius, Vector3.ZERO, _glow_mat(color, 1.6), halo)


func _wings(at: Vector3, parent: Node3D, color: Color, span: float = 0.7) -> void:
	for side: float in [-1.0, 1.0]:
		var wing := _pivot("wing_l" if side < 0.0 else "wing_r", at + Vector3(side * 0.12, 0, -0.18), parent)
		for i in 3:
			var feather := PrismMesh.new()
			feather.size = Vector3(0.22, span - i * 0.16, 0.05)
			_add(feather, Vector3(side * (0.18 + i * 0.13), 0.1 - i * 0.1, -0.02 * i), _mat(color.darkened(i * 0.08), 0.15, 0.5), wing,
				Vector3(0, 0, side * (-1.1 + i * 0.25)))


func _orb(at: Vector3, parent: Node3D, color: Color, radius: float = 0.11) -> void:
	var orb := _pivot("orb", at, parent)
	_sphere(radius, Vector3.ZERO, _glow_mat(color, 2.0), orb)


func _make_sparks(at: Vector3, parent: Node3D, color: Color) -> void:
	_sparks = CPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.position = at
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 8
	_sparks.lifetime = 0.35
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.2
	_sparks.initial_velocity_max = 2.4
	_sparks.gravity = Vector3(0, -6, 0)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.0
	_sparks.mesh = CardVfx.dot_mesh(0.035)
	_sparks.material_override = CardVfx.additive(color)
	parent.add_child(_sparks)


func _make_smoke(at: Vector3, parent: Node3D, color: Color) -> void:
	_smoke = CPUParticles3D.new()
	_smoke.name = "Smoke"
	_smoke.position = at
	_smoke.amount = 10
	_smoke.lifetime = 1.6
	_smoke.direction = Vector3(0, 1, -0.2)
	_smoke.spread = 12.0
	_smoke.initial_velocity_min = 0.35
	_smoke.initial_velocity_max = 0.6
	_smoke.gravity = Vector3(0, 0.15, 0)
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	_smoke.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color, 0.55))
	ramp.set_color(1, Color(color.lightened(0.3), 0.0))
	_smoke.color_ramp = ramp
	_smoke.mesh = CardVfx.dot_mesh(0.09)
	_smoke.material_override = CardVfx.soft(Color(1, 1, 1))
	parent.add_child(_smoke)


# --- The 20 figures ---------------------------------------------------------------

## Tinkerer Pip: a goggled gnome tinkerer tapping with a wrench-hammer.
func _build_gnome(body: Node3D) -> void:
	# Tinkerer Pip, detailed pass (docs/ART_STYLE): a wiry goblin mechanic,
	# goggles up, leather vest over a work shirt, tool belt, big brass wrench.
	var skin := Color(0.47, 0.7, 0.27)
	var leather := Color(0.55, 0.32, 0.17)
	var shirt := Color(0.93, 0.84, 0.62)
	var trousers := Color(0.3, 0.33, 0.4)
	var boot := Color(0.33, 0.2, 0.12)
	var brass := Color(0.92, 0.68, 0.24)
	var steel := Color(0.68, 0.72, 0.8)
	# Boots and legs.
	for side: float in [-1.0, 1.0]:
		_sphere(0.1, Vector3(side * 0.11, 0.07, 0.04), _mat(boot, 0.0, 0.5), body, Vector3(1.0, 0.75, 1.45))
		_cyl(0.075, 0.085, 0.22, Vector3(side * 0.1, 0.22, 0), _mat(trousers), body)
		_torus(0.07, 0.1, Vector3(side * 0.1, 0.14, 0), _mat(boot.lightened(0.1)), body)  # boot cuff
	# Torso: shirt, leather vest panels, belt, buckle, pouch, shoulder pad.
	_sphere(0.25, Vector3(0, 0.5, 0), _mat(shirt), body, Vector3(1.0, 1.1, 0.82))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.15, 0.36, 0.07), Vector3(side * 0.12, 0.52, 0.17), _mat(leather, 0.0, 0.55), body, Vector3(0, side * 0.35, 0))
		_sphere(0.022, Vector3(side * 0.06, 0.6, 0.215), _mat(brass, 0.8, 0.3), body)  # vest studs
		_sphere(0.022, Vector3(side * 0.06, 0.48, 0.215), _mat(brass, 0.8, 0.3), body)
	_torus(0.22, 0.27, Vector3(0, 0.34, 0), _mat(leather.darkened(0.25), 0.0, 0.5), body, Vector3.ZERO)  # belt
	_box(Vector3(0.1, 0.08, 0.04), Vector3(0, 0.34, 0.25), _mat(brass, 0.85, 0.25), body)  # buckle
	_box(Vector3(0.11, 0.12, 0.08), Vector3(-0.24, 0.3, 0.08), _mat(leather, 0.0, 0.6), body, Vector3(0, -0.6, 0))  # pouch
	_cyl(0.015, 0.015, 0.14, Vector3(-0.27, 0.36, -0.06), _mat(steel, 0.9, 0.3), body, Vector3(0.3, 0, 0.2))  # screwdriver
	_sphere(0.12, Vector3(-0.25, 0.7, 0), _mat(trousers.lightened(0.1), 0.7, 0.35), body, Vector3(1.1, 0.55, 1.0))  # shoulder pad
	for i in 3:
		_sphere(0.018, Vector3(-0.27 + i * 0.03, 0.75, 0.08), _mat(brass, 0.85, 0.25), body)  # rivets
	# Head: big ears, long nose, grin, brows, goggles up, hair tufts.
	var head := _pivot("head", Vector3(0, 0.95, 0.02), body)
	_sphere(0.26, Vector3.ZERO, _mat(skin, 0.0, 0.7), head, Vector3(1.05, 0.95, 0.95))
	for side: float in [-1.0, 1.0]:
		var ear := _pivot("ear_" + ("l" if side < 0 else "r"), Vector3(side * 0.22, 0.04, -0.02), head)
		_cyl(0.0, 0.09, 0.38, Vector3(side * 0.17, 0.05, 0), _mat(skin, 0.0, 0.7), ear, Vector3(0, 0, -side * 1.25))
		_cyl(0.0, 0.05, 0.26, Vector3(side * 0.15, 0.045, 0.03), _mat(Color(0.95, 0.6, 0.55), 0.0, 0.7), ear, Vector3(0, 0, -side * 1.25))
	_face(head, 0.26, skin, Color(0.85, 0.55, 0.12), "grin")
	_sphere(0.07, Vector3(0, -0.02, 0.27), _mat(skin.darkened(0.08), 0.0, 0.7), head, Vector3(0.9, 0.8, 1.5))  # nose
	for side: float in [-1.0, 1.0]:
		_torus(0.055, 0.085, Vector3(side * 0.09, 0.2, 0.2), _mat(brass, 0.85, 0.25), head, Vector3(PI / 2 - 0.5, 0, 0))
		_sphere(0.058, Vector3(side * 0.09, 0.2, 0.2), _mat(Color(0.45, 0.85, 1.0), 0.2, 0.15), head, Vector3(1.0, 1.0, 0.45))
	for i in 3:
		_cyl(0.0, 0.035, 0.14, Vector3(-0.06 + i * 0.06, 0.27, -0.06), _mat(Color(0.25, 0.15, 0.1)), head, Vector3(-0.4, 0, (i - 1) * 0.35))
	# Wrench arm (posable "arm"): sleeve, glove, big brass wrench over the shoulder.
	var arm := _pivot("arm", Vector3(0.27, 0.68, 0.02), body)
	_cyl(0.06, 0.07, 0.3, Vector3(0, -0.15, 0), _mat(shirt), arm)
	_sphere(0.085, Vector3(0, -0.32, 0.02), _mat(skin, 0.0, 0.7), arm)
	var wrench := _pivot("prop", Vector3(0, -0.32, 0.04), arm)
	_cyl(0.05, 0.055, 0.62, Vector3(0, 0.22, 0), _mat(steel.darkened(0.25), 0.9, 0.3), wrench, Vector3(0, 0, -0.35))
	_torus(0.06, 0.12, Vector3(0.18, 0.5, 0), _mat(brass, 0.9, 0.25), wrench, Vector3(PI / 2, 0, -0.35))
	_box(Vector3(0.09, 0.06, 0.06), Vector3(0.23, 0.6, 0), _mat(brass, 0.9, 0.25), wrench, Vector3(0, 0, -0.35))
	_cyl(0.045, 0.045, 0.14, Vector3(-0.03, -0.06, 0), _mat(leather), wrench, Vector3(0, 0, -0.35))  # grip
	# Free arm resting on the belt.
	var off := _pivot("arm_l", Vector3(-0.27, 0.66, 0.02), body)
	_cyl(0.06, 0.07, 0.28, Vector3(0, -0.14, 0), _mat(shirt), off, Vector3(0, 0, -0.25))
	_sphere(0.08, Vector3(-0.07, -0.29, 0.03), _mat(skin, 0.0, 0.7), off)
	_make_sparks(Vector3(0.4, 0.9, 0.3), body, Color(1.0, 0.8, 0.35))
	_muzzle.position = Vector3(0.35, 1.0, 0.3)


## An expressive cartoon face on a head pivot: whites, coloured iris, pupil,
## two highlights, brows and a mouth. mood: "grin", "calm", "fierce".
func _face(head: Node3D, radius: float, skin: Color, iris: Color, mood: String = "calm") -> void:
	var white := _mat(Color(0.98, 0.97, 0.94), 0.0, 0.4)
	var iris_mat := _mat(iris, 0.0, 0.35)
	var pupil := _mat(Color(0.07, 0.05, 0.05), 0.0, 0.3)
	var shine := _mat(Color(1, 1, 1), 0.0, 0.1)
	var brow := _mat(skin.darkened(0.55), 0.0, 0.7)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * radius * 0.36, radius * 0.12, radius * 0.86)
		_sphere(radius * 0.25, eye, white, head, Vector3(0.9, 1.15, 0.5))
		_sphere(radius * 0.16, eye + Vector3(side * -0.01, -0.005, radius * 0.08), iris_mat, head, Vector3(0.9, 1.1, 0.4))
		_sphere(radius * 0.085, eye + Vector3(side * -0.01, -0.005, radius * 0.12), pupil, head, Vector3(1.0, 1.1, 0.4))
		_sphere(radius * 0.05, eye + Vector3(radius * 0.06, radius * 0.08, radius * 0.15), shine, head)
		_sphere(radius * 0.025, eye + Vector3(-radius * 0.05, -radius * 0.06, radius * 0.15), shine, head)
		var tilt := {"grin": 0.25, "fierce": 0.45, "calm": -0.08}.get(mood, 0.0) as float
		_box(Vector3(radius * 0.34, radius * 0.07, radius * 0.08), eye + Vector3(0, radius * 0.32, 0.02), brow, head, Vector3(0, 0, side * tilt))
	var mouth := _mat(Color(0.35, 0.08, 0.1), 0.0, 0.6)
	match mood:
		"grin":
			_sphere(radius * 0.22, Vector3(radius * 0.08, -radius * 0.42, radius * 0.8), mouth, head, Vector3(1.4, 0.55, 0.5))
			_box(Vector3(radius * 0.36, radius * 0.07, radius * 0.06), Vector3(radius * 0.08, -radius * 0.36, radius * 0.9), white, head)
		"fierce":
			_box(Vector3(radius * 0.32, radius * 0.06, radius * 0.06), Vector3(0, -radius * 0.42, radius * 0.88), mouth, head)
		_:
			_sphere(radius * 0.08, Vector3(0, -radius * 0.42, radius * 0.86), mouth, head, Vector3(1.6, 0.6, 0.5))


## Bellows Brute: a broad smith with a bellows pack and a smoking chimney.
func _build_brute(body: Node3D) -> void:
	# A furnace golem: round riveted iron belly, glowing grate, stubby legs,
	# big mitt arm with a steam nozzle, bellows pack and a smoking chimney.
	var iron := _mat(_secondary.lightened(0.05), 0.75, 0.4)
	var copper := _mat(_primary, 0.6, 0.45)
	for side: float in [-1.0, 1.0]:
		_cyl(0.1, 0.12, 0.24, Vector3(side * 0.2, 0.14, 0), iron, body)
		_sphere(0.14, Vector3(side * 0.2, 0.06, 0.06), copper, body, Vector3(1.0, 0.55, 1.3))  # feet
	_sphere(0.46, Vector3(0, 0.62, 0), copper, body, Vector3(1.05, 0.92, 0.9))  # belly
	_torus(0.4, 0.47, Vector3(0, 0.62, 0), iron, body)  # waist band
	for i in 8:
		var a := i * TAU / 8.0
		_sphere(0.03, Vector3(sin(a) * 0.47, 0.62, cos(a) * 0.43), _mat(_accent.lightened(0.2), 0.9, 0.25), body)  # rivets
	_box(Vector3(0.34, 0.18, 0.05), Vector3(0, 0.52, 0.4), iron, body)  # grate frame
	_box(Vector3(0.28, 0.12, 0.04), Vector3(0, 0.52, 0.42), _glow_mat(_accent, 2.2), body)  # fire grate
	for i in 3:
		_box(Vector3(0.025, 0.14, 0.03), Vector3(-0.08 + i * 0.08, 0.52, 0.44), iron, body)
	var head := _pivot("head", Vector3(0, 1.05, 0.05), body)
	_sphere(0.24, Vector3.ZERO, iron, head, Vector3(1.1, 0.85, 1.0))
	for side: float in [-1.0, 1.0]:
		_sphere(0.06, Vector3(side * 0.09, 0.02, 0.2), _glow_mat(_accent, 2.5), head, Vector3(1.2, 0.8, 0.5))  # eyes
	_box(Vector3(0.3, 0.05, 0.06), Vector3(0, 0.1, 0.18), iron, head, Vector3(0.2, 0, 0))  # brow plate
	_box(Vector3(0.16, 0.04, 0.03), Vector3(0, -0.09, 0.22), _glow_mat(_accent, 1.5), head)  # mouth vent
	var back := _pivot("back", Vector3(0, 0.75, -0.42), body)
	_box(Vector3(0.5, 0.42, 0.22), Vector3.ZERO, _mat(Color(0.5, 0.3, 0.18), 0.0, 0.85), back)  # bellows
	for i in 3:
		_box(Vector3(0.54, 0.035, 0.24), Vector3(0, -0.15 + i * 0.15, 0), iron, back)
	_cyl(0.08, 0.1, 0.55, Vector3(0.22, 1.2, -0.42), iron, body)  # chimney
	_torus(0.08, 0.12, Vector3(0.22, 1.46, -0.42), copper, body)
	_make_smoke(Vector3(0.22, 1.55, -0.42), body, Color(0.75, 0.72, 0.7))
	var arm := _pivot("arm", Vector3(0.5, 0.8, 0.05), body)
	_sphere(0.14, Vector3.ZERO, iron, arm)
	_cyl(0.09, 0.11, 0.3, Vector3(0, -0.17, 0.02), copper, arm)
	_cyl(0.05, 0.14, 0.3, Vector3(0, -0.4, 0.12), iron, arm, Vector3(PI / 2, 0, 0))  # nozzle
	_sphere(0.08, Vector3(0, -0.4, 0.3), _glow_mat(_accent, 1.4), arm)
	var off := _pivot("arm_l", Vector3(-0.5, 0.8, 0.05), body)
	_sphere(0.14, Vector3.ZERO, iron, off)
	_cyl(0.09, 0.11, 0.3, Vector3(0, -0.17, 0.02), copper, off)
	_sphere(0.13, Vector3(0, -0.38, 0.03), iron, off, Vector3(1.0, 0.9, 1.1))  # mitt
	_muzzle.position = Vector3(0.5, 0.4, 0.45)


## Coil Weaver: a copper automaton with spinning tesla coils.
func _build_weaver(body: Node3D) -> void:
	# A copper automaton: jointed legs, barrel chest with a glowing core,
	# glass-dome head and spinning tesla coils on the shoulders.
	var copper := _mat(_primary, 0.8, 0.3)
	var dark := _mat(_secondary, 0.7, 0.4)
	for side: float in [-1.0, 1.0]:
		_cyl(0.07, 0.08, 0.28, Vector3(side * 0.14, 0.16, 0), dark, body)
		_sphere(0.08, Vector3(side * 0.14, 0.3, 0.02), copper, body)  # knee
		_box(Vector3(0.16, 0.07, 0.24), Vector3(side * 0.14, 0.035, 0.05), copper, body)  # feet
	_cyl(0.3, 0.24, 0.5, Vector3(0, 0.6, 0), copper, body, Vector3.ZERO, 10)  # chest
	for i in 3:
		_torus(0.27, 0.31, Vector3(0, 0.42 + i * 0.17, 0), dark, body)
	_cyl(0.11, 0.11, 0.05, Vector3(0, 0.62, 0.27), dark, body, Vector3(PI / 2, 0, 0), 16)
	_orb(Vector3(0, 0.62, 0.3), body, _accent, 0.08)
	var head := _pivot("head", Vector3(0, 1.0, 0), body)
	_cyl(0.18, 0.2, 0.08, Vector3(0, -0.12, 0), dark, head, Vector3.ZERO, 16)  # neck ring
	_sphere(0.2, Vector3(0, 0.02, 0), _mat(Color(0.75, 0.92, 1.0), 0.1, 0.1), head)  # glass dome
	for side: float in [-1.0, 1.0]:
		_sphere(0.05, Vector3(side * 0.08, 0.03, 0.17), _glow_mat(_accent, 2.4), head, Vector3(1.0, 1.2, 0.5))
	_cyl(0.01, 0.01, 0.16, Vector3(0, 0.26, 0), dark, head)  # antenna
	_sphere(0.035, Vector3(0, 0.35, 0), _glow_mat(_accent, 2.4), head)
	var spin := _pivot("spin", Vector3(0, 0.92, 0), body)
	for side: float in [-1.0, 1.0]:
		var coil := Node3D.new()
		coil.position = Vector3(side * 0.4, 0.0, -0.05)
		spin.add_child(coil)
		for i in 4:
			_torus(0.06, 0.1, Vector3(0, i * 0.07, 0), _mat(_primary.lightened(0.15), 0.9, 0.25), coil)
		_sphere(0.07, Vector3(0, 0.33, 0), _glow_mat(_accent, 2.0), coil)
	_arm(Vector3(0.34, 0.75, 0.05), body, _primary, 0.36, _secondary.lightened(0.3))
	_make_sparks(Vector3(0, 1.3, 0), body, _accent)
	_muzzle.position = Vector3(0, 1.3, 0.2)


## Clockwork Sentinel: a tall clock-bodied guard with a halberd and a pendulum.
func _build_sentinel(body: Node3D) -> void:
	# A clockwork knight: armoured legs, a grandfather-clock chest with a
	# swinging pendulum, pauldrons, a crested helm and a great halberd.
	var wood := _mat(_secondary, 0.2, 0.6)
	var brass := _mat(_primary, 0.85, 0.28)
	for side: float in [-1.0, 1.0]:
		_cyl(0.08, 0.09, 0.3, Vector3(side * 0.14, 0.18, 0), wood, body)
		_sphere(0.085, Vector3(side * 0.14, 0.33, 0.04), brass, body)  # knee
		_box(Vector3(0.17, 0.08, 0.26), Vector3(side * 0.14, 0.04, 0.05), brass, body)  # sabaton
	_box(Vector3(0.52, 0.62, 0.36), Vector3(0, 0.68, 0), wood, body)  # clock case
	_box(Vector3(0.58, 0.06, 0.42), Vector3(0, 1.0, 0), brass, body)  # cornice
	_box(Vector3(0.58, 0.06, 0.42), Vector3(0, 0.37, 0), brass, body)
	_cyl(0.17, 0.17, 0.04, Vector3(0, 0.84, 0.18), _mat(_accent, 0.1, 0.4), body, Vector3(PI / 2, 0, 0), 20)  # clock face
	_torus(0.16, 0.19, Vector3(0, 0.84, 0.19), brass, body, Vector3(PI / 2, 0, 0))
	_box(Vector3(0.025, 0.12, 0.02), Vector3(0, 0.88, 0.21), _mat(Color(0.1, 0.08, 0.05)), body)
	_box(Vector3(0.09, 0.025, 0.02), Vector3(0.035, 0.84, 0.21), _mat(Color(0.1, 0.08, 0.05)), body)
	var pendulum := _pivot("pendulum", Vector3(0, 0.66, 0.19), body)
	_cyl(0.012, 0.012, 0.18, Vector3(0, -0.09, 0), brass, pendulum)
	_sphere(0.05, Vector3(0, -0.19, 0), _glow_mat(_primary, 0.8), pendulum)
	for side: float in [-1.0, 1.0]:
		_sphere(0.15, Vector3(side * 0.32, 0.98, 0), brass, body, Vector3(1.0, 0.7, 1.0))  # pauldrons
	var head := _pivot("head", Vector3(0, 1.22, 0.02), body)
	_sphere(0.2, Vector3.ZERO, brass, head, Vector3(1.0, 1.05, 1.0))
	_box(Vector3(0.26, 0.05, 0.05), Vector3(0, 0.0, 0.18), _mat(Color(0.12, 0.08, 0.05)), head)  # visor slit
	for side: float in [-1.0, 1.0]:
		_sphere(0.03, Vector3(side * 0.07, 0.0, 0.2), _glow_mat(Color(1.0, 0.75, 0.2), 2.5), head)
	_box(Vector3(0.04, 0.16, 0.34), Vector3(0, 0.2, -0.02), _mat(_accent.darkened(0.4), 0.1, 0.6), head)  # crest
	_arm(Vector3(-0.36, 0.9, 0.05), body, _secondary, 0.36, _primary)
	var prop := _pivot("prop", Vector3(0.4, 0.7, 0.08), body)
	_sphere(0.08, Vector3(0, 0.02, 0), brass, prop)  # gauntlet
	_cyl(0.03, 0.03, 1.15, Vector3(0, 0.25, 0), _mat(Color(0.4, 0.28, 0.16)), prop)
	_box(Vector3(0.28, 0.24, 0.04), Vector3(0.11, 0.72, 0), _mat(Color(0.8, 0.84, 0.9), 0.9, 0.2), prop)  # axe blade
	_cyl(0.0, 0.04, 0.2, Vector3(0, 0.92, 0), brass, prop)
	_muzzle.position = Vector3(0.5, 1.4, 0.2)


## Aether Dreadnought: a hovering iron war-barge with a twin cannon.
func _build_dreadnought(body: Node3D) -> void:
	# A hovering iron war-barge: riveted hull with portholes, a brass bridge
	# with a goggled goblin pilot, twin banded cannons and a rotor.
	var hull := _mat(_primary, 0.7, 0.4)
	var brass := _mat(_secondary, 0.85, 0.3)
	_box(Vector3(1.0, 0.4, 0.72), Vector3(0, 0.55, 0), hull, body)
	_box(Vector3(1.06, 0.06, 0.78), Vector3(0, 0.76, 0), brass, body)  # deck rail
	_box(Vector3(1.06, 0.06, 0.78), Vector3(0, 0.36, 0), brass, body)
	_cyl(0.3, 0.48, 0.26, Vector3(0, 0.2, 0), _mat(_primary.darkened(0.2), 0.7, 0.4), body)  # keel
	for x: float in [-0.3, 0.0, 0.3]:
		_cyl(0.07, 0.07, 0.04, Vector3(x, 0.56, 0.37), brass, body, Vector3(PI / 2, 0, 0), 14)
		_sphere(0.05, Vector3(x, 0.56, 0.38), _glow_mat(_accent, 1.4), body, Vector3(1, 1, 0.4))  # portholes
	for i in 10:
		_sphere(0.022, Vector3(-0.45 + i * 0.1, 0.7, 0.37), brass, body)  # rivets
	_box(Vector3(0.46, 0.26, 0.4), Vector3(0, 0.92, -0.1), brass, body)  # bridge
	var head := _pivot("head", Vector3(0, 1.12, -0.05), body)  # pilot
	_sphere(0.14, Vector3.ZERO, _mat(Color(0.47, 0.7, 0.27), 0.0, 0.7), head)
	_face(head, 0.14, Color(0.47, 0.7, 0.27), Color(0.85, 0.55, 0.12), "grin")
	for side: float in [-1.0, 1.0]:
		_cyl(0.0, 0.05, 0.2, Vector3(side * 0.16, 0.03, 0), _mat(Color(0.47, 0.7, 0.27), 0.0, 0.7), head, Vector3(0, 0, -side * 1.25))
		_torus(0.03, 0.05, Vector3(side * 0.05, 0.11, 0.1), brass, head, Vector3(PI / 2 - 0.5, 0, 0))
	var prop := _pivot("prop", Vector3(0, 0.6, 0.32), body)
	for side: float in [-0.18, 0.18]:
		_cyl(0.08, 0.1, 0.7, Vector3(side, 0, 0.3), _mat(Color(0.25, 0.25, 0.3), 0.9, 0.3), prop, Vector3(PI / 2, 0, 0))
		for b in 2:
			_torus(0.08, 0.12, Vector3(side, 0, 0.2 + b * 0.25), brass, prop, Vector3(PI / 2, 0, 0))
		_torus(0.07, 0.12, Vector3(side, 0, 0.64), brass, prop, Vector3(PI / 2, 0, 0))
	var spin := _pivot("spin", Vector3(0, 1.35, -0.2), body)
	_cyl(0.02, 0.02, 0.2, Vector3(0, -0.1, 0), brass, spin)
	for i in 3:
		_box(Vector3(0.62, 0.02, 0.09), Vector3.ZERO, brass, spin, Vector3(0, i * TAU / 3.0, 0))
	_sphere(0.17, Vector3(0, 0.12, 0), _glow_mat(_accent, 1.8), body)  # aether core
	_make_smoke(Vector3(-0.35, 0.85, -0.3), body, Color(0.4, 0.4, 0.45))
	_smoke.amount = 5
	_muzzle.position = Vector3(0, 0.6, 1.0)


## Sporeling: a bouncy mushroom sprite.
func _build_sporeling(body: Node3D) -> void:
	# A bouncy mushroom sprite: stubby feet and arms, big face under a
	# spotted cap, a glowing spore puff in hand.
	var stalk := _mat(_secondary, 0.0, 0.8)
	for side: float in [-1.0, 1.0]:
		_sphere(0.09, Vector3(side * 0.1, 0.05, 0.05), stalk, body, Vector3(1.0, 0.6, 1.3))
	_cyl(0.2, 0.25, 0.42, Vector3(0, 0.27, 0), stalk, body)
	var head := _pivot("head", Vector3(0, 0.42, 0.08), body)
	_face(head, 0.2, _secondary, Color(0.35, 0.55, 0.15), "grin")
	head.scale = Vector3.ONE
	_sphere(0.46, Vector3(0, 0.76, 0), _mat(_primary, 0.0, 0.6), body, Vector3(1.0, 0.5, 1.0))  # cap
	_cyl(0.42, 0.42, 0.04, Vector3(0, 0.66, 0), _mat(_secondary.darkened(0.1), 0.0, 0.8), body, Vector3.ZERO, 24)  # gills
	for spot: Vector3 in [Vector3(0.22, 0.9, 0.24), Vector3(-0.26, 0.88, 0.15), Vector3(0.0, 0.98, -0.12), Vector3(0.3, 0.84, -0.15), Vector3(-0.1, 0.92, 0.3)]:
		_sphere(0.07, spot, _mat(_accent, 0.0, 0.5), body, Vector3(1, 0.5, 1))
	for side: float in [-1.0, 1.0]:
		var arm := _pivot("arm" if side > 0 else "arm_l", Vector3(side * 0.22, 0.32, 0.04), body)
		_cyl(0.04, 0.05, 0.16, Vector3(side * 0.05, -0.06, 0), stalk, arm, Vector3(0, 0, side * 0.8))
		_sphere(0.05, Vector3(side * 0.12, -0.12, 0.02), stalk, arm)
	_orb(Vector3(0.16, 0.25, 0.3), body, _accent, 0.06)
	_muzzle.position = Vector3(0, 0.95, 0.25)


## Bramble Hound: a thorny green beast on four legs.
func _build_hound(body: Node3D) -> void:
	_sphere(0.32, Vector3(0, 0.5, -0.05), _mat(_primary, 0.0, 0.75), body, Vector3(0.9, 0.85, 1.4))
	for x: float in [-0.18, 0.18]:
		for z: float in [-0.3, 0.22]:
			_cyl(0.06, 0.07, 0.34, Vector3(x, 0.17, z), _mat(_secondary), body)
	for i in 4:
		_cyl(0.0, 0.06, 0.22, Vector3(0, 0.82 - i * 0.03, 0.15 - i * 0.16), _mat(_secondary.lightened(0.2)), body, Vector3(-0.4, 0, 0))
	var head := _head(0.22, Vector3(0, 0.72, 0.42), _primary.lightened(0.1), body, Color(0.95, 0.75, 0.2))
	_box(Vector3(0.18, 0.12, 0.2), Vector3(0, -0.05, 0.22), _mat(_primary.darkened(0.15)), head)  # snout
	_sphere(0.04, Vector3(0, 0.0, 0.33), _mat(Color(0.1, 0.05, 0.05)), head)
	for side: float in [-1.0, 1.0]:
		_cyl(0.0, 0.07, 0.18, Vector3(side * 0.13, 0.2, -0.03), _mat(_primary.darkened(0.2)), head)
	var tail := _pivot("tail", Vector3(0, 0.55, -0.48), body)
	_cyl(0.02, 0.05, 0.35, Vector3(0, 0.12, -0.08), _mat(_secondary.lightened(0.2)), tail, Vector3(-0.8, 0, 0))
	_muzzle.position = Vector3(0, 0.65, 0.6)


## Mycelium Sage: a robed mushroom elder with a glowing root staff.
func _build_sage(body: Node3D) -> void:
	_robe(body, _primary, _accent, 0.8, 0.4)
	var head := _head(0.22, Vector3(0, 0.98, 0.02), _secondary, body)
	_sphere(0.38, Vector3(0, 0.18, -0.02), _mat(_primary.lightened(0.15), 0.0, 0.6), head, Vector3(1.0, 0.5, 1.0))
	_sphere(0.12, Vector3(0, -0.2, 0.14), _mat(Color(0.92, 0.92, 0.88)), head, Vector3(1.0, 1.3, 0.6))  # beard
	var arm := _arm(Vector3(0.34, 0.68, 0.06), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.4, 0.05), arm)
	_cyl(0.03, 0.04, 1.2, Vector3(0, 0.3, 0), _mat(Color(0.45, 0.32, 0.2)), prop)
	_orb(Vector3(0, 0.95, 0), prop, _accent, 0.1)
	_muzzle.position = Vector3(0.34, 1.25, 0.1)


## Thornback Pangolin: an armoured roller covered in spike scales.
func _build_pangolin(body: Node3D) -> void:
	_sphere(0.42, Vector3(0, 0.45, -0.05), _mat(_primary, 0.2, 0.6), body, Vector3(1.0, 0.85, 1.2))
	for row in 3:
		for col in 4:
			var angle := -0.9 + col * 0.6
			var at := Vector3(sin(angle) * 0.36, 0.62 + row * 0.08 - absf(sin(angle)) * 0.1, -0.3 + row * 0.22)
			_cyl(0.0, 0.07, 0.24, at, _mat(_secondary.lightened(0.15 * row), 0.2, 0.5), body, Vector3(-0.3, 0, -angle))
	var head := _head(0.18, Vector3(0, 0.42, 0.45), _accent.darkened(0.2), body)
	_cyl(0.04, 0.09, 0.16, Vector3(0, -0.04, 0.18), _mat(_accent.darkened(0.3)), head, Vector3(PI / 2, 0, 0))
	var tail := _pivot("tail", Vector3(0, 0.35, -0.5), body)
	_cyl(0.03, 0.12, 0.4, Vector3(0, -0.05, -0.15), _mat(_primary), tail, Vector3(-1.2, 0, 0))
	var prop := _pivot("prop", Vector3(0, 0.9, -0.05), body)
	_cyl(0.0, 0.05, 0.3, Vector3.ZERO, _mat(_accent, 0.3, 0.4), prop)
	_muzzle.position = Vector3(0, 0.95, 0.0)


## Sylvan Archdruid: an antlered druid with a living-wood staff.
func _build_druid(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 1.0, 0.45)
	_box(Vector3(0.5, 0.08, 0.3), Vector3(0, 0.55, 0.12), _mat(_secondary), body)  # sash
	var head := _head(0.23, Vector3(0, 1.2, 0.02), Color(0.86, 0.74, 0.6), body)
	_hood(head, 0.23, _primary.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		_cyl(0.015, 0.03, 0.35, Vector3(side * 0.16, 0.32, -0.05), _mat(_secondary.lightened(0.2)), head, Vector3(0, 0, side * -0.5))
		_cyl(0.01, 0.02, 0.18, Vector3(side * 0.28, 0.42, -0.05), _mat(_secondary.lightened(0.2)), head, Vector3(0, 0, side * -1.2))
	var arm := _arm(Vector3(0.38, 0.85, 0.08), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.4, 0.05), arm)
	_cyl(0.035, 0.05, 1.4, Vector3(0, 0.35, 0), _mat(_secondary), prop)
	_torus(0.06, 0.12, Vector3(0, 1.08, 0), _mat(_secondary), prop, Vector3(PI / 2, 0, 0))
	_orb(Vector3(0, 1.08, 0), prop, _accent, 0.08)
	for i in 3:
		_sphere(0.06, Vector3(0.08 * cos(i * 2.1), 0.95, 0.08 * sin(i * 2.1)), _mat(_accent.darkened(0.2)), prop, Vector3(1, 0.4, 1.6))
	_muzzle.position = Vector3(0.38, 1.6, 0.15)


## Bellringer: a hooded acolyte swinging a bronze hand-bell.
func _build_bellringer(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 0.9, 0.42)
	var head := _head(0.22, Vector3(0, 1.08, 0.02), Color(0.78, 0.72, 0.85), body, Color(0.95, 0.75, 0.3))
	_hood(head, 0.22, _primary.darkened(0.15))
	var arm := _arm(Vector3(0.36, 0.78, 0.08), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.45, 0.05), arm)
	_cyl(0.12, 0.24, 0.3, Vector3(0, -0.18, 0), _mat(_secondary, 0.85, 0.3), prop)  # bell
	_torus(0.2, 0.25, Vector3(0, -0.33, 0), _mat(_accent, 0.9, 0.25), prop)
	_sphere(0.06, Vector3(0, -0.36, 0), _mat(Color(0.3, 0.2, 0.1), 0.8, 0.3), prop)
	_cyl(0.025, 0.025, 0.16, Vector3(0, 0.05, 0), _mat(Color(0.35, 0.22, 0.12)), prop)
	_muzzle.position = Vector3(0.36, 0.5, 0.2)


## Hex Scribe: a scholar with a floating tome and a rune quill.
func _build_scribe(body: Node3D) -> void:
	_robe(body, _primary, _accent, 0.9, 0.42)
	var head := _head(0.22, Vector3(0, 1.08, 0.02), Color(0.82, 0.76, 0.9), body)
	_cyl(0.18, 0.3, 0.06, Vector3(0, 0.16, 0), _mat(_primary.darkened(0.2)), head)  # cap brim
	_cyl(0.12, 0.16, 0.22, Vector3(0, 0.3, 0), _mat(_primary.darkened(0.2)), head)
	var book := _pivot("orb", Vector3(-0.3, 0.75, 0.35), body)
	_box(Vector3(0.36, 0.05, 0.26), Vector3.ZERO, _mat(_secondary, 0.0, 0.7), book, Vector3(0.5, 0.3, 0))
	_box(Vector3(0.38, 0.03, 0.28), Vector3(0, -0.035, 0), _mat(Color(0.35, 0.15, 0.4)), book, Vector3(0.5, 0.3, 0))
	_sphere(0.04, Vector3(0, 0.08, 0), _glow_mat(_accent, 2.0), book)
	var arm := _arm(Vector3(0.34, 0.75, 0.1), body, _primary)
	_cyl(0.005, 0.03, 0.3, Vector3(0, -0.5, 0.05), _mat(_accent.lightened(0.3)), arm, Vector3(0.4, 0, 0))
	_sphere(0.03, Vector3(0, -0.62, 0.1), _glow_mat(_accent, 2.0), arm)
	_muzzle.position = Vector3(0.3, 0.9, 0.35)


## Hollow Cantor: a masked singer of the void with a resonance orb.
func _build_cantor(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 1.0, 0.44)
	var head := _pivot("head", Vector3(0, 1.18, 0.02), body)
	_sphere(0.24, Vector3.ZERO, _mat(_primary.darkened(0.2)), head)
	_sphere(0.21, Vector3(0, 0, 0.08), _mat(Color(0.9, 0.88, 0.95), 0.2, 0.3), head, Vector3(1.0, 1.15, 0.6))  # mask
	_cyl(0.05, 0.03, 0.04, Vector3(0, -0.08, 0.2), _mat(Color(0.05, 0.05, 0.08)), head, Vector3(PI / 2, 0, 0))  # O mouth
	for side: float in [-1.0, 1.0]:
		_sphere(0.035, Vector3(side * 0.08, 0.05, 0.2), _glow_mat(_accent, 2.0), head)
	_orb(Vector3(0, 0.75, 0.42), body, _accent, 0.13)
	_torus(0.18, 0.21, Vector3(0, 0.75, 0.42), _glow_mat(_secondary, 0.8), body, Vector3(PI / 2, 0, 0))
	_muzzle.position = Vector3(0, 0.75, 0.5)


## Rift Shepherd: a cloaked herder with a crook that pulls on the void.
func _build_shepherd(body: Node3D) -> void:
	_robe(body, _primary, _accent.darkened(0.3), 0.95, 0.46)
	var head := _head(0.22, Vector3(0, 1.12, 0.02), Color(0.7, 0.62, 0.78), body, _accent)
	_hood(head, 0.22, _primary.darkened(0.1))
	var arm := _arm(Vector3(0.38, 0.82, 0.08), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.4, 0.05), arm)
	_cyl(0.03, 0.035, 1.35, Vector3(0, 0.3, 0), _mat(_secondary), prop)
	_torus(0.1, 0.14, Vector3(-0.12, 1.0, 0), _mat(_secondary), prop, Vector3(PI / 2, 0, 0))  # crook
	_orb(Vector3(-0.12, 1.0, 0), prop, _accent, 0.07)
	_muzzle.position = Vector3(0.3, 1.45, 0.15)


## Vespers Sovereign: a winged dusk monarch with a sigil sceptre.
func _build_sovereign(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 1.05, 0.48)
	_wings(Vector3(0, 1.0, 0), body, _primary.lightened(0.15), 0.8)
	var head := _head(0.23, Vector3(0, 1.25, 0.02), Color(0.85, 0.75, 0.85), body, _accent)
	for i in 5:
		var angle := -0.8 + i * 0.4
		_cyl(0.0, 0.035, 0.16, Vector3(sin(angle) * 0.17, 0.24, cos(angle) * 0.05), _mat(_secondary, 0.9, 0.25), head)
	_torus(0.15, 0.19, Vector3(0, 0.17, 0), _mat(_secondary, 0.9, 0.25), head)
	var arm := _arm(Vector3(0.38, 0.9, 0.08), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.4, 0.05), arm)
	_cyl(0.025, 0.03, 0.9, Vector3(0, 0.2, 0), _mat(_secondary, 0.9, 0.25), prop)
	_orb(Vector3(0, 0.72, 0), prop, _accent, 0.09)
	_halo(Vector3(0, 1.62, -0.1), body, _accent, 0.2)
	_muzzle.position = Vector3(0.38, 1.3, 0.2)


## Censer Bearer: a white-robed acolyte swinging a smoking censer.
func _build_censer(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 0.9, 0.42)
	var head := _head(0.22, Vector3(0, 1.08, 0.02), Color(0.95, 0.82, 0.68), body)
	_hood(head, 0.22, _primary.darkened(0.05))
	var arm := _arm(Vector3(0.36, 0.78, 0.08), body, _primary)
	var prop := _pivot("prop", Vector3(0, -0.42, 0.05), arm)
	_cyl(0.008, 0.008, 0.3, Vector3(0, -0.15, 0), _mat(_secondary, 0.9, 0.2), prop)
	_sphere(0.11, Vector3(0, -0.34, 0), _mat(_secondary, 0.9, 0.3), prop)
	_sphere(0.05, Vector3(0, -0.28, 0), _glow_mat(_accent, 1.6), prop)
	_make_smoke(Vector3(0.36, 0.3, 0.12), body, Color(0.95, 0.92, 0.85))
	_smoke.amount = 6
	_muzzle.position = Vector3(0.36, 0.45, 0.2)


## Dawn Lancer: a sun-knight with a long golden lance.
func _build_lancer(body: Node3D) -> void:
	# A sun-knight: plate legs, breastplate with a sun emblem, pauldrons,
	# open-face helm with a plume, short cape and a long golden lance.
	var gold := _mat(_secondary, 0.85, 0.28)
	var plate := _mat(Color(0.85, 0.88, 0.92), 0.85, 0.25)
	var cloth := _mat(_primary, 0.05, 0.7)
	for side: float in [-1.0, 1.0]:
		_cyl(0.08, 0.09, 0.3, Vector3(side * 0.12, 0.18, 0), plate, body)
		_sphere(0.08, Vector3(side * 0.12, 0.33, 0.04), gold, body)  # knee cop
		_box(Vector3(0.15, 0.08, 0.25), Vector3(side * 0.12, 0.04, 0.05), plate, body)
	_cyl(0.24, 0.3, 0.28, Vector3(0, 0.42, 0), cloth, body)  # tasset skirt
	_sphere(0.26, Vector3(0, 0.66, 0), plate, body, Vector3(1.0, 1.05, 0.85))  # breastplate
	_cyl(0.07, 0.07, 0.03, Vector3(0, 0.68, 0.22), _glow_mat(_accent, 1.5), body, Vector3(PI / 2, 0, 0), 12)  # sun emblem
	_torus(0.24, 0.29, Vector3(0, 0.45, 0), gold, body)  # belt
	var cape := _pivot("back", Vector3(0, 0.82, -0.2), body)
	_box(Vector3(0.44, 0.62, 0.04), Vector3(0, -0.3, -0.02), _mat(_accent.darkened(0.35), 0.05, 0.7), cape, Vector3(-0.15, 0, 0))
	for side: float in [-1.0, 1.0]:
		_sphere(0.14, Vector3(side * 0.28, 0.84, 0), gold, body, Vector3(1.0, 0.7, 1.0))  # pauldrons
	var head := _head(0.22, Vector3(0, 1.08, 0.02), Color(0.96, 0.8, 0.64), body, Color(0.2, 0.45, 0.8), "fierce")
	_sphere(0.235, Vector3(0, 0.06, -0.05), plate, head, Vector3(1.05, 1.0, 0.95))  # helm shell (open face)
	_torus(0.2, 0.25, Vector3(0, 0.03, 0.08), gold, head, Vector3(PI / 2 - 0.15, 0, 0))  # face rim
	_cyl(0.0, 0.07, 0.36, Vector3(0, 0.34, -0.06), _mat(_accent, 0.1, 0.5), head, Vector3(-0.4, 0, 0))  # plume
	_arm(Vector3(-0.32, 0.8, 0.04), body, Color(0.85, 0.88, 0.92), 0.36, Color(0.85, 0.88, 0.92))
	var prop := _pivot("prop", Vector3(0.36, 0.72, 0.0), body)
	_sphere(0.09, Vector3.ZERO, gold, prop)  # gauntlet
	_cyl(0.035, 0.035, 0.8, Vector3(0, 0.0, 0.18), gold, prop, Vector3(PI / 2 - 0.25, 0, 0))
	_cyl(0.0, 0.08, 0.32, Vector3(0, 0.12, 0.68), _glow_mat(_accent, 1.4), prop, Vector3(PI / 2 - 0.25, 0, 0))
	_cyl(0.13, 0.13, 0.04, Vector3(0, -0.05, 0.05), gold, prop, Vector3(PI / 2 - 0.25, 0, 0))
	_muzzle.position = Vector3(0.38, 0.9, 0.85)


## Aegis Warden: a shield-bearer with a great sun-crest shield.
func _build_aegis(body: Node3D) -> void:
	# A shield-knight: plate legs, blue tabard over gold armour, open helm
	# and a great round sun-crest shield held forward.
	var gold := _mat(_primary, 0.85, 0.28)
	var tabard := _mat(_secondary, 0.05, 0.7)
	var plate := _mat(Color(0.85, 0.88, 0.92), 0.85, 0.25)
	for side: float in [-1.0, 1.0]:
		_cyl(0.09, 0.1, 0.3, Vector3(side * 0.13, 0.18, 0), plate, body)
		_sphere(0.085, Vector3(side * 0.13, 0.33, 0.04), gold, body)
		_box(Vector3(0.17, 0.08, 0.26), Vector3(side * 0.13, 0.04, 0.05), plate, body)
	_cyl(0.26, 0.32, 0.32, Vector3(0, 0.44, 0), tabard, body)
	_sphere(0.28, Vector3(0, 0.68, 0), gold, body, Vector3(1.0, 1.0, 0.85))  # cuirass
	_box(Vector3(0.22, 0.42, 0.04), Vector3(0, 0.52, 0.25), tabard, body, Vector3(0.2, 0, 0))  # tabard front
	_cyl(0.06, 0.06, 0.03, Vector3(0, 0.58, 0.28), _glow_mat(_accent, 1.3), body, Vector3(PI / 2 - 0.2, 0, 0), 12)
	_torus(0.25, 0.3, Vector3(0, 0.47, 0), _mat(Color(0.45, 0.28, 0.15), 0.0, 0.6), body)  # belt
	for side: float in [-1.0, 1.0]:
		_sphere(0.15, Vector3(side * 0.3, 0.86, 0), gold, body, Vector3(1.0, 0.7, 1.0))
	var head := _head(0.22, Vector3(0, 1.1, 0.02), Color(0.96, 0.8, 0.64), body, Color(0.25, 0.5, 0.85), "calm")
	_sphere(0.24, Vector3(0, 0.07, -0.06), gold, head, Vector3(1.05, 0.95, 0.95))  # helm
	_torus(0.2, 0.25, Vector3(0, 0.03, 0.08), plate, head, Vector3(PI / 2 - 0.15, 0, 0))
	_box(Vector3(0.05, 0.12, 0.3), Vector3(0, 0.26, -0.05), plate, head)  # helm ridge
	var prop := _pivot("prop", Vector3(-0.3, 0.62, 0.36), body)
	_cyl(0.36, 0.36, 0.07, Vector3.ZERO, gold, prop, Vector3(PI / 2, 0, 0), 24)
	_torus(0.32, 0.38, Vector3(0, 0, 0.02), plate, prop, Vector3(PI / 2, 0, 0))
	_cyl(0.16, 0.16, 0.08, Vector3(0, 0, 0.02), _glow_mat(_accent, 1.0), prop, Vector3(PI / 2, 0, 0), 12)
	for i in 8:
		var a := i * TAU / 8.0
		_box(Vector3(0.04, 0.12, 0.03), Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.05), _mat(_accent, 0.8, 0.3), prop, Vector3(0, 0, a - PI / 2))  # sun rays
	var arm := _arm(Vector3(0.36, 0.82, 0.06), body, Color(0.85, 0.88, 0.92), 0.36, Color(0.85, 0.88, 0.92))
	_orb(Vector3(0, -0.46, 0.05), arm, _accent, 0.07)
	_muzzle.position = Vector3(0.38, 0.6, 0.3)


## Solar Cartographer: a star-mapper with a spinning brass astrolabe.
func _build_cartographer(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 0.9, 0.42)
	var head := _head(0.22, Vector3(0, 1.08, 0.02), Color(0.95, 0.82, 0.68), body)
	_cyl(0.0, 0.3, 0.36, Vector3(0, 0.28, -0.02), _mat(_primary.lightened(0.1)), head)
	_sphere(0.05, Vector3(0, 0.48, -0.02), _glow_mat(_accent, 2.0), head)
	var spin := _pivot("spin", Vector3(-0.35, 1.25, 0.15), body)
	_torus(0.17, 0.2, Vector3.ZERO, _mat(_secondary, 0.9, 0.25), spin, Vector3(PI / 2, 0, 0))
	_torus(0.12, 0.15, Vector3.ZERO, _mat(_secondary, 0.9, 0.25), spin, Vector3(0, 0, PI / 2))
	_orb(Vector3(-0.35, 1.25, 0.15), body, _accent, 0.06)
	var arm := _arm(Vector3(0.36, 0.78, 0.08), body, _primary)
	_box(Vector3(0.24, 0.3, 0.02), Vector3(0, -0.45, 0.12), _mat(_secondary.lightened(0.1), 0.0, 0.8), arm, Vector3(-0.4, 0, 0))  # chart
	_muzzle.position = Vector3(-0.35, 1.25, 0.25)


## Dawnbringer Seraph: a six-winged radiant angel channelling a beam.
func _build_seraph(body: Node3D) -> void:
	_robe(body, _primary, _secondary, 1.05, 0.42)
	_wings(Vector3(0, 1.0, 0), body, Color(1.0, 0.97, 0.9), 0.95)
	var head := _head(0.22, Vector3(0, 1.26, 0.02), Color(1.0, 0.88, 0.72), body, Color(0.95, 0.65, 0.1))
	_sphere(0.24, Vector3(0, 0.08, -0.06), _mat(_secondary.lightened(0.2), 0.3, 0.4), head, Vector3(1.05, 0.9, 1.0))  # hair
	_halo(Vector3(0, 1.62, -0.05), body, _accent, 0.24)
	var arm := _arm(Vector3(0.34, 0.92, 0.1), body, _primary)
	_orb(Vector3(0, -0.45, 0.05), arm, _accent, 0.1)
	_muzzle.position = Vector3(0.3, 1.15, 0.45)


func _build_generic(body: Node3D) -> void:
	_cyl(0.2, 0.4, 0.9, Vector3(0, 0.45, 0), _mat(_primary), body)
	_head(0.22, Vector3(0, 1.05, 0), _primary.lightened(0.4), body)
	_arm(Vector3(0.34, 0.75, 0.08), body, _primary)
