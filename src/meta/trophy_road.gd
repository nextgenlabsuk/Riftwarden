class_name TrophyRoad
extends RefCounted
## The Trophy Road: reward milestones from data/progression/trophy_road.json
## plus a stage-unlock node for every stage in PlayerProfile.ARENAS (the stage
## list is owned by the world data, not by this file). Milestones are claimed
## once when the player's trophies reach them; stage nodes unlock on their own.
## [Custom addition] Milestone thresholds and rewards are placeholders.

const DEFAULT_PATH := "res://data/progression/trophy_road.json"

var registry: CardRegistry
var profile: PlayerProfile
var chests: ChestSystem
## Milestones in trophy order: {"id", "trophies", "reward": {...}}
var milestones: Array[Dictionary] = []


func _init(card_registry: CardRegistry, player: PlayerProfile, path: String = DEFAULT_PATH) -> void:
	registry = card_registry
	profile = player
	chests = ChestSystem.new(registry, profile)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
		for entry: Variant in (json.data as Dictionary).get("milestones", []) as Array:
			if entry is Dictionary:
				milestones.append(entry as Dictionary)
	milestones.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["trophies"]) < int(b["trophies"]))


## Stage nodes: {"id", "name", "trophies"} from PlayerProfile.ARENAS.
static func stages() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in PlayerProfile.ARENAS.size():
		var arena: Dictionary = PlayerProfile.ARENAS[i]
		var stage_name := str(arena.get("name", "Stage %d" % (i + 1)))
		result.append({"id": str(arena.get("id", stage_name.to_snake_case())), "name": stage_name,
			"trophies": int(arena.get("trophies", arena.get("trophy_min", 0)))})
	return result


## Every node on the road in trophy order: stage nodes ("kind": "stage") and
## reward milestones ("kind": "reward"). Stage nodes come first on a tie.
func nodes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for stage in stages():
		result.append({"kind": "stage", "id": stage["id"], "name": stage["name"], "trophies": stage["trophies"]})
	for milestone in milestones:
		result.append({"kind": "reward", "id": milestone["id"], "trophies": int(milestone["trophies"]), "reward": milestone["reward"]})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["trophies"]) == int(b["trophies"]):
			return a["kind"] == "stage" and b["kind"] != "stage"
		return int(a["trophies"]) < int(b["trophies"]))
	return result


## Highest trophy count on the road.
func top_trophies() -> int:
	var top := 0
	for node in nodes():
		top = maxi(top, int(node["trophies"]))
	return top


func milestone(milestone_id: String) -> Dictionary:
	for entry in milestones:
		if entry["id"] == milestone_id:
			return entry
	return {}


func is_reached(milestone_id: String) -> bool:
	var entry := milestone(milestone_id)
	return not entry.is_empty() and profile.trophies >= int(entry["trophies"])


func is_claimed(milestone_id: String) -> bool:
	return profile.road_claimed.has(milestone_id)


func can_claim(milestone_id: String) -> bool:
	return is_reached(milestone_id) and not is_claimed(milestone_id) and _has_room(milestone(milestone_id))


## Number of milestones reached and not yet claimed.
func claimable_count() -> int:
	var count := 0
	for entry in milestones:
		if is_reached(str(entry["id"])) and not is_claimed(str(entry["id"])):
			count += 1
	return count


## Gives the milestone's reward. Chest rewards need a free chest slot.
func claim(milestone_id: String) -> bool:
	if not can_claim(milestone_id):
		return false
	var reward: Dictionary = milestone(milestone_id)["reward"]
	profile.road_claimed.append(milestone_id)
	match str(reward.get("kind", "")):
		"gold":
			profile.add_currency(int(reward["amount"]), 0)
		"gems":
			profile.add_currency(0, int(reward["amount"]))
		"card":
			profile.add_card(str(reward["card"]), int(reward.get("copies", 1)))
		"chest":
			profile.grant_chest(str(reward["chest"]))
	profile.changed.emit()
	return true


## Short reward text such as "250 gold" or "Gold Chest".
func reward_text(reward: Dictionary) -> String:
	match str(reward.get("kind", "")):
		"gold":
			return "%d gold" % int(reward["amount"])
		"gems":
			return "%d gems" % int(reward["amount"])
		"card":
			var card_name := str(registry.get_card(str(reward["card"])).get("name", reward["card"]))
			var count := int(reward.get("copies", 1))
			return card_name if count <= 1 else "%s ×%d" % [card_name, count]
		"chest":
			return ChestSystem.chest_name(str(reward["chest"]))
	return ""


func _has_room(entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var reward: Dictionary = entry["reward"]
	return reward.get("kind", "") != "chest" or profile.chests.size() < PlayerProfile.CHEST_SLOTS
