class_name CardRegistry
extends RefCounted
## Loads the faction unit cards from JSON, validates every card and indexes
## them by id, faction, rarity and role.
##
## Cards stay as plain Dictionaries (the JSON shape) so designers can tune the
## file without touching code. Validation runs once at load time; a card that
## fails is left out and its problems are listed in `errors`.

const DEFAULT_PATH := "res://data/cards/character_cards.json"

## Every trigger the ability dispatcher understands. A card whose ability or
## merge bonus names anything else is rejected.
const ABILITY_TRIGGERS: Array[String] = [
	"on_interval", "on_attack_count", "on_hit", "on_cooldown", "on_stack_full",
	"on_target_mark", "on_merge", "on_board_event", "continuous_channel",
	"passive_aura_and_interval",
]
const MERGE_BONUS_TRIGGERS: Array[String] = [
	"on_merge", "on_marked_kill", "on_shield_break", "on_ward_break",
]
const TARGET_PRIORITIES: Array[String] = ["first", "closest", "strongest"]
## Each timed trigger needs its own timing field.
const TRIGGER_FIELDS: Dictionary = {
	"on_interval": "interval_sec",
	"passive_aura_and_interval": "interval_sec",
	"on_cooldown": "cooldown_sec",
	"on_attack_count": "attack_threshold",
	"on_stack_full": "stacks_required",
	"on_board_event": "event",
}

var schema_version: String = ""
var factions: PackedStringArray = []
var rarities: PackedStringArray = []
## Problems found while loading, one line each. Empty when everything loaded.
var errors: PackedStringArray = []

var _cards: Dictionary = {}  # id -> card Dictionary
var _order: PackedStringArray = []  # ids in file order
var _by_faction: Dictionary = {}  # faction -> PackedStringArray of ids
var _by_rarity: Dictionary = {}
var _by_role: Dictionary = {}


## Loads the bundled card file. Returns a registry even on failure; check
## `errors` or `is_valid()`.
static func load_default() -> CardRegistry:
	var registry := CardRegistry.new()
	registry.load_file(DEFAULT_PATH)
	return registry


func load_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	return load_json_text(file.get_as_text())


func load_json_text(text: String) -> bool:
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("JSON parse error on line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return false
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("The card file must be a JSON object.")
		return false
	return load_data(json.data as Dictionary)


## Validates and indexes already-parsed card data.
func load_data(data: Dictionary) -> bool:
	_clear()
	schema_version = str(data.get("schema_version", ""))
	factions = _string_list(data.get("factions", []))
	rarities = _string_list(data.get("rarities", []))
	if factions.is_empty():
		errors.append("The file lists no factions.")
	if rarities.is_empty():
		errors.append("The file lists no rarities.")
	var cards: Variant = data.get("cards", [])
	if typeof(cards) != TYPE_ARRAY:
		errors.append("'cards' must be an array.")
		return false
	for entry: Variant in cards as Array:
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("A card entry is not an object.")
			continue
		var card := entry as Dictionary
		var problems := validate_card(card)
		if not problems.is_empty():
			errors.append("%s: %s" % [str(card.get("id", "<no id>")), "; ".join(problems)])
			continue
		_index(card)
	return is_valid()


func is_valid() -> bool:
	return errors.is_empty() and not _cards.is_empty()


func size() -> int:
	return _cards.size()


func has_card(card_id: String) -> bool:
	return _cards.has(card_id)


## The card's JSON data, or an empty Dictionary when the id is unknown.
## Callers must treat it as read-only: units share it.
func get_card(card_id: String) -> Dictionary:
	return _cards.get(card_id, {}) as Dictionary


## All card ids in file order.
func all_ids() -> PackedStringArray:
	return _order.duplicate()


func ids_by_faction(faction: String) -> PackedStringArray:
	return (_by_faction.get(faction, PackedStringArray()) as PackedStringArray).duplicate()


func ids_by_rarity(rarity: String) -> PackedStringArray:
	return (_by_rarity.get(rarity, PackedStringArray()) as PackedStringArray).duplicate()


func ids_by_role(role: String) -> PackedStringArray:
	return (_by_role.get(role, PackedStringArray()) as PackedStringArray).duplicate()


func roles() -> PackedStringArray:
	var keys := PackedStringArray()
	for role: Variant in _by_role.keys():
		keys.append(str(role))
	keys.sort()
	return keys


## Returns the problems with one card; empty means it is valid.
func validate_card(card: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var card_id := str(card.get("id", ""))
	if card_id.is_empty():
		problems.append("missing id")
	elif _cards.has(card_id):
		problems.append("duplicate id")
	if str(card.get("name", "")).is_empty():
		problems.append("missing name")
	if not factions.has(str(card.get("faction", ""))):
		problems.append("unknown faction '%s'" % str(card.get("faction", "")))
	if not rarities.has(str(card.get("rarity", ""))):
		problems.append("unknown rarity '%s'" % str(card.get("rarity", "")))
	if str(card.get("role", "")).is_empty():
		problems.append("missing role")

	var stats := _dict(card, "base_stats")
	for key: String in ["attack_damage", "attack_speed"]:
		if _number(stats, key) <= 0.0:
			problems.append("base_stats.%s must be above 0" % key)
	var crit := _number(stats, "crit_chance")
	if crit < 0.0 or crit > 1.0:
		problems.append("base_stats.crit_chance must be between 0 and 1")
	if _number(stats, "crit_damage") < 1.0:
		problems.append("base_stats.crit_damage must be at least 1")
	if not TARGET_PRIORITIES.has(str(stats.get("target_priority", ""))):
		problems.append("unknown target_priority '%s'" % str(stats.get("target_priority", "")))

	var scaling := _dict(card, "merge_scaling")
	for key: String in ["damage_per_rank", "speed_per_rank"]:
		if _number(scaling, key) < 1.0:
			problems.append("merge_scaling.%s must be at least 1" % key)

	var ability := _dict(card, "ability")
	var trigger := str(ability.get("trigger", ""))
	if str(ability.get("name", "")).is_empty():
		problems.append("ability has no name")
	if not ABILITY_TRIGGERS.has(trigger):
		problems.append("unsupported ability trigger '%s'" % trigger)
	elif TRIGGER_FIELDS.has(trigger) and not ability.has(str(TRIGGER_FIELDS[trigger])):
		problems.append("trigger '%s' needs '%s'" % [trigger, str(TRIGGER_FIELDS[trigger])])
	if typeof(ability.get("params")) != TYPE_DICTIONARY:
		problems.append("ability.params must be an object")
	var bonus := _dict(ability, "merge_bonus")
	if not MERGE_BONUS_TRIGGERS.has(str(bonus.get("trigger", ""))):
		problems.append("unsupported merge_bonus trigger '%s'" % str(bonus.get("trigger", "")))
	return problems


func _index(card: Dictionary) -> void:
	var card_id := str(card["id"])
	_cards[card_id] = card
	_order.append(card_id)
	_add_to(_by_faction, str(card["faction"]), card_id)
	_add_to(_by_rarity, str(card["rarity"]), card_id)
	_add_to(_by_role, str(card["role"]), card_id)


func _add_to(index: Dictionary, key: String, card_id: String) -> void:
	var ids: PackedStringArray = index.get(key, PackedStringArray())
	ids.append(card_id)
	index[key] = ids


func _clear() -> void:
	errors.clear()
	_cards.clear()
	_order.clear()
	_by_faction.clear()
	_by_rarity.clear()
	_by_role.clear()


static func _dict(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key)
	return value as Dictionary if typeof(value) == TYPE_DICTIONARY else {}


static func _number(source: Dictionary, key: String) -> float:
	var value: Variant = source.get(key)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return -1.0


static func _string_list(value: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if typeof(value) == TYPE_ARRAY:
		for item: Variant in value as Array:
			out.append(str(item))
	return out
