extends SceneTree
## Renders a head-and-shoulders portrait of every card's unit figure (the same
## procedural UnitRig used in battle) to assets/cards/portraits/<card_id>.png,
## with a transparent background. CardTile shows these instead of the letters.
## Re-run after changing a figure:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility \
##     -s res://tools/render_card_portraits.gd
## (it needs a display, so not --headless).

const OUT_DIR := "res://assets/cards/portraits/"
const SIZE := 256


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.88, 1.0)
	environment.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -30, 0)
	key.light_energy = 1.3
	viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 150, 0)
	fill.light_energy = 0.5
	fill.light_color = Color(0.7, 0.8, 1.0)
	viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	camera.current = true

	var registry := CardRegistry.load_default()
	var count := 0
	for card_id in registry.all_ids():
		var rig := UnitRig.new(UnitLook.for_card(card_id))
		viewport.add_child(rig)
		rig.rotation.y = -0.35  # a three-quarter view
		await process_frame
		# Frame the figure: fit its bounds, weighted toward the head.
		var box := _bounds(rig)
		var focus := box.get_center() + Vector3(0, box.size.y * 0.12, 0)
		var extent := maxf(box.size.y * 0.8, box.size.x * 0.95)
		var distance := extent * 0.5 / tan(deg_to_rad(camera.fov * 0.5)) + box.size.z * 0.5
		camera.position = focus + Vector3(0, extent * 0.12, distance)
		camera.look_at(focus, Vector3.UP)
		for i in 3:
			await process_frame
		var image := viewport.get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path(OUT_DIR + card_id + ".png"))
		rig.queue_free()
		count += 1
	print("Rendered %d portraits to %s" % [count, OUT_DIR])
	quit()


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var local := mesh.global_transform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box
