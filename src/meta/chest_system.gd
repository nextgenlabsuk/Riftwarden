class_name ChestSystem
extends RefCounted
## Chests: Bronze, Gold and one Faction Chest per faction. A chest is either
## bought in the shop (opens at once, paid in gems) or earned (battle wins,
## Trophy Road) into one of 4 chest slots, where it unlocks on a timer. Only
## one slot unlocks at a time; gems can skip the rest of a timer.
##
## [Custom addition] Timers, card counts, gold ranges, odds and gem prices
## are placeholders to tune. Everything is in-game currency only.

const BRONZE := "bronze"
const GOLD := "gold"
## Faction chest ids: "faction_" + a slug of the faction name.
const FACTION_PREFIX := "faction_"

## type -> definition. "faction" is "" for chests that draw from every card.
const TYPES: Dictionary = {
	"bronze": {"name": "Bronze Chest", "faction": "", "unlock_sec": 900, "gems": 30,
		"stacks": 2, "cards": 6, "gold": [40, 90], "odds": {"Common": 75, "Rare": 22, "Epic": 3, "Legendary": 0}},
	"gold": {"name": "Gold Chest", "faction": "", "unlock_sec": 10800, "gems": 120,
		"stacks": 4, "cards": 18, "gold": [180, 320], "odds": {"Common": 55, "Rare": 30, "Epic": 12, "Legendary": 3}},
	"faction_iron_gear": {"name": "Iron & Gear Chest", "faction": "Iron & Gear", "unlock_sec": 28800, "gems": 80,
		"stacks": 3, "cards": 12, "gold": [100, 200], "odds": {"Common": 50, "Rare": 30, "Epic": 15, "Legendary": 5}},
	"faction_verdant_wilds": {"name": "Verdant Wilds Chest", "faction": "Verdant Wilds", "unlock_sec": 28800, "gems": 80,
		"stacks": 3, "cards": 12, "gold": [100, 200], "odds": {"Common": 50, "Rare": 30, "Epic": 15, "Legendary": 5}},
	"faction_abyssal_choir": {"name": "Abyssal Choir Chest", "faction": "Abyssal Choir", "unlock_sec": 28800, "gems": 80,
		"stacks": 3, "cards": 12, "gold": [100, 200], "odds": {"Common": 50, "Rare": 30, "Epic": 15, "Legendary": 5}},
	"faction_sunforged": {"name": "Sunforged Chest", "faction": "Sunforged", "unlock_sec": 28800, "gems": 80,
		"stacks": 3, "cards": 12, "gold": [100, 200], "odds": {"Common": 50, "Rare": 30, "Epic": 15, "Legendary": 5}},
}
## Share of a stack's copies by rarity (rarer cards come in smaller stacks).
const STACK_FACTOR: Dictionary = {"Common": 1.0, "Rare": 0.5, "Epic": 0.2, "Legendary": 0.08}
## Gems to skip one started or waiting chest: 1 per 10 minutes left.
const SKIP_SECONDS_PER_GEM := 600

var registry: CardRegistry
var profile: PlayerProfile


func _init(card_registry: CardRegistry, player: PlayerProfile) -> void:
	registry = card_registry
	profile = player


static func shop_types() -> PackedStringArray:
	return PackedStringArray(TYPES.keys())


static func faction_type(faction: String) -> String:
	for type: Variant in TYPES.keys():
		if TYPES[type]["faction"] == faction:
			return str(type)
	return ""


static func chest_name(type: String) -> String:
	return str(TYPES.get(type, {}).get("name", "Chest"))


static func faction_of(type: String) -> String:
	return str(TYPES.get(type, {}).get("faction", ""))


# --- Rewards ------------------------------------------------------------------

## Rolls a chest's contents without giving them:
## {"gold": int, "cards": Array of {"card_id", "copies"}}.
func roll(type: String, rng: RandomNumberGenerator) -> Dictionary:
	var chest: Dictionary = TYPES.get(type, TYPES[BRONZE])
	var faction := str(chest["faction"])
	var pool := registry.all_ids() if faction.is_empty() else registry.ids_by_faction(faction)
	var gold_range: Array = chest["gold"]
	var result := {"gold": rng.randi_range(int(gold_range[0]), int(gold_range[1])), "cards": []}
	var stacks := int(chest["stacks"])
	var per_stack := float(chest["cards"]) / stacks
	var picked := {}
	for i in stacks:
		var rarity := _roll_rarity(chest["odds"] as Dictionary, rng)
		var choices := PackedStringArray()
		for card_id in pool:
			if registry.get_card(card_id)["rarity"] == rarity and not picked.has(card_id):
				choices.append(card_id)
		if choices.is_empty():
			for card_id in pool:
				if not picked.has(card_id):
					choices.append(card_id)
		if choices.is_empty():
			break
		var card_id := choices[rng.randi_range(0, choices.size() - 1)]
		picked[card_id] = true
		var card_rarity := str(registry.get_card(card_id)["rarity"])
		var count := maxi(1, roundi(per_stack * float(STACK_FACTOR.get(card_rarity, 1.0))))
		(result["cards"] as Array).append({"card_id": card_id, "copies": count})
	return result


## Gives rolled contents to the profile.
func give(contents: Dictionary) -> void:
	for entry: Dictionary in contents["cards"] as Array:
		profile.add_card(str(entry["card_id"]), int(entry["copies"]))
	profile.add_currency(int(contents["gold"]), 0)


## Shop purchase: spends gems and opens the chest at once. Returns the
## contents, or {} when the player can't pay.
func buy_and_open(type: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if not TYPES.has(type) or not profile.spend_gems(int(TYPES[type]["gems"])):
		return {}
	var contents := roll(type, _rng(rng))
	give(contents)
	return contents


# --- Slots ---------------------------------------------------------------------

func slot_type(slot: int) -> String:
	return str(profile.chests[slot]["type"]) if slot >= 0 and slot < profile.chests.size() else ""


func is_unlocking(slot: int, now: float) -> bool:
	var unlock_at := _unlock_at(slot)
	return unlock_at > 0.0 and now < unlock_at


func is_ready(slot: int, now: float) -> bool:
	var unlock_at := _unlock_at(slot)
	return unlock_at > 0.0 and now >= unlock_at


## True while any slot's timer is running.
func any_unlocking(now: float) -> bool:
	for slot in profile.chests.size():
		if is_unlocking(slot, now):
			return true
	return false


## Seconds left on the slot: the full timer if not started.
func seconds_left(slot: int, now: float) -> int:
	if slot < 0 or slot >= profile.chests.size():
		return 0
	var unlock_at := _unlock_at(slot)
	if unlock_at <= 0.0:
		return int(TYPES.get(slot_type(slot), TYPES[BRONZE])["unlock_sec"])
	return maxi(ceili(unlock_at - now), 0)


func skip_cost(slot: int, now: float) -> int:
	var left := seconds_left(slot, now)
	return 0 if left <= 0 else ceili(float(left) / SKIP_SECONDS_PER_GEM)


## Starts a slot's timer. Only one slot unlocks at a time.
func start_unlock(slot: int, now: float) -> bool:
	if slot < 0 or slot >= profile.chests.size() or _unlock_at(slot) > 0.0 or any_unlocking(now):
		return false
	profile.chests[slot]["unlock_at"] = now + float(TYPES.get(slot_type(slot), TYPES[BRONZE])["unlock_sec"])
	profile.changed.emit()
	return true


## Opens a ready chest, or pays gems to open it early. Returns the contents,
## or {} when it is not ready and `skip` is false or the gems are short.
func open_slot(slot: int, now: float, skip: bool = false, rng: RandomNumberGenerator = null) -> Dictionary:
	if slot < 0 or slot >= profile.chests.size():
		return {}
	if not is_ready(slot, now):
		if not skip or not profile.spend_gems(skip_cost(slot, now)):
			return {}
	var type := slot_type(slot)
	profile.chests.remove_at(slot)
	var contents := roll(type, _rng(rng))
	give(contents)
	return contents


func _unlock_at(slot: int) -> float:
	return float(profile.chests[slot].get("unlock_at", 0.0)) if slot >= 0 and slot < profile.chests.size() else 0.0


static func _rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var fresh := RandomNumberGenerator.new()
	fresh.randomize()
	return fresh


static func _roll_rarity(odds: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	for rarity: Variant in odds.keys():
		total += int(odds[rarity])
	var roll_value := rng.randi_range(1, maxi(total, 1))
	for rarity: Variant in odds.keys():
		roll_value -= int(odds[rarity])
		if roll_value <= 0:
			return str(rarity)
	return "Common"
