extends SceneTree
## Renders the lobby's centrepiece: the arena's floating island (SkyIsleView)
## in bright daylight with Shattered Crossing's look, seen from a low
## three-quarter angle, on a transparent background. The lobby draws it over
## its animated day sky (LobbyBackdrop).
##   xvfb-run -a godot --path . --rendering-method gl_compatibility \
##     -s res://tools/render_lobby_backdrop.gd
## (it needs a display, so not --headless).

const OUT := "res://assets/ui/menu/lobby_island.png"
const SIZE := Vector2i(1080, 900)


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.88, 1.0)
	environment.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	# Warm high sun from the right, soft sky fill from the left.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 40, 0)
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.95, 0.85)
	viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, -140, 0)
	fill.light_energy = 0.45
	fill.light_color = Color(0.7, 0.85, 1.0)
	viewport.add_child(fill)

	var layout := load("res://data/battlefields/sky_isle_arena.tres") as BattlefieldLayout
	var view := SkyIsleView.new()
	view.apply_look(StageLook.for_stage(StageLook.DEFAULT_ID))
	viewport.add_child(view)
	view.build(layout, GridGeometry.new(layout))
	# The lobby draws its own drifting mist, so the arena's white clouds go.
	for cloud in view._clouds:
		cloud.visible = false
	view.set_process(false)
	var camera := Camera3D.new()
	camera.fov = 34.0
	viewport.add_child(camera)
	camera.current = true
	camera.position = Vector3(0, 17, 46)
	camera.look_at(Vector3(0, -2.5, -1.5))
	for i in 12:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUT))
	print("Saved ", OUT)
	quit()
