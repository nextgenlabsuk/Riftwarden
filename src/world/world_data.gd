class_name WorldData
extends RefCounted
## Loads and validates data/world/world.json: factions, world stages, the
## enemy roster, bosses, the wave rules and trophy progression.
##
## Everything here is plain data. CardWaveRunner turns it into waves and
## EnemyTraits / BossBehaviors turn it into combat behaviour.

const DEFAULT_PATH := "res://data/world/world.json"
const ENEMY_TIERS: Array[String] = ["minion", "miniboss"]
const ENEMY_KINDS: Array[String] = ["normal", "elite", "saboteur", "miniboss", "boss"]
const ATTACK_STYLES: Array[String] = ["melee", "ranged", "pulse", "slam"]
const BOSS_BEHAVIORS: Array[String] = ["tile_stun", "web_traps", "heal_on_nearby_death", "pierce_absorb_burst"]

var schema_version: String = ""
var game_title: String = ""
var factions: Array[Dictionary] = []
## Stages sorted by trophy_min.
var stages: Array[Dictionary] = []
var waves: Dictionary = {}
var progression: Dictionary = {}
## Problems found while loading. Empty means the data is usable.
var errors: PackedStringArray = []

var _enemies: Dictionary = {}  # id -> enemy Dictionary (minions and minibosses)
var _bosses: Dictionary = {}  # id -> boss Dictionary
var _stage_by_id: Dictionary = {}

static var _default: WorldData


## The shipped world file, loaded once and shared (it is read-only).
static func load_default() -> WorldData:
	if _default == null:
		_default = load_file(DEFAULT_PATH)
	return _default


static func load_file(path: String) -> WorldData:
	var text := FileAccess.get_file_as_string(path)
	var world := WorldData.new()
	if text.is_empty():
		world.errors.append("Could not read %s." % path)
		return world
	world.load_json_text(text)
	return world


func load_json_text(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		errors.append("World file is not a JSON object.")
		return
	load_data(parsed as Dictionary)


func load_data(data: Dictionary) -> void:
	schema_version = str(data.get("schema_version", ""))
	game_title = str(data.get("game_title", ""))
	waves = data.get("waves", {}) as Dictionary
	progression = data.get("progression", {}) as Dictionary
	for faction: Dictionary in data.get("factions", []) as Array:
		factions.append(faction)
	for enemy: Dictionary in data.get("enemies", []) as Array:
		_enemies[str(enemy.get("id", ""))] = enemy
	for boss: Dictionary in data.get("bosses", []) as Array:
		_bosses[str(boss.get("id", ""))] = boss
	for stage: Dictionary in data.get("stages", []) as Array:
		stages.append(stage)
		_stage_by_id[str(stage.get("id", ""))] = stage
	stages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("trophy_min", 0)) < int(b.get("trophy_min", 0)))
	_validate()


func is_valid() -> bool:
	return errors.is_empty()


# --- Lookups -------------------------------------------------------------------

func get_stage(stage_id: String) -> Dictionary:
	return _stage_by_id.get(stage_id, {}) as Dictionary


func get_enemy(enemy_id: String) -> Dictionary:
	return _enemies.get(enemy_id, {}) as Dictionary


func get_boss(boss_id: String) -> Dictionary:
	return _bosses.get(boss_id, {}) as Dictionary


func enemy_ids() -> PackedStringArray:
	return PackedStringArray(_enemies.keys())


func boss_ids() -> PackedStringArray:
	return PackedStringArray(_bosses.keys())


func enemies_of_tier(tier: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _enemies:
		if str((_enemies[id] as Dictionary).get("tier", "")) == tier:
			out.append(id)
	return out


## The world faction for a card's faction name ("Iron & Gear" -> iron_gear).
func faction_for_card_faction(card_faction: String) -> Dictionary:
	for faction in factions:
		if str(faction.get("card_faction", "")) == card_faction:
			return faction
	return {}


# --- Progression ---------------------------------------------------------------

## Index into `stages` of the stage a trophy count plays in.
func stage_index_for_trophies(trophies: int) -> int:
	var index := 0
	for i in stages.size():
		if trophies >= int(stages[i].get("trophy_min", 0)):
			index = i
	return index


func stage_for_trophies(trophies: int) -> Dictionary:
	if stages.is_empty():
		return {}
	return stages[stage_index_for_trophies(trophies)]


## Trophies needed for the next stage, or -1 at the last stage.
func next_stage_threshold(trophies: int) -> int:
	var index := stage_index_for_trophies(trophies)
	if index >= stages.size() - 1:
		return -1
	return int(stages[index + 1].get("trophy_min", 0))


## 0..1 progress from this stage's minimum to the next stage's (1 at the top).
func stage_progress(trophies: int) -> float:
	var index := stage_index_for_trophies(trophies)
	if index >= stages.size() - 1:
		return 1.0
	var start := float(stages[index].get("trophy_min", 0))
	var goal := float(stages[index + 1].get("trophy_min", 0))
	return clampf((trophies - start) / maxf(goal - start, 1.0), 0.0, 1.0)


func win_trophies() -> int:
	return int(progression.get("win_trophies", 30))


func loss_trophies() -> int:
	return int(progression.get("loss_trophies", -10))


## Gold for winning a battle in this stage (stage order starts at 1).
func win_gold(stage: Dictionary) -> int:
	var order := int(stage.get("order", 1))
	return int(progression.get("win_gold_base", 120)) + int(progression.get("win_gold_per_stage", 0)) * (order - 1)


# --- Validation ----------------------------------------------------------------

func _validate() -> void:
	if schema_version.is_empty():
		errors.append("Missing schema_version.")
	if factions.size() != 4:
		errors.append("Expected 4 factions, found %d." % factions.size())
	var faction_ids := PackedStringArray()
	for faction in factions:
		faction_ids.append(str(faction.get("id", "")))
		for key: String in ["id", "card_faction", "realm", "lore"]:
			if str(faction.get(key, "")).is_empty():
				errors.append("Faction is missing %s." % key)
	for id: String in _enemies:
		_validate_enemy(id, _enemies[id] as Dictionary, faction_ids)
	for id: String in _bosses:
		_validate_boss(id, _bosses[id] as Dictionary, faction_ids)
	_validate_stages(faction_ids)
	_validate_waves()


func _validate_enemy(id: String, enemy: Dictionary, faction_ids: PackedStringArray) -> void:
	if not ENEMY_TIERS.has(str(enemy.get("tier", ""))):
		errors.append("Enemy %s has an unknown tier." % id)
	if not ENEMY_KINDS.has(str(enemy.get("kind", ""))):
		errors.append("Enemy %s has an unknown kind." % id)
	_validate_unit_numbers("Enemy " + id, enemy, faction_ids)


func _validate_boss(id: String, boss: Dictionary, faction_ids: PackedStringArray) -> void:
	_validate_unit_numbers("Boss " + id, boss, faction_ids)
	var behavior := boss.get("behavior", {}) as Dictionary
	if not BOSS_BEHAVIORS.has(str(behavior.get("type", ""))):
		errors.append("Boss %s has an unknown behavior type." % id)


func _validate_unit_numbers(label: String, entry: Dictionary, faction_ids: PackedStringArray) -> void:
	if str(entry.get("name", "")).is_empty():
		errors.append("%s has no name." % label)
	if not faction_ids.has(str(entry.get("faction", ""))):
		errors.append("%s has an unknown faction." % label)
	var stats := entry.get("stats", {}) as Dictionary
	if not stats.is_empty():
		# Absolute stats (Stage 1 enemy spec) replace hp_multiplier and speed.
		for key: String in ["hp", "speed"]:
			if float(stats.get(key, 0.0)) <= 0.0:
				errors.append("%s needs stats.%s > 0." % [label, key])
		if not ATTACK_STYLES.has(str(stats.get("attack", ""))):
			errors.append("%s has an unknown stats.attack." % label)
	else:
		if float(entry.get("hp_multiplier", 0.0)) <= 0.0:
			errors.append("%s needs hp_multiplier > 0." % label)
		if float(entry.get("speed", 0.0)) <= 0.0:
			errors.append("%s needs speed > 0." % label)
	if float(entry.get("mana_reward", -1.0)) < 0.0:
		errors.append("%s needs mana_reward >= 0." % label)


func _validate_stages(faction_ids: PackedStringArray) -> void:
	if stages.is_empty():
		errors.append("No stages.")
		return
	if int(stages[0].get("trophy_min", -1)) != 0:
		errors.append("The first stage must start at 0 trophies.")
	var boss_waves: Array = waves.get("boss_waves", []) as Array
	for i in stages.size():
		var stage := stages[i]
		var id := str(stage.get("id", ""))
		if i + 1 < stages.size():
			var expected_max := int(stages[i + 1].get("trophy_min", 0)) - 1
			if int(stage.get("trophy_max", -1)) != expected_max:
				errors.append("Stage %s trophy_max should be %d." % [id, expected_max])
		var home: Variant = stage.get("home_faction")
		if home != null and not faction_ids.has(str(home)):
			errors.append("Stage %s has an unknown home_faction." % id)
		var pool := stage.get("minion_pool", []) as Array
		if pool.is_empty():
			errors.append("Stage %s has no minion_pool." % id)
		for entry: Dictionary in pool:
			var enemy := get_enemy(str(entry.get("enemy", "")))
			if enemy.is_empty() or str(enemy.get("tier", "")) != "minion":
				errors.append("Stage %s minion_pool names an unknown minion." % id)
			if float(entry.get("weight", 0.0)) <= 0.0:
				errors.append("Stage %s minion_pool weights must be > 0." % id)
		for miniboss: Variant in stage.get("miniboss_rotation", []) as Array:
			var enemy := get_enemy(str(miniboss))
			if enemy.is_empty() or str(enemy.get("tier", "")) != "miniboss":
				errors.append("Stage %s miniboss_rotation names an unknown miniboss." % id)
		var scripted := stage.get("scripted_waves", {}) as Dictionary
		for key: String in scripted:
			var groups := (scripted[key] as Dictionary).get("groups", []) as Array
			if int(key) <= 0 or groups.is_empty():
				errors.append("Stage %s scripted wave %s needs a wave number and groups." % [id, key])
			for group: Dictionary in groups:
				if get_enemy(str(group.get("enemy", ""))).is_empty() or int(group.get("count", 0)) <= 0:
					errors.append("Stage %s scripted wave %s names an unknown enemy or no count." % [id, key])
		var bosses := stage.get("bosses", {}) as Dictionary
		for wave: Variant in boss_waves:
			var boss_id := str(bosses.get(str(int(wave)), ""))
			if get_boss(boss_id).is_empty():
				errors.append("Stage %s has no valid boss for wave %d." % [id, int(wave)])


func _validate_waves() -> void:
	var total := int(waves.get("total", 0))
	if total <= 0:
		errors.append("waves.total must be > 0.")
	for key: String in ["base_hp", "hp_growth_per_wave", "base_speed", "spawn_interval_sec"]:
		if float(waves.get(key, 0.0)) <= 0.0:
			errors.append("waves.%s must be > 0." % key)
	for wave: Variant in waves.get("boss_waves", []) as Array:
		if int(wave) < 1 or int(wave) > total:
			errors.append("Boss wave %d is outside 1..%d." % [int(wave), total])
