class_name WardenDefinition
extends Resource
## Data definition of a Warden type. One .tres per Warden in data/wardens/.

@export var id: StringName
@export var display_name: String
## Short role line shown on cards and panels, e.g. "Flame damage specialist".
@export var role: String
@export var affinity: AffinityDefinition
@export_range(0, 999) var summon_cost: int = 0
@export var stats: WardenStats
## Which enemy in range this Warden attacks.
@export var target_priority: TargetPriority.Mode = TargetPriority.Mode.FIRST
## How the basic attack is delivered, plus any on-hit status effect.
@export var attack: AttackProfile
## Optional always-on trait (Guard, Radiance).
@export var passive: PassiveDefinition
@export var ability_name: String
@export_multiline var ability_description: String
@export var ability: AbilityDefinition
## Presentation scene placed on the battlefield. Presentation only: it must
## not contain gameplay rules.
@export var view_scene: PackedScene


## Returns a list of problems; empty when the definition is valid.
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if display_name.is_empty():
		problems.append("%s: missing display name" % id)
	if affinity == null:
		problems.append("%s: missing affinity" % id)
	if stats == null:
		problems.append("%s: missing stats" % id)
	if summon_cost <= 0:
		problems.append("%s: summon cost must be positive" % id)
	if view_scene == null:
		problems.append("%s: missing view scene" % id)
	if ability_name.is_empty():
		problems.append("%s: missing ability name" % id)
	if attack == null:
		problems.append("%s: missing attack profile" % id)
	else:
		problems.append_array(attack.validate(id))
	if ability == null:
		problems.append("%s: missing ability" % id)
	else:
		problems.append_array(ability.validate(id))
	return problems
