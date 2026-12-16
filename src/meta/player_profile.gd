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
## Luke's Active Squad (16 Dec 2026): Pip, Bellows Brute, Bramble Hound,
## Sporeling and Hex Scribe, in that slot order (the Home courtyard's V).
const STARTER_DECK: Array[String] = ["ig_tinkerer_pip", "ig_bellows_brute", "vw_bramble_hound", "vw_sporeling", "ac_hex_scribe"]
## World stages as arenas: {"id", "name", "trophies"} (trophies = trophy_min),
## built from data/world/world.json so the stage list lives in one place.
static var ARENAS: Array[Dictionary] = _arenas_from_world()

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
## Highest stage index ever reached. Stages stay unlocked after a trophy
## drop, and each stage's unlock_reward is paid once.
var highest_stage: int = 0
var quests_claimed: PackedStringArray = []
## Day and week keys the quest progress belongs to; a new key resets it.
var quest_day: String = ""
var quest_week: String = ""
## Daily deals bought today: deal slot keys ("0" to "3").
var deals_bought: PackedStringArray = []
var deals_day: String = ""
var sound_on: bool = true
var reduce_motion: bool = false
## [Custom addition] Player name, account XP and the settings added with the
## menu redesign. XP comes from battles and card upgrades (see add_xp).
var player_name: String = "Warden"
var xp: int = 0
## Sound effect volume, 0..1 (the master bus).
var sfx_volume: float = 0.8
var music_on: bool = true
var music_volume: float = 0.5
## Battery saver: lower 3D resolution and no anti-aliasing in battle.
var battery_saver: bool = false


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


## [Custom addition] Account level from total XP. Level N needs
## XP_BASE + XP_STEP * (N - 1) XP to reach N + 1. Levels are shown on the
## player badge; they give no rewards or stat bonuses.
const XP_BASE := 100
const XP_STEP := 50
const XP_WIN := 40
const XP_LOSS := 12


static func xp_to_next(level_value: int) -> int:
	return XP_BASE + XP_STEP * (level_value - 1)


## {"level", "into" (XP into this level), "needed" (XP for the next level)}.
func player_level() -> Dictionary:
	var value := 1
	var left := xp
	while left >= xp_to_next(value):
		left -= xp_to_next(value)
		value += 1
	return {"level": value, "into": left, "needed": xp_to_next(value)}


## Adds account XP; returns true when the player levelled up.
func add_xp(amount: int) -> bool:
	var before := int(player_level()["level"])
	xp += maxi(amount, 0)
	changed.emit()
	return int(player_level()["level"]) > before


## How many cards the player has unlocked.
func owned_count() -> int:
	var count := 0
	for card_id: Variant in levels.keys():
		if int(levels[card_id]) > 0:
			count += 1
	return count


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


static func _arenas_from_world() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for stage in WorldData.load_default().stages:
		out.append({"id": str(stage.get("id", "")), "name": str(stage.get("name", "")),
				"trophies": int(stage.get("trophy_min", 0))})
	return out


## The world stage for the current trophies (see WorldData).
func current_stage() -> Dictionary:
	return WorldData.load_default().stage_for_trophies(trophies)


## Adds (or removes) trophies, floored at 0. When that reaches a stage
## never reached before, pays its unlock_reward and returns those stages.
func add_trophies(amount: int) -> Array[Dictionary]:
	trophies = maxi(trophies + amount, 0)
	var world := WorldData.load_default()
	var reached := world.stage_index_for_trophies(trophies)
	var unlocked: Array[Dictionary] = []
	while highest_stage < reached:
		highest_stage += 1
		var stage := world.stages[highest_stage]
		var reward := stage.get("unlock_reward", {}) as Dictionary
		add_currency(int(reward.get("gold", 0)), int(reward.get("gems", 0)))
		unlocked.append(stage)
	return unlocked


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
		"trophies": trophies, "highest_stage": highest_stage, "gold": gold, "gems": gems, "levels": levels, "cards": cards, "deck": Array(deck),
		"chests": chests, "road_claimed": Array(road_claimed),
		"quest_progress": quest_progress, "quests_claimed": Array(quests_claimed),
		"quest_day": quest_day, "quest_week": quest_week,
		"deals_bought": Array(deals_bought), "deals_day": deals_day,
		"sound_on": sound_on, "reduce_motion": reduce_motion,
		"player_name": player_name, "xp": xp, "sfx_volume": sfx_volume, "battery_saver": battery_saver,
		"music_on": music_on, "music_volume": music_volume,
	}


static func from_dict(data: Dictionary, registry: CardRegistry) -> PlayerProfile:
	var profile := create_new(registry)
	profile.trophies = int(data.get("trophies", profile.trophies))
	profile.highest_stage = int(data.get("highest_stage", 0))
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
	profile.player_name = str(data.get("player_name", profile.player_name)).strip_edges().left(16)
	if profile.player_name.is_empty():
		profile.player_name = "Warden"
	profile.xp = maxi(int(data.get("xp", 0)), 0)
	profile.sfx_volume = clampf(float(data.get("sfx_volume", 0.8)), 0.0, 1.0)
	profile.music_on = bool(data.get("music_on", true))
	profile.music_volume = clampf(float(data.get("music_volume", 0.5)), 0.0, 1.0)
	profile.battery_saver = bool(data.get("battery_saver", false))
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
