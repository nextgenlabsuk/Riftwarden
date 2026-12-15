class_name BattlefieldInput
extends Control
## Full-screen input surface behind the HUD panels. Turns pointer input on the
## battlefield into tap, hover and card-drop events in viewport coordinates.

signal tapped(screen_position: Vector2)
signal hovered(screen_position: Vector2)
signal hover_ended()
signal card_dropped(warden_id: StringName, screen_position: Vector2)
## A press that moved before release (used to drag one Warden onto another).
signal dragged(from_position: Vector2, to_position: Vector2)
## A press moved past the tap slop: a drag began at from_position.
signal drag_started(from_position: Vector2)

## Movement beyond this many pixels turns a press into a drag, not a tap.
const TAP_SLOP: float = 24.0

var _press_position: Vector2 = Vector2.ZERO
var _pressing: bool = false
var _drag_announced: bool = false


func _init() -> void:
	name = "BattlefieldInput"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		var screen_pos := _to_viewport(button.position)
		if button.pressed:
			_pressing = true
			_drag_announced = false
			_press_position = screen_pos
		elif _pressing:
			_pressing = false
			if screen_pos.distance_to(_press_position) <= TAP_SLOP:
				tapped.emit(screen_pos)
			else:
				dragged.emit(_press_position, screen_pos)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		var at := _to_viewport(motion.position)
		if _pressing and not _drag_announced and at.distance_to(_press_position) > TAP_SLOP:
			_drag_announced = true
			drag_started.emit(_press_position)
		hovered.emit(at)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		hover_ended.emit()


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and (data as Dictionary).get("kind") == WardenCard.DRAG_KIND
	if ok:
		hovered.emit(_to_viewport(at_position))
	return ok


func _drop_data(at_position: Vector2, data: Variant) -> void:
	card_dropped.emit(StringName((data as Dictionary)["warden_id"]), _to_viewport(at_position))


func _to_viewport(local_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * local_position
