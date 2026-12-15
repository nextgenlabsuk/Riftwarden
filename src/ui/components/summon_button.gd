class_name SummonButton
extends Button
## The battle's only deploy control: summons a random Warden from the deck
## onto a random empty tile. Shows the current Mana cost, and dims when the
## player can't afford it or the board is full.

const BUTTON_SIZE := Vector2(300, 150)

var cost: int = 0
var available: bool = true

var _title: Label
var _cost_label: Label


func _init() -> void:
	name = "SummonButton"
	custom_minimum_size = BUTTON_SIZE
	focus_mode = Control.FOCUS_NONE
	add_theme_stylebox_override("normal", UiTheme.button_style("normal"))
	add_theme_stylebox_override("hover", UiTheme.button_style("hover"))
	add_theme_stylebox_override("pressed", UiTheme.button_style("pressed"))
	add_theme_stylebox_override("disabled", UiTheme.button_style("disabled"))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_title = UiTheme.make_label("SUMMON", UiTheme.FONT_HUGE, Color(0.25, 0.15, 0.06))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_constant_override("outline_size", 0)
	column.add_child(_title)
	_cost_label = UiTheme.make_label("", UiTheme.FONT_TITLE, Color(0.1, 0.35, 0.55))
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_cost_label)


## cost: Mana for the next summon. available: false when it can't happen now.
func set_state(next_cost: int, can_summon: bool, board_full: bool) -> void:
	cost = next_cost
	available = can_summon
	_cost_label.text = "Board full" if board_full else "%d Mana" % next_cost
	_cost_label.add_theme_color_override("font_color", Color(0.1, 0.35, 0.55) if can_summon else UiTheme.DANGER.darkened(0.3))
	modulate = Color.WHITE if can_summon else Color(0.75, 0.72, 0.68)
