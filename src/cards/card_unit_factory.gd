class_name CardUnitFactory
extends RefCounted
## Creates CardUnit instances from the registry: spawnUnit(cardId, tileIndex,
## mergeRank). Each unit gets fresh stats, its own ability handler and a
## unique id.

var registry: CardRegistry
## Power level per card id for this match (1–5). Units read it when spawned.
var power_levels: Dictionary = {}
## Collection level per card id (CardProgression), fixed for the match.
var card_levels: Dictionary = {}
var _next_id: int = 1


func _init(card_registry: CardRegistry) -> void:
	registry = card_registry


func power_level_for(card_id: String) -> int:
	return int(power_levels.get(card_id, CardStats.MIN_POWER_LEVEL))


## Returns a new unit, or null when the card id is unknown or the tile index
## is negative.
func spawn_unit(card_id: String, tile_index: int, merge_rank: int = 1) -> CardUnit:
	if registry == null or not registry.has_card(card_id) or tile_index < 0:
		return null
	var card := registry.get_card(card_id)
	var unit := CardUnit.new()
	unit.unit_id = _next_id
	_next_id += 1
	unit.card_id = card_id
	unit.card = card
	unit.tile_index = tile_index
	unit.merge_rank = clampi(merge_rank, CardStats.MIN_RANK, CardStats.MAX_RANK)
	unit.power_level = power_level_for(card_id)
	unit.card_level = maxi(int(card_levels.get(card_id, CardStats.MIN_CARD_LEVEL)), CardStats.MIN_CARD_LEVEL)
	unit.stats = CardStats.from_card(card, unit.merge_rank, unit.power_level, unit.card_level)
	unit.ability = card.get("ability", {}) as Dictionary
	unit.ability_params = unit.ability.get("params", {}) as Dictionary
	unit.merge_bonus = unit.ability.get("merge_bonus", {}) as Dictionary
	unit.handler = CardAbilities.create(unit)
	# First basic attack comes after one full interval, like a fresh tower.
	unit.attack_cooldown = unit.stats.attack_interval()
	unit.ability_cooldown = unit.handler.first_cooldown()
	unit.passive_cooldown = unit.bonus("passive_cooldown_sec", 0.0)
	return unit
