extends SceneTree
## Renders the Summon button in its four states side by side and saves a PNG.
## Usage: godot --path . --resolution 1200x320 -s res://tests/visual/capture_summon.gd -- --out=<file.png>


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var out := "res://build/screenshots/summon_states.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	root.content_scale_size = Vector2i(1200, 320)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.45, 0.68, 0.95)
	backdrop.size = Vector2(1200, 320)
	root.add_child(backdrop)
	var buttons: Array[SummonButton] = []
	for i in 4:
		var button := SummonButton.new()
		button.position = Vector2(30 + i * 290, 90)
		button.size = SummonButton.BUTTON_SIZE
		root.add_child(button)
		var caption := UiTheme.make_label(["Idle", "Hover", "Pressed", "Can't summon"][i], 22, Color.WHITE)
		caption.position = Vector2(30 + i * 290 + 70, 20)
		root.add_child(caption)
		buttons.append(button)
	await process_frame
	buttons[0].set_state(30, true, false)
	buttons[1].set_state(30, true, false)
	buttons[1].mouse_entered.emit()
	buttons[2].set_state(30, true, false)
	buttons[2].button_down.emit()
	buttons[3].set_state(30, false, false)
	for i in 40:
		await process_frame
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	print("Saved ", out)
	quit()
