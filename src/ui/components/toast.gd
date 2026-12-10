class_name Toast
extends PanelContainer
## Short message that fades out, used for rejected actions.

const HOLD_SECONDS: float = 1.2
const FADE_SECONDS: float = 0.35

var _label: Label
var _tween: Tween


func _init() -> void:
	name = "Toast"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.DANGER))
	_label = UiTheme.make_label("", UiTheme.FONT_BODY)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	modulate.a = 0.0
	visible = false


func show_message(text: String) -> void:
	_label.text = text
	visible = true
	modulate.a = 1.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(func() -> void: visible = false)


func get_message() -> String:
	return _label.text if visible else ""
