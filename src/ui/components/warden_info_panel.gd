class_name WardenInfoPanel
extends PanelContainer
## Right-hand panel: details of the selected Warden or card. For a Warden on
## the field it also shows the ability charge and the "Use ability" button.

signal ability_pressed()

var ability_button: Button

var _title: Label
var _role: Label
var _affinity: Label
var _stats: Label
var _ability_title: Label
var _ability_text: Label
var _hint: Label
var _details: VBoxContainer
var _status: Label
var _attack: Label
var _passive: Label
var _charge_bar: ProgressBar
var _charge_label: Label
var _ability_name: String = ""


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
	_attack = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_attack.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_attack)
	_passive = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.ACCENT)
	_passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_passive)
	_ability_title = UiTheme.make_label("", UiTheme.FONT_BODY, UiTheme.GOLD)
	_details.add_child(_ability_title)
	_ability_text = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_ability_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.add_child(_ability_text)
	_charge_label = UiTheme.make_label("", UiTheme.FONT_SMALL, UiTheme.TEXT_DIM)
	_details.add_child(_charge_label)
	_charge_bar = ProgressBar.new()
	_charge_bar.show_percentage = false
	_charge_bar.custom_minimum_size = Vector2(0, 14)
	_charge_bar.max_value = 1.0
	_details.add_child(_charge_bar)
	ability_button = Button.new()
	ability_button.name = "AbilityButton"
	ability_button.custom_minimum_size = Vector2(0, 72)
	ability_button.focus_mode = Control.FOCUS_NONE
	ability_button.pressed.connect(func() -> void: ability_pressed.emit())
	_details.add_child(ability_button)
	show_definition(null, "")


## status: short context line such as "Deploying" or "On the field".
func show_definition(definition: WardenDefinition, status: String, rank: int = 1) -> void:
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
	var damage := s.damage * DamageCalculator.tier_multiplier(rank)
	_stats.text = "Rank %d  ·  Damage %s  ·  %s attacks/s\nRange %s m  ·  Crit %d%%\nSummon cost %d Energy" % [
		rank, _fmt(damage), _fmt(s.attacks_per_second), _fmt(s.attack_range), roundi(s.crit_chance * 100.0), definition.summon_cost]
	_attack.text = "%s · targets %s" % [_describe_attack(definition.attack), TargetPriority.describe(definition.target_priority).to_lower()]
	_passive.visible = definition.passive != null
	if definition.passive != null:
		_passive.text = "%s: %s" % [definition.passive.display_name, definition.passive.description]
	_ability_name = definition.ability_name
	_ability_title.text = "Ability: %s" % definition.ability_name
	_ability_text.text = definition.ability_description
	show_charge(-1.0, false)


## Shows a deployed Warden's ability charge (0..1). A negative value hides
## the charge controls (for cards that are not on the field yet).
func show_charge(fraction: float, ready: bool) -> void:
	var on_field := fraction >= 0.0
	if _charge_bar.visible != on_field:
		_charge_bar.visible = on_field
		_charge_label.visible = on_field
		ability_button.visible = on_field
		reset_size.call_deferred()
	if not on_field:
		return
	_charge_bar.value = fraction
	_charge_label.text = "ABILITY READY" if ready else "Charging · %d%%" % floori(fraction * 100.0)
	_charge_label.add_theme_color_override("font_color", UiTheme.GOLD if ready else UiTheme.TEXT_DIM)
	ability_button.disabled = not ready
	ability_button.text = "Use %s" % _ability_name if ready else "Charging…"


func is_ability_button_shown() -> bool:
	return _details.visible and ability_button.visible


static func _describe_attack(attack: AttackProfile) -> String:
	if attack == null:
		return ""
	match attack.kind:
		AttackProfile.Kind.BOLT:
			return "Single-target bolt" + (" · applies %s" % attack.on_hit_effect.display_name if attack.on_hit_effect != null else "")
		AttackProfile.Kind.LOBBED:
			return "Lobbed splash (%s m)" % _fmt(attack.splash_radius) + (" · applies %s" % attack.on_hit_effect.display_name if attack.on_hit_effect != null else "")
		AttackProfile.Kind.CHAIN:
			return "Chain lightning, %d jumps" % attack.chain_jumps
		AttackProfile.Kind.PULSE:
			return "Shockwave hits all in range"
		AttackProfile.Kind.BEAM:
			return "Instant light beam"
	return ""


func get_title_text() -> String:
	return _title.text if _details.visible else ""


static func _fmt(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")
