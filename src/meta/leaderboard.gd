class_name Leaderboard
extends RefCounted
## Global and faction leaderboards ranked by trophies.
##
## [Mock data] There is no backend yet, so the other players are generated
## from a fixed seed (original made-up names). The player is placed among them
## by their real trophy count. Replace `entries()` with a server call later.

const MOCK_PLAYERS := 80
const MOCK_SEED := 20261215
const PLAYER_NAME := "You"
const NAME_START: Array[String] = ["Ash", "Bram", "Cind", "Dusk", "Ember", "Fen", "Gale", "Hollo", "Iri", "Jun",
	"Kest", "Lumen", "Morr", "Nyx", "Oak", "Pyre", "Quill", "Rook", "Sable", "Thistle", "Umber", "Vale", "Wren", "Yarrow"]
const NAME_END: Array[String] = ["wick", "fall", "mere", "thorn", "gale", "crest", "veil", "forge", "bloom", "shade",
	"spark", "ward", "song", "hollow", "ridge", "glint"]
## Mock clans the generated players belong to.
const CLANS: Array[String] = ["Lanternwatch", "Cogwright Union", "Mossbound", "Vesper Choir", "Dawnkeepers", "Rift Runners"]

var registry: CardRegistry
var profile: PlayerProfile
var _mock: Array[Dictionary] = []


func _init(card_registry: CardRegistry, player: PlayerProfile) -> void:
	registry = card_registry
	profile = player
	_mock = _generate()


## The faction most represented in the player's deck (ties: deck order).
func player_faction() -> String:
	var counts := {}
	var best := ""
	for card_id in profile.deck:
		var faction := str(registry.get_card(card_id).get("faction", ""))
		counts[faction] = int(counts.get(faction, 0)) + 1
		if best.is_empty() or int(counts[faction]) > int(counts[best]):
			best = faction
	return best


## Ranked rows for "" (global) or one faction:
## {"rank", "name", "faction", "clan", "trophies", "is_player"}.
func entries(faction: String = "") -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row in _mock:
		if faction.is_empty() or row["faction"] == faction:
			rows.append(row.duplicate())
	var mine := player_faction()
	if faction.is_empty() or faction == mine:
		rows.append({"name": PLAYER_NAME, "faction": mine, "clan": "", "trophies": profile.trophies, "is_player": true})
	# Ties rank the player first, so a new player isn't buried.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["trophies"]) == int(b["trophies"]):
			return bool(a["is_player"]) and not bool(b["is_player"])
		return int(a["trophies"]) > int(b["trophies"]))
	for i in rows.size():
		rows[i]["rank"] = i + 1
	return rows


## The player's row in a board, or {} if the player isn't on it.
func player_row(faction: String = "") -> Dictionary:
	for row in entries(faction):
		if row["is_player"]:
			return row
	return {}


## Total trophies per faction across the board (for the faction standings).
func faction_totals() -> Dictionary:
	var totals := {}
	for faction in registry.factions:
		totals[faction] = 0
	for row in entries():
		totals[row["faction"]] = int(totals.get(row["faction"], 0)) + int(row["trophies"])
	return totals


func _generate() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = MOCK_SEED
	var rows: Array[Dictionary] = []
	var used := {}
	for i in MOCK_PLAYERS:
		var player_name := ""
		while player_name.is_empty() or used.has(player_name):
			player_name = NAME_START[rng.randi_range(0, NAME_START.size() - 1)] + NAME_END[rng.randi_range(0, NAME_END.size() - 1)]
			if rng.randf() < 0.35:
				player_name += str(rng.randi_range(2, 99))
		used[player_name] = true
		# A long tail: a few players near the top of the road, most lower.
		var trophies := roundi(3400.0 * pow(rng.randf(), 1.8))
		rows.append({"name": player_name, "faction": registry.factions[rng.randi_range(0, registry.factions.size() - 1)],
			"clan": CLANS[rng.randi_range(0, CLANS.size() - 1)], "trophies": trophies, "is_player": false})
	return rows
