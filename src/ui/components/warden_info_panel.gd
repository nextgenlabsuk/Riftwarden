class_name WardenInfoPanel
extends PanelContainer
## Right-hand panel: details of the selected Warden or card.

var _title: Label
var _role: Label
var _affinity: Label
var _stats: Label
var _ability_title: Label
var _ability_text: Label
var _hint: Label
var _details: VBoxContainer
var _status: Label


func _init() -> void:
	name = "WardenInfoPanel"
	var column := VBoxContainer.new()
	add_child(column)
	_hint = UiTheme.make_label("Select a Warden card, then tap a tile to deploy it. Tap a deployed Warden to see its details.", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)

	_details = VBoxContainer.new()
	column.add_child(_details)
	_status = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.GOLD)
	_details.add_child(_status)
	_title = UiTheme.make_label("", UiTheme.FONT_TITLE)
	_details.add_child(_title)
	_role = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_role)
	_affinity = UiTheme.make_label("", UiTheme.FONT_BODY)
	_details.add_child(_affinity)
	_stats = UiTheme.make_label("", UiTheme.FONT_SMALL)
	_details.add_child(_stats)
	_ability_title = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.GOLD)
	_details.add_child(_ability_title)
	_ability_text = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_ability_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_ability_text)
	show_definition(null, "")


## status: short context line such as "Deploying" or "On the field".
func show_definition(definition: WardenDefinition, status: String) -> void:
	_hint.visible = definition == null
	_details.visible = definition != null
	if definition == null:
		return
	_status.text = status
	_title.text = definition.display_name
	_role.text = definition.role
	_affinity.text = "Affinity: %s" % definition.affinity.display_name
	_affinity.add_theme_color_override("font_color", definition.affinity.color)
	var s := definition.stats
	_stats.text = "Damage %s  ·  %s attacks/s\nRange %s m  ·  Crit %d%%\nSummon cost %d Energy" % [
		_fmt(s.damage), _fmt(s.attacks_per_second), _fmt(s.attack_range), roundi(s.crit_chance * 100.0), definition.summon_cost]
	_ability_title.text = "Ability: %s" % definition.ability_name
	_ability_text.text = definition.ability_description


func get_title_text() -> String:
	return _title.text if _details.visible else ""


static func _fmt(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")
