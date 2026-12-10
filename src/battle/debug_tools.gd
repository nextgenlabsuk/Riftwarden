class_name DebugTools
extends Node
## Developer shortcuts, active only in debug builds (editor and debug exports).
##   F1  show or hide grid cell coordinates
##   F2  add Energy
##   F3  clear all Wardens from the board
##   F12 save a screenshot to user://screenshots/

@export var controller: BattleController

var _labels_visible: bool = false


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if controller == null:
		return
	if event.is_action_pressed(&"debug_toggle_overlay"):
		_labels_visible = not _labels_visible
		controller.grid_view.set_cell_labels_visible(_labels_visible)
	elif event.is_action_pressed(&"debug_add_energy"):
		controller.state.economy.add(controller.config.debug_energy_grant)
	elif event.is_action_pressed(&"debug_clear_board"):
		controller.state.remove_all_units()
	elif event.is_action_pressed(&"debug_screenshot"):
		save_screenshot()
	else:
		return
	get_viewport().set_input_as_handled()


func save_screenshot() -> String:
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var path := "user://screenshots/battle_%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	get_viewport().get_texture().get_image().save_png(path)
	print("Screenshot saved to %s" % ProjectSettings.globalize_path(path))
	return path
