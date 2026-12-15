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
## with Lanczos for clean, high-detail edges.
##
## Re-run after changing a figure:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility \
##     -s res://tools/render_sprite_sheets.gd [-- --only=<card_id>]
## (it needs a display, so not --headless).

const OUT_DIR := "res://assets/cards/sprites/"
const FRAME := 256
const SUPERSAMPLE := 2
const PITCH_DEG := 30.0  # camera looks down at the figure, like the battle camera
const DIRECTIONS: Array[String] = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
const IDLE_FRAMES := 4
const LUNGE_KEEP := 0.3  # share of an attack lunge baked into the sprite
const MARGIN := 1.04  # breathing room around the widest pose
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
	environment.ambient_light_color = Color(0.86, 0.89, 1.0)
	environment.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	# Key light from the upper left of the screen, like the battlefield sun.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-45, -35, 0)
	key.light_energy = 1.25
	viewport.add_child(key)
	# Soft fills so the back views (facing up) still read clearly.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, 160, 0)
	fill.light_energy = 0.55
	fill.light_color = Color(0.72, 0.8, 1.0)
	viewport.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 60, 0)
	rim.light_energy = 0.35
	rim.light_color = Color(1.0, 0.9, 0.75)
	viewport.add_child(rim)


## Sprite-only touches: hide particle effects (they are drawn by the game, not
## baked in), and give every solid surface a fine grain so cloth, metal and
## bark read as textured at sprite size.
func _dress_for_sprites(rig: UnitRig) -> void:
	for particles in rig.find_children("*", "CPUParticles3D", true, false):
		(particles as Node3D).visible = false
	var grain := _grain_texture()
	for child in rig.find_children("*", "MeshInstance3D", true, false):
		var material := (child as MeshInstance3D).material_override as StandardMaterial3D
		if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if material.emission_enabled or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		material.albedo_texture = grain
		material.uv1_triplanar = true
		material.uv1_world_triplanar = false
		material.uv1_scale = Vector3.ONE * 2.2
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


var _grain: ImageTexture


## Soft, mostly-white noise that multiplies the albedo by 0.82..1.0.
func _grain_texture() -> ImageTexture:
	if _grain == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.045
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 4
		var image := noise.get_seamless_image(256, 256)
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var v := 0.82 + 0.18 * image.get_pixel(x, y).r
				image.set_pixel(x, y, Color(v, v, v * 0.98))
		image.generate_mipmaps()
		_grain = ImageTexture.create_from_image(image)
	return _grain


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
