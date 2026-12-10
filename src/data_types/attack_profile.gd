class_name AttackProfile
extends Resource
## How a Warden's basic attack is delivered.
##
## BOLT: a homing projectile that hits one enemy.
## LOBBED: a homing projectile that splashes everything near the impact.
## CHAIN: instant lightning that jumps between nearby enemies.
## PULSE: an instant shockwave hitting every enemy in the Warden's range.
## BEAM: an instant ray that hits one enemy.

enum Kind { BOLT, LOBBED, CHAIN, PULSE, BEAM }

@export var kind: Kind = Kind.BOLT
## LOBBED: radius of the splash, metres.
@export_range(0.0, 10.0) var splash_radius: float = 0.0
## CHAIN: extra enemies hit after the first.
@export_range(0, 10) var chain_jumps: int = 0
## CHAIN: how far each jump may reach, metres.
@export_range(0.0, 20.0) var chain_range: float = 0.0
## CHAIN: damage lost per jump (0.25 = 25% less each jump).
@export_range(0.0, 1.0) var chain_falloff: float = 0.0
## Applied to every enemy the attack damages (optional).
@export var on_hit_effect: StatusEffectDefinition


func is_instant() -> bool:
	return kind == Kind.CHAIN or kind == Kind.PULSE or kind == Kind.BEAM


func validate(owner_id: StringName) -> PackedStringArray:
	var problems := PackedStringArray()
	if kind == Kind.LOBBED and splash_radius <= 0.0:
		problems.append("%s: lobbed attack needs a splash radius" % owner_id)
	if kind == Kind.CHAIN and (chain_jumps <= 0 or chain_range <= 0.0):
		problems.append("%s: chain attack needs jumps and a jump range" % owner_id)
	if on_hit_effect != null:
		problems.append_array(on_hit_effect.validate())
	return problems
