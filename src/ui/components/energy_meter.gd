class_name EnergyMeter
extends PanelContainer
## Shows current Energy and how full the Energy reserve is.

const ANIMATION_SECONDS: float = 0.25

var _value_label: Label
var _bar: ProgressBar
var _shown_value: float = 0.0
var _tween: Tween


func _init() -> void:
	name = "EnergyMeter"
	custom_minimum_size = Vector2(250, 0)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(column)
	column.add_child(UiTheme.make_label("ENERGY", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	_value_label = UiTheme.make_label("0", UiTheme.FONT_HUGE, UiTheme.ENERGY)
	column.add_child(_value_label)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	UiTheme.fill_bar_color(_bar, UiTheme.ENERGY)
	column.add_child(_bar)


func get_displayed_text() -> String:
	return _value_label.text


func set_energy(current: int, cap: int, animate: bool = true) -> void:
	_bar.max_value = cap
	_bar.value = current
	if _tween != null:
		_tween.kill()
	if not animate or not is_inside_tree():
		_set_shown(current)
		return
	_tween = create_tween()
	_tween.tween_method(_set_shown, _shown_value, float(current), ANIMATION_SECONDS)


func _set_shown(value: float) -> void:
	_shown_value = value
	_value_label.text = str(roundi(value))
