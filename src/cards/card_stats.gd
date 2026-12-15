class_name CardStats
extends RefCounted
## A unit's combat stats at one merge rank and in-match power level, plus the
## calculator that produces them.
##
## Formula (all from the card's JSON):
##   attack_damage = base_damage * (1 + POWER_BONUS_PER_LEVEL * (power_level - 1))
##                   * damage_per_rank ^ (rank - 1)
##   attack_speed  = base_speed * speed_per_rank ^ (rank - 1)
## Power level 1 is the starting level, so it adds nothing; level 5 adds +60%.
##
## Card level (the out-of-match collection level, see CardProgression)
## multiplies on top: damage x(1 + 0.10 * (level - 1)) and attack speed
## x(1 + 0.05 * (level - 1)). Level 1 adds nothing.

const MIN_RANK := 1
const MAX_RANK := 7
const MIN_POWER_LEVEL := 1
const MAX_POWER_LEVEL := 5
## +15% of base damage for every in-match power level above 1.
const POWER_BONUS_PER_LEVEL := 0.15
const MIN_CARD_LEVEL := 1
## +10% damage and +5% attack speed for every card level above 1.
const CARD_LEVEL_DAMAGE_BONUS := 0.10
const CARD_LEVEL_SPEED_BONUS := 0.05

var card_id: String = ""
var merge_rank: int = 1
var power_level: int = 1
var card_level: int = 1
var attack_damage: float = 0.0
var attack_speed: float = 0.0
var crit_chance: float = 0.0
var crit_damage: float = 1.5
var target_priority: String = "first"
## attack_damage divided by the card's base damage. Abilities multiply their
## flat damage numbers (crater_damage, poison_dps and so on) by this, so
## abilities grow with rank and power just like basic attacks.
var power_multiplier: float = 1.0


## Seconds between basic attacks.
func attack_interval() -> float:
	return 1.0 / maxf(attack_speed, 0.001)


## Damage per second from basic attacks with average crits.
func expected_dps() -> float:
	return attack_damage * attack_speed * (1.0 + crit_chance * (crit_damage - 1.0))


func describe() -> String:
	return "%s level %d rank %d power %d: damage %.1f, speed %.2f/s, crit %d%% x%.2f" % [
		card_id, card_level, merge_rank, power_level, attack_damage, attack_speed,
		roundi(crit_chance * 100.0), crit_damage]


## getUnitStats(cardId, mergeRank, manaPowerLevel). Rank is clamped to 1–7 and
## power level to 1–5. Returns null for an unknown card.
static func get_unit_stats(registry: CardRegistry, card_id: String, merge_rank: int, power_level: int = 1, level: int = 1) -> CardStats:
	if registry == null or not registry.has_card(card_id):
		return null
	return from_card(registry.get_card(card_id), merge_rank, power_level, level)


static func level_damage_multiplier(level: int) -> float:
	return 1.0 + CARD_LEVEL_DAMAGE_BONUS * (maxi(level, MIN_CARD_LEVEL) - 1)


static func level_speed_multiplier(level: int) -> float:
	return 1.0 + CARD_LEVEL_SPEED_BONUS * (maxi(level, MIN_CARD_LEVEL) - 1)


static func from_card(card: Dictionary, merge_rank: int, power_level: int = 1, level: int = 1) -> CardStats:
	var base: Dictionary = card.get("base_stats", {})
	var scaling: Dictionary = card.get("merge_scaling", {})
	var stats := CardStats.new()
	stats.card_id = str(card.get("id", ""))
	stats.merge_rank = clampi(merge_rank, MIN_RANK, MAX_RANK)
	stats.power_level = clampi(power_level, MIN_POWER_LEVEL, MAX_POWER_LEVEL)
	stats.card_level = maxi(level, MIN_CARD_LEVEL)
	var steps := stats.merge_rank - 1
	var power_bonus := (1.0 + POWER_BONUS_PER_LEVEL * (stats.power_level - 1)) * level_damage_multiplier(stats.card_level)
	var damage_scale := pow(float(scaling.get("damage_per_rank", 1.0)), steps)
	var speed_scale := pow(float(scaling.get("speed_per_rank", 1.0)), steps)
	stats.attack_damage = float(base.get("attack_damage", 0.0)) * power_bonus * damage_scale
	stats.attack_speed = float(base.get("attack_speed", 0.0)) * speed_scale * level_speed_multiplier(stats.card_level)
	stats.crit_chance = float(base.get("crit_chance", 0.0))
	stats.crit_damage = float(base.get("crit_damage", 1.5))
	stats.target_priority = str(base.get("target_priority", "first"))
	stats.power_multiplier = power_bonus * damage_scale
	return stats
