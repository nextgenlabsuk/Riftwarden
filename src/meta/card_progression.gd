class_name CardProgression
extends RefCounted
## Out-of-match card levels. Spending gold plus duplicate copies raises a
## card's level, and every level above 1 gives +10% damage and +5% attack
## speed in battle (CardStats.from_card's `level`).
##
## [Custom addition] The level cap, copy counts and gold prices are not in the
## card JSON or the project rules; they are placeholders to tune.

const MAX_LEVEL := 10
## Copies needed to go from level N to N + 1 (index N - 1), by rarity.
const CARDS_NEEDED: Dictionary = {
	"Common": [2, 4, 8, 12, 20, 35, 50, 80, 120],
	"Rare": [2, 3, 5, 8, 12, 18, 25, 35, 50],
	"Epic": [1, 2, 3, 5, 7, 10, 14, 18, 24],
	"Legendary": [1, 1, 2, 3, 4, 6, 8, 10, 12],
}
## Gold for the same step on a Common card; other rarities multiply it.
const GOLD_NEEDED: Array[int] = [50, 100, 200, 400, 700, 1100, 1600, 2500, 4000]
## [Custom addition] Account XP for reaching level N is N times this.
const XP_PER_LEVEL := 5
const RARITY_GOLD_FACTOR: Dictionary = {"Common": 1.0, "Rare": 1.5, "Epic": 2.5, "Legendary": 4.0}


static func is_max(level: int) -> bool:
	return level >= MAX_LEVEL


## Copies needed to level up from `level`, or 0 at the cap (or when locked).
static func cards_needed(rarity: String, level: int) -> int:
	if level < 1 or is_max(level):
		return 0
	var table: Array = CARDS_NEEDED.get(rarity, CARDS_NEEDED["Common"])
	return int(table[level - 1])


static func gold_needed(rarity: String, level: int) -> int:
	if level < 1 or is_max(level):
		return 0
	return roundi(GOLD_NEEDED[level - 1] * float(RARITY_GOLD_FACTOR.get(rarity, 1.0)))


## "" when the card can level up now, otherwise the reason it can't.
static func upgrade_block(registry: CardRegistry, profile: PlayerProfile, card_id: String) -> String:
	var level := profile.level(card_id)
	if level < 1:
		return "Locked"
	if is_max(level):
		return "Max level"
	var rarity := str(registry.get_card(card_id).get("rarity", "Common"))
	if profile.copies(card_id) < cards_needed(rarity, level):
		return "Need more cards"
	if profile.gold < gold_needed(rarity, level):
		return "Need more gold"
	return ""


static func can_upgrade(registry: CardRegistry, profile: PlayerProfile, card_id: String) -> bool:
	return upgrade_block(registry, profile, card_id).is_empty()


## Spends the copies and gold and raises the level. False if it can't.
static func upgrade(registry: CardRegistry, profile: PlayerProfile, card_id: String) -> bool:
	if not can_upgrade(registry, profile, card_id):
		return false
	var level := profile.level(card_id)
	var rarity := str(registry.get_card(card_id).get("rarity", "Common"))
	profile.cards[card_id] = profile.copies(card_id) - cards_needed(rarity, level)
	profile.levels[card_id] = level + 1
	profile.xp += XP_PER_LEVEL * (level + 1)  # [Custom addition] account XP
	profile.spend_gold(gold_needed(rarity, level))  # emits changed
	return true


## Average level of the cards in the deck (the Deck tab badge).
static func average_level(profile: PlayerProfile, deck: PackedStringArray) -> float:
	if deck.is_empty():
		return 0.0
	var total := 0
	for card_id in deck:
		total += profile.level(card_id)
	return float(total) / deck.size()
