class_name WardenUnit
extends RefCounted
## One Warden placed on the battlefield.

var unit_id: int
var definition: WardenDefinition
var cell: Vector2i
## In-battle upgrade tier (1-based). Raised by tactical upgrades in Stage 6.
var tier: int = 1
## World position the Warden attacks from (set when placed).
var position: Vector3 = Vector3.ZERO
## Seconds until the Warden may attack again.
var attack_cooldown: float = 0.0


func _init(p_unit_id: int, p_definition: WardenDefinition, p_cell: Vector2i) -> void:
	unit_id = p_unit_id
	definition = p_definition
	cell = p_cell
