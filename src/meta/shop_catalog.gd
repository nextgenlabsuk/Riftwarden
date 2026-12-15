class_name ShopCatalog
extends RefCounted
## The shop: four rotating daily deals (card copies for gold, or gold for
## gems), chests (ChestSystem) and gold exchanges. Everything is paid with
## in-game currency only; there are no real-money purchases (project rule: no
## payments early on).
## [Custom addition] Prices, deal sizes and the exchanges are placeholders.

const DEAL_COUNT := 4
## Card deal by rarity: copies in the bundle and the gold price.
const CARD_DEALS: Dictionary = {
	"Common": {"copies": 10, "price": 200},
	"Rare": {"copies": 5, "price": 450},
	"Epic": {"copies": 2, "price": 1000},
	"Legendary": {"copies": 1, "price": 2500},
}
## Gold deals (one a day, picked by the day's seed).
const GOLD_DEALS: Array[Dictionary] = [
	{"gold": 600, "gems": 30},
	{"gold": 1500, "gems": 70},
	{"gold": 3500, "gems": 150},
]
const PACKS: Array[Dictionary] = [
	{"id": "gold_small", "name": "Pouch of Gold", "gems": 20, "gold": 250},
	{"id": "gold_medium", "name": "Chest of Gold", "gems": 90, "gold": 1250},
	{"id": "gold_large", "name": "Vault of Gold", "gems": 400, "gold": 6000},
]

var registry: CardRegistry
var profile: PlayerProfile
var chests: ChestSystem


func _init(card_registry: CardRegistry, player: PlayerProfile) -> void:
	registry = card_registry
	profile = player
	chests = ChestSystem.new(registry, profile)


## Today's four deals, the same all day: picked with a seed made from the
## date. One slot is a gold deal; the others are card bundles from three
## different factions. Each deal:
##   {"key", "kind": "card"|"gold", "card_id", "copies", "price" (gold),
##    "gold", "gems" (gold deals), "bought"}
func daily_deals(unix_time: float = Time.get_unix_time_from_system()) -> Array[Dictionary]:
	var day := QuestBoard.day_key(unix_time)
	if profile.deals_day != day:
		profile.deals_day = day
		profile.deals_bought.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(day)
	var factions := Array(registry.factions)
	# Shuffle with the day's rng so it stays deterministic.
	for i in range(factions.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = factions[i]
		factions[i] = factions[j]
		factions[j] = swap
	var gold_slot := rng.randi_range(0, DEAL_COUNT - 1)
	var deals: Array[Dictionary] = []
	var faction_index := 0
	for slot in DEAL_COUNT:
		var key := str(slot)
		var deal := {"key": key, "bought": profile.deals_bought.has(key)}
		if slot == gold_slot:
			var gold_deal: Dictionary = GOLD_DEALS[rng.randi_range(0, GOLD_DEALS.size() - 1)]
			deal.merge({"kind": "gold", "gold": int(gold_deal["gold"]), "gems": int(gold_deal["gems"])})
		else:
			var ids := registry.ids_by_faction(str(factions[faction_index % factions.size()]))
			faction_index += 1
			var card_id := ids[rng.randi_range(0, ids.size() - 1)]
			var offer: Dictionary = CARD_DEALS.get(str(registry.get_card(card_id)["rarity"]), CARD_DEALS["Common"])
			deal.merge({"kind": "card", "card_id": card_id, "copies": int(offer["copies"]), "price": int(offer["price"])})
		deals.append(deal)
	return deals


func can_afford(deal: Dictionary) -> bool:
	if deal["kind"] == "gold":
		return profile.gems >= int(deal["gems"])
	return profile.gold >= int(deal["price"])


func buy_deal(deal: Dictionary) -> bool:
	var key := str(deal["key"])
	if profile.deals_bought.has(key):
		return false
	if deal["kind"] == "gold":
		if not profile.spend_gems(int(deal["gems"])):
			return false
		profile.deals_bought.append(key)
		profile.add_currency(int(deal["gold"]), 0)
		return true
	if not profile.spend_gold(int(deal["price"])):
		return false
	profile.deals_bought.append(key)
	profile.add_card(str(deal["card_id"]), int(deal["copies"]))
	return true


## Buys a chest and opens it at once. Returns its contents, or {} when the
## player can't pay.
func buy_chest(chest_type: String, rng: RandomNumberGenerator = null) -> Dictionary:
	return chests.buy_and_open(chest_type, rng)


func buy_pack(pack_id: String) -> bool:
	for pack in PACKS:
		if pack["id"] == pack_id:
			if not profile.spend_gems(int(pack["gems"])):
				return false
			profile.add_currency(int(pack["gold"]), 0)
			return true
	return false
