extends TestCase
## Guards the project-wide configuration that Stage 0 establishes.


func test_display_is_landscape_with_expand_stretch() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 4, "sensor landscape")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "expand")
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920)
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080)


func test_mobile_renderer_with_fallback() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile")
	assert_true(ProjectSettings.get_setting("rendering/rendering_device/fallback_to_opengl3"))


func test_input_actions_exist_with_events() -> void:
	for action in [&"cancel", &"debug_toggle_overlay", &"debug_add_energy", &"debug_clear_board", &"debug_screenshot"]:
		assert_true(InputMap.has_action(action), "missing action %s" % action)
		if InputMap.has_action(action):
			assert_false(InputMap.action_get_events(action).is_empty(), "action %s has no events" % action)


func test_touch_emulates_mouse() -> void:
	assert_true(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch"))
