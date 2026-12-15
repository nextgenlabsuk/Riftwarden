class_name AbilityDefinition
extends Resource
## A Warden's active ability. The Warden charges it by attacking; the player
## triggers it from the Warden panel once the charge is full.
##
## INFERNO_WAVE: damage + full burn to every enemy in radius around the
##               densest group in range.
## FROZEN_GROUND: a zone at the densest group that slows by magnitude.
## THUNDERSTORM: a zone at the densest group that strikes a random enemy
##               inside it every interval seconds for damage.
## ROOTED_DOMINION: roots every enemy in radius for duration seconds.
## SANCTUARY_SHIELD: magnitude points of temporary Core shield for duration
##                   seconds, and enemies within radius of the Core are
##                   pushed back knockback metres along their route.
## RADIANT_RESTORATION: heals the Core by magnitude and makes every Warden
##                      attack haste faster for duration seconds.

enum Kind { INFERNO_WAVE, FROZEN_GROUND, THUNDERSTORM, ROOTED_DOMINION, SANCTUARY_SHIELD, RADIANT_RESTORATION }

@export var kind: Kind = Kind.INFERNO_WAVE
## Attacks needed to fill the charge meter.
@export_range(1, 200) var charge_attacks: int = 10
@export_range(0.0, 20.0) var radius: float = 0.0
@export_range(0.0, 30.0) var duration: float = 0.0
@export_range(0.0, 10000.0) var damage: float = 0.0
@export_range(0.0, 1000.0) var magnitude: float = 0.0
## THUNDERSTORM: seconds between strikes.
@export_range(0.0, 10.0) var interval: float = 0.0
## SANCTUARY_SHIELD: metres enemies are pushed back.
@export_range(0.0, 20.0) var knockback: float = 0.0
## RADIANT_RESTORATION: attack speed bonus for every Warden (0.4 = +40%).
@export_range(0.0, 5.0) var haste: float = 0.0
## INFERNO_WAVE: effect applied at full stacks to every enemy hit.
@export var effect: StatusEffectDefinition


## True when the ability is aimed at enemies within the Warden's range.
func needs_target() -> bool:
	return kind == Kind.INFERNO_WAVE or kind == Kind.FROZEN_GROUND \
		or kind == Kind.THUNDERSTORM or kind == Kind.ROOTED_DOMINION


func validate(owner_id: StringName) -> PackedStringArray:
	var problems := PackedStringArray()
	if needs_target() and radius <= 0.0:
		problems.append("%s: ability needs a radius" % owner_id)
	if (kind == Kind.FROZEN_GROUND or kind == Kind.THUNDERSTORM or kind == Kind.ROOTED_DOMINION) and duration <= 0.0:
		problems.append("%s: ability needs a duration" % owner_id)
	if kind == Kind.THUNDERSTORM and (interval <= 0.0 or damage <= 0.0):
		problems.append("%s: thunderstorm needs an interval and damage" % owner_id)
	if kind == Kind.INFERNO_WAVE and effect == null:
		problems.append("%s: inferno wave needs a burn effect" % owner_id)
	return problems
