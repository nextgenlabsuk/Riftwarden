extends SceneTree
## Renders an 8-direction sprite sheet for every card's unit figure (the same
## procedural UnitRig used in battle) to assets/cards/sprites/<card_id>.png,
## plus assets/cards/sprites/sprite_sheets.json describing the layout.
##
## Sheet layout (FRAME x FRAME pixels per cell, transparent background):
##   columns = facing: down, down_right, right, up_right, up, up_left, left, down_left
##   rows    = idle 0..3, then attack 0..3 (windup, strike, follow-through, recover)
## Every cell uses the same camera for a card, so the feet stay on the same
## pixel (the "pivot" in the JSON) and frames line up when played.
## Each frame is rendered at SUPERSAMPLE x size with 8x MSAA, then scaled down
## with Lanczos for clean edges. The look is stylised 2D casual-fantasy
## painting (see _dress_for_sprites and src/vfx/painted_toon.gdshader).
##
## Re-run after changing a figure:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility \
##     -s res://tools/render_sprite_sheets.gd [-- --only=<card_id>]
## (it needs a display, so not --headless).

const OUT_DIR := "res://assets/cards/sprites/"
const FRAME := 256
const SUPERSAMPLE := 2
const PITCH_DEG := 20.0  # a low, friendly angle that keeps faces readable
const DIRECTIONS: Array[String] = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
const IDLE_FRAMES := 4
const LUNGE_KEEP := 0.3  # share of an attack lunge baked into the sprite
const MARGIN := 1.04
const OUTLINE := 0.045  # sprite outline thickness (world units)
const SMALL_PART := 0.22  # parts smaller than this get no outline
const PAINTED_SHADER := "res://src/vfx/painted_toon.gdshader"  # breathing room around the widest pose
const IDLE_SPAN := 2.0  # seconds of idle motion sampled across the idle row
## [state, progress] for each attack frame.
const ATTACK_POSES: Array[Array] = [
	[UnitAnimState.State.WINDUP, 1.0],
	[UnitAnimState.State.STRIKE, 0.5],
	[UnitAnimState.State.STRIKE, 1.0],
	[UnitAnimState.State.RECOVER, 0.5],
]


## Yaw that makes a figure (which faces +Z at yaw 0, toward the camera) face
## the given screen direction.
static func yaw_for(direction_index: int) -> float:
	return direction_index * PI / 4.0


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var size := FRAME * SUPERSAMPLE
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size, size)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_8X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	_add_lighting(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	camera.current = true

	var registry := CardRegistry.load_default()
	var meta := {
		"frame_size": FRAME,
		"columns": DIRECTIONS,
		"rows": {"idle": [0, IDLE_FRAMES], "attack": [IDLE_FRAMES, ATTACK_POSES.size()]},
		"fps": {"idle": 4, "attack": 12},
		"cards": {},
	}
	var rows := IDLE_FRAMES + ATTACK_POSES.size()
	for card_id in registry.all_ids():
		if only != "" and card_id != only:
			continue
		var pivot := Node3D.new()
		viewport.add_child(pivot)
		var rig := UnitRig.new(UnitLook.for_card(card_id))
		pivot.add_child(rig)
		await process_frame
		_dress_for_sprites(rig)
		# Fit the camera to every facing and pose, so no frame is clipped and
		# the feet stay on the same pixel in every cell.
		var anim := UnitAnimState.new()
		var pitch := deg_to_rad(PITCH_DEG)
		var right := Vector3.RIGHT
		var up := Vector3(0, cos(pitch), -sin(pitch))
		var back := Vector3(0, sin(pitch), cos(pitch))
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var depth := 0.0
		for column in DIRECTIONS.size():
			pivot.rotation.y = yaw_for(column)
			for row in rows:
				_pose(rig, anim, row)
				for corner in _corners(rig):
					var screen := Vector2(corner.dot(right), corner.dot(up))
					lo = Vector2(minf(lo.x, screen.x), minf(lo.y, screen.y))
					hi = Vector2(maxf(hi.x, screen.x), maxf(hi.y, screen.y))
					depth = maxf(depth, corner.length())
		var mid := (lo + hi) * 0.5
		camera.size = maxf(hi.x - lo.x, hi.y - lo.y) * 1.25
		camera.rotation = Vector3.ZERO
		camera.position = right * mid.x + up * mid.y + back * (depth * 3.0 + 2.0)
		camera.look_at(camera.position - back, Vector3.UP)
		camera.near = 0.05
		camera.far = depth * 8.0 + 6.0
		# Pass 1 measures the pixels every frame really covers (mesh bounds
		# overstate thin rotated parts like lances); pass 2 frames them tightly.
		for i in 4:
			await process_frame  # let the previous card's last frame clear
		var used := (await _render_sheet(rig, pivot, anim, viewport, rows))[1] as Rect2i
		var per_pixel := camera.size / FRAME
		var offset := Vector2(used.get_center()) - Vector2(FRAME, FRAME) * 0.5
		camera.position += camera.global_transform.basis.x * offset.x * per_pixel
		camera.position -= camera.global_transform.basis.y * offset.y * per_pixel
		camera.size = maxf(used.size.x, used.size.y) * per_pixel * MARGIN
		await process_frame
		var feet := camera.unproject_position(Vector3.ZERO) / float(SUPERSAMPLE)
		var sheet := (await _render_sheet(rig, pivot, anim, viewport, rows))[0] as Image
		sheet.save_png(ProjectSettings.globalize_path(OUT_DIR + card_id + ".png"))
		(meta["cards"] as Dictionary)[card_id] = {"pivot": [roundi(feet.x), roundi(feet.y)]}
		pivot.queue_free()
		print("  %s" % card_id)
	if only == "":
		var file := FileAccess.open(OUT_DIR + "sprite_sheets.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(meta, "\t", false) + "\n")
		file.close()
	print("Rendered sprite sheets to %s" % OUT_DIR)
	quit()


## Renders every facing and pose into one sheet. Returns [sheet, the union of
## the visible pixels of all frames, in frame coordinates].
func _render_sheet(rig: UnitRig, pivot: Node3D, anim: UnitAnimState, viewport: SubViewport, rows: int) -> Array:
	var sheet := Image.create(FRAME * DIRECTIONS.size(), FRAME * rows, false, Image.FORMAT_RGBA8)
	var used := Rect2i()
	for column in DIRECTIONS.size():
		pivot.rotation.y = yaw_for(column)
		for row in rows:
			_pose(rig, anim, row)
			for i in 3:
				await process_frame
			var image := viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			image.resize(FRAME, FRAME, Image.INTERPOLATE_LANCZOS)
			var visible := image.get_used_rect()
			if visible.has_area():
				used = visible if not used.has_area() else used.merge(visible)
			sheet.blit_rect(image, Rect2i(0, 0, FRAME, FRAME), Vector2i(column * FRAME, row * FRAME))
	return [sheet, used]


## Puts the figure into the pose for a sheet row.
func _pose(rig: UnitRig, anim: UnitAnimState, row: int) -> void:
	var time := 0.0
	if row < IDLE_FRAMES:
		anim.state = UnitAnimState.State.IDLE
		anim.elapsed = 0.0
		time = IDLE_SPAN * float(row) / IDLE_FRAMES
	else:
		var pose: Array = ATTACK_POSES[row - IDLE_FRAMES]
		anim.state = pose[0] as UnitAnimState.State
		anim.elapsed = anim.duration_of(anim.state) * float(pose[1])
		time = 0.25
	rig.face_front()
	rig.animate(time, anim, 1.0)
	# Lunges move the whole body forward. Keep a short step of it, so the
	# figure stays big in its cell instead of the cell growing for the lunge.
	if rig._parts.has("body"):
		var body := rig._parts["body"] as Node3D
		var rest := (rig._rest["body"] as Transform3D).origin
		var step := body.position - rest
		body.position = rest + Vector3(step.x * LUNGE_KEEP, step.y, step.z * LUNGE_KEEP)
	# Long thrusts (the lance) likewise keep half their reach.
	if rig.pose == "thrust" and rig._parts.has("prop"):
		var prop := rig._parts["prop"] as Node3D
		var prop_rest := (rig._rest["prop"] as Transform3D).origin
		prop.position = prop_rest + (prop.position - prop_rest) * 0.5


func _add_lighting(viewport: SubViewport) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Cool, soft fill: the painted shader does the shaping.
	environment.ambient_light_color = Color(0.74, 0.76, 0.95)
	environment.ambient_light_energy = 0.34
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	# One warm key light from the upper left, like a storybook sun.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -38, 0)
	key.light_energy = 0.72
	key.light_color = Color(1.0, 0.96, 0.88)
	viewport.add_child(key)


## Sprite-only look: stylised 2D casual-fantasy painting. Every solid part gets
## the painted_toon shader (banded light, violet shadows, painted highlight,
## warm rim), a thicker warm-dark outline, and the figure stands on a soft
## painted contact shadow. Particle effects are hidden (the game draws them).
func _dress_for_sprites(rig: UnitRig) -> void:
	for particles in rig.find_children("*", "CPUParticles3D", true, false):
		(particles as Node3D).visible = false
	var shader := load(PAINTED_SHADER) as Shader
	var outline := _outline()
	for child in rig.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var material := mesh.material_override as StandardMaterial3D
		if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		var painted := ShaderMaterial.new()
		painted.shader = shader
		painted.set_shader_parameter("albedo", _vivid(material.albedo_color))
		painted.set_shader_parameter("gloss", clampf(material.metallic * 1.6 + (1.0 - material.roughness) * 0.4, 0.0, 1.0))
		if material.emission_enabled:
			painted.set_shader_parameter("emission_color", material.emission)
			painted.set_shader_parameter("emission_energy", material.emission_energy_multiplier * 0.6)
		# Small details (eyes, studs, rivets) read cleaner without their own outline.
		if mesh.get_aabb().size.length() * mesh.global_transform.basis.get_scale().length() > SMALL_PART:
			painted.next_pass = outline
		mesh.material_override = painted
	rig.add_child(_contact_shadow(rig))


## Casual-game colours: a touch more saturated and brighter, never muddy.
func _vivid(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s * 1.12, 0.0, 1.0), clampf(0.03 + c.v * 0.97, 0.0, 1.0), c.a)


var _outline_material: StandardMaterial3D


func _outline() -> StandardMaterial3D:
	if _outline_material == null:
		_outline_material = StandardMaterial3D.new()
		_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_material.albedo_color = Color(0.17, 0.09, 0.08)
		_outline_material.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline_material.grow = true
		_outline_material.grow_amount = OUTLINE
	return _outline_material


## A soft oval shadow under the feet (round, so it reads the same from every
## facing).
func _contact_shadow(rig: UnitRig) -> MeshInstance3D:
	var box := AABB()
	var first := true
	for corner in _corners(rig):
		if first:
			box = AABB(corner, Vector3.ZERO)
			first = false
		else:
			box = box.expand(corner)
	var radius := clampf(minf(box.size.x, box.size.z) * 0.5, 0.3, 0.75)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.1, 0.06, 0.12, 0.42))
	gradient.set_color(1, Color(0.1, 0.06, 0.12, 0.0))
	gradient.add_point(0.55, Color(0.1, 0.06, 0.12, 0.3))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 128
	texture.height = 128
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = texture
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = quad
	shadow.material_override = material
	shadow.rotation.x = -PI / 2.0
	shadow.position.y = 0.01
	return shadow


## World-space corners of every mesh's bounds.
func _corners(node: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var box := mesh.get_aabb()
		for i in 8:
			out.append(mesh.global_transform * box.get_endpoint(i))
	return out
