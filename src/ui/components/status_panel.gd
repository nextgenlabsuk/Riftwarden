class_name StatusPanel
extends PanelContainer
## Left-hand panel: battlefield name, Rift Core health and the objective.

var _core_label: Label
var _core_bar: ProgressBar


func _init(battlefield_name: String, objective: String) -> void:
	name = "StatusPanel"
	var column := VBoxContainer.new()
	add_child(column)
	var title := UiTheme.make_label(battlefield_name, UiTheme.FONT_TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	column.add_child(UiTheme.make_label("RIFT CORE", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	_core_label = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.ACCENT)
	column.add_child(_core_label)
	_core_bar = ProgressBar.new()
	_core_bar.show_percentage = false
	_core_bar.custom_minimum_size = Vector2(0, 16)
	column.add_child(_core_bar)
	column.add_child(UiTheme.make_label("OBJECTIVE", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM))
	var objective_label := UiTheme.make_label(objective, UiTheme.FONT_SMALL)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(objective_label)


func set_core_health(current: int, maximum: int) -> void:
	_core_label.text = "%d / %d" % [current, maximum]
	_core_bar.max_value = maximum
	_core_bar.value = current
