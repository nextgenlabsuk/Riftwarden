class_name CardUnit
extends RefCounted
## One deployed card unit on the board: its stats plus all the per-unit state
## that combat changes (cooldowns, counters, stacks, buffs, shields, debuffs).
##
## The `ability` and `merge_bonus` Dictionaries are references into the card
## data, not copies, so every unit of a card reads the same tuning values.

var unit_id: int = 0
var card_id: String = ""
var card: Dictionary = {}
var tile_index: int = -1
var merge_rank: int = 1
var power_level: int = 1
## Out-of-match collection level (CardProgression); fixed for the match.
var card_level: int = 1
var stats: CardStats
var ability: Dictionary = {}
var ability_params: Dictionary = {}
var merge_bonus: Dictionary = {}
## The ability's behaviour object (see CardAbility), set by the dispatcher.
var handler: CardAbility

# Timers, in seconds until the next event.
var attack_cooldown: float = 0.0
## Counts down to the next on_interval / on_cooldown / aura pulse.
var ability_cooldown: float = 0.0
## A second, independent timer for passives some merge bonuses add (the
## Rift Shepherd's passive pull).
var passive_cooldown: float = 0.0

# Counters and stacks.
var attack_counter: int = 0
var resonance_stacks: int = 0
var total_attacks: int = 0
var total_damage: float = 0.0
## Bleed stacks this unit has on each enemy: enemy id -> stack count.
var bleed_stacks: Dictionary = {}

## Timed buffs: each is {"id", "attack_speed", "damage", "flat_damage", "remaining"}.
var buffs: Array[Dictionary] = []
## Shields absorb one debuff each: {"source_id", "remaining"}.
var shields: Array[Dictionary] = []
## Debuffs from enemy saboteurs: {"id", "attack_speed_mult", "remaining"}.
var debuffs: Array[Dictionary] = []


## True for units made by a merge (rank 2+): their merge_bonus is active.
func merge_bonus_active() -> bool:
	return merge_rank >= 2


func trigger() -> String:
	return str(ability.get("trigger", ""))


## A number from ability.params, or `fallback`.
func param(key: String, fallback: float = 0.0) -> float:
	return float(ability_params.get(key, fallback))


## A number from merge_bonus when the bonus is active, otherwise `fallback`.
func bonus(key: String, fallback: float = 0.0) -> float:
	if not merge_bonus_active():
		return fallback
	return float(merge_bonus.get(key, fallback))


## A number from the ability Dictionary itself (interval_sec, cooldown_sec...).
func ability_number(key: String, fallback: float = 0.0) -> float:
	return float(ability.get(key, fallback))


## Replaces stats after a power level change, keeping all combat state.
func set_power_level(level: int) -> void:
	power_level = clampi(level, CardStats.MIN_POWER_LEVEL, CardStats.MAX_POWER_LEVEL)
	stats = CardStats.from_card(card, merge_rank, power_level, card_level)


# --- Buffs -------------------------------------------------------------------

func add_buff(buff_id: String, duration: float, attack_speed: float = 0.0, damage: float = 0.0, flat_damage: float = 0.0) -> void:
	# The same buff refreshes instead of stacking.
	for buff in buffs:
		if buff["id"] == buff_id:
			buff["remaining"] = maxf(float(buff["remaining"]), duration)
			buff["attack_speed"] = maxf(float(buff["attack_speed"]), attack_speed)
			buff["damage"] = maxf(float(buff["damage"]), damage)
			buff["flat_damage"] = maxf(float(buff["flat_damage"]), flat_damage)
			return
	buffs.append({"id": buff_id, "attack_speed": attack_speed, "damage": damage,
		"flat_damage": flat_damage, "remaining": duration})


func has_buff(buff_id: String) -> bool:
	for buff in buffs:
		if buff["id"] == buff_id:
			return true
	return false


func buff_attack_speed() -> float:
	var total := 0.0
	for buff in buffs:
		total += float(buff["attack_speed"])
	return total


func buff_damage() -> float:
	var total := 0.0
	for buff in buffs:
		total += float(buff["damage"])
	return total


func buff_flat_damage() -> float:
	var total := 0.0
	for buff in buffs:
		total += float(buff["flat_damage"])
	return total


# --- Shields -----------------------------------------------------------------

func add_shield(source_id: int, duration: float) -> void:
	for shield in shields:
		if int(shield["source_id"]) == source_id:
			shield["remaining"] = maxf(float(shield["remaining"]), duration)
			return
	shields.append({"source_id": source_id, "remaining": duration})


func has_shield() -> bool:
	return not shields.is_empty()


## Breaks the oldest shield. Returns the id of the unit that granted it, or -1.
func break_shield() -> int:
	if shields.is_empty():
		return -1
	var shield: Dictionary = shields.pop_front()
	return int(shield["source_id"])


# --- Debuffs -----------------------------------------------------------------

func add_debuff(debuff_id: String, duration: float, attack_speed_mult: float) -> void:
	for debuff in debuffs:
		if debuff["id"] == debuff_id:
			debuff["remaining"] = maxf(float(debuff["remaining"]), duration)
			return
	debuffs.append({"id": debuff_id, "attack_speed_mult": attack_speed_mult, "remaining": duration})


## Removes up to `count` debuffs, newest first. Returns how many were removed.
func cleanse(count: int = 1) -> int:
	var removed := 0
	while removed < count and not debuffs.is_empty():
		debuffs.pop_back()
		removed += 1
	return removed


func debuff_speed_multiplier() -> float:
	var mult := 1.0
	for debuff in debuffs:
		mult *= float(debuff["attack_speed_mult"])
	return mult


# --- Combat numbers ----------------------------------------------------------

## Attacks per second after buffs and debuffs.
func effective_attack_speed() -> float:
	return stats.attack_speed * (1.0 + buff_attack_speed()) * debuff_speed_multiplier()


## Counts timed buffs, shields and debuffs down and drops the expired ones.
## A shield that runs out has not been broken, so it fires no event.
func tick_effects(delta: float) -> void:
	for list: Array[Dictionary] in [buffs, shields, debuffs]:
		for i in range(list.size() - 1, -1, -1):
			list[i]["remaining"] = float(list[i]["remaining"]) - delta
			if float(list[i]["remaining"]) <= 0.0:
				list.remove_at(i)
