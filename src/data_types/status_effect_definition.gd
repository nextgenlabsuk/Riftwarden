class_name StatusEffectDefinition
extends Resource
## A status effect a Warden's hits apply to the Hollow (data in data/effects/).
##
## BURN: magnitude = damage per second per stack.
## CHILL: magnitude = fraction of speed removed while chilled; every hit adds
##        a chill stack and freeze_threshold stacks freeze the enemy.
## POISON: magnitude = fraction of max health lost per second per stack.
## Damage over time ignores armour and is dealt in pulses (StatusLogic).

enum Kind { BURN, CHILL, POISON }

@export var id: StringName
@export var display_name: String
@export var kind: Kind = Kind.BURN
## Seconds the effect lasts after the most recent application.
@export_range(0.1, 60.0) var duration: float = 3.0
@export_range(0.0, 1000.0) var magnitude: float = 0.0
@export_range(1, 20) var max_stacks: int = 1
## CHILL only: stacks that turn into a freeze (0 = never freezes).
@export_range(0, 20) var freeze_threshold: int = 0
## CHILL only: seconds a freeze holds the enemy still.
@export_range(0.0, 10.0) var freeze_duration: float = 0.0


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("status effect: missing id")
	if magnitude <= 0.0:
		problems.append("%s: magnitude must be positive" % id)
	if kind == Kind.CHILL and magnitude >= 1.0:
		problems.append("%s: chill slow must be below 1" % id)
	return problems
