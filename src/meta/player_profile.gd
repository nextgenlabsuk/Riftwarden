class_name PlayerProfile
extends RefCounted
## The player's meta progress: currencies, trophies, owned cards, the active
## 5-card deck, quest progress and shop state. Saved as JSON in user://.
##
## [Custom addition] Starting values, the starter collection and arenas are
## not in the card JSON or the project rules; they are placeholders to tune.

signal changed

const SAVE_PATH := "user://profile.json"
const DECK_SIZE := 5
const STARTER_DECK: Array[String] = ["ig_tinkerer_pip", "vw_sporeling", "ac_bellringer", "sf_censer_bearer", "sf_dawn_lancer"]
## Arena name and the trophies needed to enter it. [Custom addition]
const ARENAS: Array[Dictionary] = [
	{"name": "Shattered Crossing", "trophies": 0},
	{"name": "Emberfall Ridge", "trophies": 400},
	{"name": "Sunken Choirhall", "trophies": 1000},
	{"name": "Gearspire Foundry", "trophies": 1800},
	{"name": "Dawnwatch Summit", "trophies": 3000},
]

var trophies: int = 0
var gold: int = 1000
var gems: int = 120
## card id -> collection level (CardProgression). 0 means locked.
var levels: Dictionary = {}
## card id -> spare duplicate copies, spent on level ups.
var cards: Dictionary = {}
## Chests waiting in the 4 chest slots: {"type", "unlock_at"} where unlock_at
## is 0 until the player starts the timer, then the unix time it is ready.
var chests: Array[Dictionary] = []
## Trophy Road milestone ids already claimed.
var road_claimed: PackedStringArray = []
var deck: PackedStringArray = PackedStringArray(STARTER_DECK)
## quest id -> progress
var quest_progress: Dictionary = {}
var quests_claimed: PackedStringArray = []
## Day and week keys the quest progress belongs to; a new key resets it.
var quest_day: String = ""
var quest_week: String = ""
## Daily deals bought today: deal slot keys ("0" to "3").
var deals_bought: PackedStringArray = []
var deals_day: String = ""
var sound_on: bool = true
var reduce_motion: bool = false


const CHEST_SLOTS := 4


## A fresh profile with every Common and Rare unlocked at level 1.
static func create_new(registry: CardRegistry) -> PlayerProfile:
	var profile := PlayerProfile.new()
	for card_id in registry.all_ids():
		var rarity := str(registry.get_card(card_id).get("rarity", ""))
		profile.levels[card_id] = 1 if rarity == "Common" or rarity == "Rare" else 0
		profile.cards[card_id] = 0
	for card_id in STARTER_DECK:
		profile.levels[card_id] = maxi(int(profile.levels.get(card_id, 0)), 1)
	return profile


func owns(card_id: String) -> bool:
	return level(card_id) > 0


## Collection level, 0 when locked.
func level(card_id: String) -> int:
	return int(levels.get(card_id, 0))


## Spare copies held towards the next level up.
func copies(card_id: String) -> int:
	return int(cards.get(card_id, 0))


## Adds copies of a card. The first copy of a locked card unlocks it at
## level 1; the rest become spare copies for level ups.
func add_card(card_id: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	if not owns(card_id):
		levels[card_id] = 1
		amount -= 1
	cards[card_id] = copies(card_id) + amount
	changed.emit()


## Card id -> level for each card in `deck_ids` (passed into the battle).
func card_levels_for(deck_ids: PackedStringArray) -> Dictionary:
	var result := {}
	for card_id in deck_ids:
		result[card_id] = maxi(level(card_id), 1)
	return result


## Puts a chest of `chest_type` into a free slot. Returns the type, or "" when
## all slots are full.
func grant_chest(chest_type: String) -> String:
	if chests.size() >= CHEST_SLOTS:
		return ""
	chests.append({"type": chest_type, "unlock_at": 0.0})
	changed.emit()
	return chest_type


func spend_gold(amount: int) -> bool:
	if amount > gold:
		return false
	gold -= amount
	changed.emit()
	return true


func spend_gems(amount: int) -> bool:
	if amount > gems:
		return false
	gems -= amount
	changed.emit()
	return true


func add_currency(gold_amount: int, gem_amount: int) -> void:
	gold += gold_amount
	gems += gem_amount
	changed.emit()


## Puts card_id into deck slot `slot`. If the card is already in the deck the
## two slots swap. Locked cards can't be used.
func set_deck_slot(slot: int, card_id: String) -> bool:
	if slot < 0 or slot >= DECK_SIZE or not owns(card_id):
		return false
	var existing := deck.find(card_id)
	if existing >= 0:
		deck[existing] = deck[slot]
	deck[slot] = card_id
	changed.emit()
	return true


func arena_index() -> int:
	var index := 0
	for i in ARENAS.size():
		if trophies >= int(ARENAS[i]["trophies"]):
			index = i
	return index


func arena_name() -> String:
	return str(ARENAS[arena_index()]["name"])


## Progress to the next arena from 0 to 1, or 1 in the last arena.
func arena_progress() -> float:
	var index := arena_index()
	if index >= ARENAS.size() - 1:
		return 1.0
	var start := float(ARENAS[index]["trophies"])
	var goal := float(ARENAS[index + 1]["trophies"])
	return clampf((trophies - start) / (goal - start), 0.0, 1.0)


func next_arena_trophies() -> int:
	var index := mini(arena_index() + 1, ARENAS.size() - 1)
	return int(ARENAS[index]["trophies"])


func to_dict() -> Dictionary:
	return {
		"trophies": trophies, "gold": gold, "gems": gems, "levels": levels, "cards": cards, "deck": Array(deck),
		"chests": chests, "road_claimed": Array(road_claimed),
		"quest_progress": quest_progress, "quests_claimed": Array(quests_claimed),
		"quest_day": quest_day, "quest_week": quest_week,
		"deals_bought": Array(deals_bought), "deals_day": deals_day,
		"sound_on": sound_on, "reduce_motion": reduce_motion,
	}


static func from_dict(data: Dictionary, registry: CardRegistry) -> PlayerProfile:
	var profile := create_new(registry)
	profile.trophies = int(data.get("trophies", profile.trophies))
	profile.gold = int(data.get("gold", profile.gold))
	profile.gems = int(data.get("gems", profile.gems))
	var saved_cards: Dictionary = data.get("cards", {})
	var saved_levels: Dictionary = data.get("levels", {})
	if data.has("levels"):
		for card_id: Variant in saved_levels.keys():
			if registry.has_card(str(card_id)):
				profile.levels[str(card_id)] = int(saved_levels[card_id])
		for card_id: Variant in saved_cards.keys():
			if registry.has_card(str(card_id)):
				profile.cards[str(card_id)] = int(saved_cards[card_id])
	else:
		# Saves from before card levels stored total copies; the first copy
		# becomes level 1 and the rest become spare copies.
		for card_id: Variant in saved_cards.keys():
			if registry.has_card(str(card_id)) and int(saved_cards[card_id]) > 0:
				profile.levels[str(card_id)] = 1
				profile.cards[str(card_id)] = int(saved_cards[card_id]) - 1
	var saved_deck := PackedStringArray(data.get("deck", []) as Array)
	if saved_deck.size() == DECK_SIZE:
		var valid := true
		for card_id in saved_deck:
			valid = valid and registry.has_card(card_id)
		if valid:
			profile.deck = saved_deck
	for chest: Variant in data.get("chests", []) as Array:
		if chest is Dictionary and profile.chests.size() < CHEST_SLOTS:
			profile.chests.append({"type": str(chest.get("type", "bronze")), "unlock_at": float(chest.get("unlock_at", 0.0))})
	profile.road_claimed = PackedStringArray(data.get("road_claimed", []) as Array)
	profile.quest_progress = data.get("quest_progress", {})
	profile.quests_claimed = PackedStringArray(data.get("quests_claimed", []) as Array)
	profile.quest_day = str(data.get("quest_day", ""))
	profile.quest_week = str(data.get("quest_week", ""))
	profile.deals_bought = PackedStringArray(data.get("deals_bought", []) as Array)
	profile.deals_day = str(data.get("deals_day", ""))
	profile.sound_on = bool(data.get("sound_on", true))
	profile.reduce_motion = bool(data.get("reduce_motion", false))
	return profile


func save(path: String = SAVE_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return true


static func load_or_create(registry: CardRegistry, path: String = SAVE_PATH) -> PlayerProfile:
	if not FileAccess.file_exists(path):
		return create_new(registry)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return create_new(registry)
	return from_dict(json.data as Dictionary, registry)
