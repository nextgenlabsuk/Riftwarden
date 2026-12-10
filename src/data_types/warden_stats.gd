class_name WardenStats
extends Resource
## Base combat statistics for a Warden at tier 1.
## Values are tuned in data/wardens/*.tres, never in code.

@export_range(0.0, 10000.0) var damage: float = 10.0
@export_range(0.05, 20.0) var attacks_per_second: float = 1.0
## Attack range in metres on the battlefield.
@export_range(0.5, 40.0) var attack_range: float = 8.0
@export_range(0.0, 1.0) var crit_chance: float = 0.0
@export_range(1.0, 10.0) var crit_multiplier: float = 1.5
