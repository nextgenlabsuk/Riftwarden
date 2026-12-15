class_name ShopCatalog
extends RefCounted
## The shop: four daily card deals (gold), four faction chests (gems) and
## currency exchanges. Everything is paid with in-game currency only; there
## are no real-money purchases (project rule: no payments early on).
## [Custom addition] Prices, chest odds and the exchanges are placeholders.

const DEAL_COUNT := 4
const DEAL_PRICE: Dictionary = {"Common": 100, "Rare": 300, "Epic": 900, "Legendary": 2500}
const CHESTS: Array[Dictionary] = [
	{"id": "gear_crate", "name": "Gear Crate", "faction": "Iron & Gear", "gems": 60, "cards": 3},
	{"id": "wilds_pod", "name": "Wilds Pod", "faction": "Verdant Wilds", "gems": 60, "cards": 3},
	{"id": "choir_reliquary", "name": "Choir Reliquary", "faction": "Abyssal Choir", "gems": 60, "cards": 3},
	{"id": "sunforged_vault", "name": "Sunforged Vault", "faction": "Sunforged", "gems": 60, "cards": 3},
]
## Chance weights for each rarity in a chest.
const CHEST_ODDS: Dictionary = {"Common": 60, "Rare": 28, "Epic": 10, "Legendary": 2}
const PACKS: Array[Dictionary] = [
	{"id": "gold_small", "name": "Pouch of Gold", "gems": 20, "gold": 250},
	{"id": "gold_medium", "name": "Chest of Gold", "gems": 90, "gold": 1250},
	{"id": "gold_large", "name": "Vault of Gold", "gems": 400, "gold": 6000},
]

var registry: CardRegistry
var profile: PlayerProfile


func _init(card_registry: CardRegistry, player: PlayerProfile) -> void:
	registry = card_registry
	profile = player


## Today's four deals, the same for the whole day: picked with a seed made
## from the date. One card per faction.
func daily_deals(unix_time: float = Time.get_unix_time_from_system()) -> Array[Dictionary]:
	var day := QuestBoard.day_key(unix_time)
	if profile.deals_day != day:
		profile.deals_day = day
		profile.deals_bought.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day)
	var deals: Array[Dictionary] = []
	for faction in registry.factions:
		var ids := registry.ids_by_faction(faction)
		var card_id := ids[rng.randi_range(0, ids.size() - 1)]
		var rarity := str(registry.get_card(card_id)["rarity"])
		deals.append({"card_id": card_id, "price": int(DEAL_PRICE.get(rarity, 500)),
			"bought": profile.deals_bought.has(card_id)})
	return deals


func buy_deal(deal: Dictionary) -> bool:
	var card_id := str(deal["card_id"])
	if profile.deals_bought.has(card_id) or not profile.spend_gold(int(deal["price"])):
		return false
	profile.deals_bought.append(card_id)
	profile.add_card(card_id)
	return true


## Opens a chest: spends gems and returns the card ids won (empty on failure).
func open_chest(chest_id: String, rng: RandomNumberGenerator = null) -> PackedStringArray:
	var chest := _chest(chest_id)
	if chest.is_empty() or not profile.spend_gems(int(chest["gems"])):
		return PackedStringArray()
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var ids := registry.ids_by_faction(str(chest["faction"]))
	var won := PackedStringArray()
	for i in int(chest["cards"]):
		var rarity := _roll_rarity(rng)
		var pool := PackedStringArray()
		for card_id in ids:
			if registry.get_card(card_id)["rarity"] == rarity:
				pool.append(card_id)
		if pool.is_empty():
			pool = ids
		var card_id := pool[rng.randi_range(0, pool.size() - 1)]
		profile.add_card(card_id)
		won.append(card_id)
	return won


func buy_pack(pack_id: String) -> bool:
	for pack in PACKS:
		if pack["id"] == pack_id:
			if not profile.spend_gems(int(pack["gems"])):
				return false
			profile.add_currency(int(pack["gold"]), 0)
			return true
	return false


func _roll_rarity(rng: RandomNumberGenerator) -> String:
	var total := 0
	for rarity: Variant in CHEST_ODDS.keys():
		total += int(CHEST_ODDS[rarity])
	var roll := rng.randi_range(1, total)
	for rarity: Variant in CHEST_ODDS.keys():
		roll -= int(CHEST_ODDS[rarity])
		if roll <= 0:
			return str(rarity)
	return "Common"


func _chest(chest_id: String) -> Dictionary:
	for chest in CHESTS:
		if chest["id"] == chest_id:
			return chest
	return {}
