class_name StatusPanel
extends PanelContainer
## Left-hand panel: battlefield name, wave progress, Rift Core health and
## the objective.

signal begin_pressed()

var begin_button: Button

var _core_label: Label
var _core_bar: ProgressBar
var _shield_label: Label
var _wave_label: Label
var _countdown_label: Label
var _outcome_label: Label


func _init(battlefield_name: String, objective: String) -> void:
	name = "StatusPanel"
	var column := VBoxContainer.new()
	add_child(column)
	var title := UiTheme.make_label(battlefield_name, UiTheme.FONT_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	column.add_child(UiTheme.make_label("WAVE", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	_wave_label = UiTheme.make_label("", UiTheme.FONT_TITLE)
	column.add_child(_wave_label)
	_countdown_label = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.GOLD)
	column.add_child(_countdown_label)
	begin_button = Button.new()
	begin_button.name = "BeginButton"
	begin_button.text = "Begin wave now"
	begin_button.custom_minimum_size = Vector2(0, 64)
	begin_button.focus_mode = Control.FOCUS_NONE
	begin_button.pressed.connect(func() -> void: begin_pressed.emit())
	column.add_child(begin_button)
	_outcome_label = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.GOLD)
	_outcome_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outcome_label.visible = false
	column.add_child(_outcome_label)
	column.add_child(UiTheme.make_label("RIFT CORE", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	_core_label = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.ACCENT)
	column.add_child(_core_label)
	_core_bar = ProgressBar.new()
	_core_bar.show_percentage = false
	_core_bar.custom_minimum_size = Vector2(0, 16)
	column.add_child(_core_bar)
	_shield_label = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.GOLD)
	_shield_label.visible = false
	column.add_child(_shield_label)
	column.add_child(UiTheme.make_label("OBJECTIVE", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	var objective_label := UiTheme.make_label(objective, UiTheme.FONT_SMALL)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(objective_label)


func set_core_health(current: int, maximum: int) -> void:
	_core_label.text = "%d / %d" % [current, maximum]
	_core_bar.max_value = maximum
	_core_bar.value = current


func set_core_shield(shield: float) -> void:
	var shown := shield > 0.01
	if _shield_label.visible != shown:
		_shield_label.visible = shown
		reset_size.call_deferred()
	_shield_label.text = "Shield %s" % str(snappedf(shield, 0.1)).trim_suffix(".0")


func get_shield_text() -> String:
	return _shield_label.text if _shield_label.visible else ""


## countdown < 0 hides the countdown and the Begin button.
func set_waves(current: int, total: int, countdown: float, next_is_first: bool) -> void:
	_wave_label.text = "%d / %d" % [current, total]
	var waiting := countdown >= 0.0
	if begin_button.visible != waiting:
		_countdown_label.visible = waiting
		begin_button.visible = waiting
		reset_size.call_deferred()
	if waiting:
		var seconds := ceili(countdown)
		_countdown_label.text = ("First wave in %ds" if next_is_first else "Next wave in %ds") % seconds


func set_outcome(text: String, color: Color) -> void:
	_outcome_label.visible = not text.is_empty()
	reset_size.call_deferred()
	_outcome_label.text = text
	_outcome_label.add_theme_color_override("font_color", color)


func get_wave_text() -> String:
	return _wave_label.text
