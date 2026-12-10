class_name PassiveDefinition
extends Resource
## An always-on Warden trait.
##
## GUARD: adds magnitude points of regenerating shield to the Rift Core;
##        breaches hit the shield before the Core. Regenerates
##        regen_per_second points per second.
## RADIANCE: orthogonally adjacent Wardens attack magnitude faster
##           (0.2 = +20% attack speed). Several sources add up.

enum Kind { GUARD, RADIANCE }

@export var kind: Kind = Kind.GUARD
@export var display_name: String
@export_multiline var description: String
@export_range(0.0, 1000.0) var magnitude: float = 0.0
@export_range(0.0, 100.0) var regen_per_second: float = 0.0
