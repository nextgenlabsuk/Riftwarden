class_name WardenUnit
extends RefCounted
## One Warden placed on the battlefield.

var unit_id: int
var definition: WardenDefinition
var cell: Vector2i
## Merge rank (1-based). Two Wardens of the same type and rank merge into
## one of the next rank. Each rank adds damage (DamageCalculator.TIER_BONUS)
## and attack speed (BattleConfig.rank_attack_speed_bonus).
var tier: int = 1
## World position the Warden attacks from (set when placed).
var position: Vector3 = Vector3.ZERO
## Seconds until the Warden may attack again.
var attack_cooldown: float = 0.0


func _init(p_unit_id: int, p_definition: WardenDefinition, p_cell: Vector2i) -> void:
	unit_id = p_unit_id
	definition = p_definition
	cell = p_cell
## Attacks made since the ability was last used (capped at the requirement).
var charged_attacks: int = 0
## Attack speed multiplier this tick (Radiance, Radiant Restoration).
var haste: float = 1.0


## Ability charge, 0..1. Full means the ability can be used.
func charge() -> float:
	if definition.ability == null:
		return 0.0
	return clampf(float(charged_attacks) / float(definition.ability.charge_attacks), 0.0, 1.0)


func is_ability_ready() -> bool:
	return definition.ability != null and charged_attacks >= definition.ability.charge_attacks


## Adds one attack's worth of ability charge.
func add_charge() -> void:
	if definition.ability != null:
		charged_attacks = mini(charged_attacks + 1, definition.ability.charge_attacks)
