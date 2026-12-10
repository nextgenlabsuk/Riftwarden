class_name Fixtures
extends RefCounted
## Shared fixtures for tests. Uses the real game data files.

const CONFIG_PATH: String = "res://data/balance/battle_config.tres"
const DECK_PATH: String = "res://data/decks/starter_deck.tres"
const LAYOUT_PATH: String = "res://data/battlefields/shattered_crossing.tres"
const REGISTRY_PATH: String = "res://data/wardens/warden_registry.tres"


static func config(starting_energy: int = -1) -> BattleConfig:
	var source := load(CONFIG_PATH) as BattleConfig
	var copy := source.duplicate() as BattleConfig
	if starting_energy >= 0:
		copy.starting_energy = starting_energy
	return copy


static func deck() -> DeckDefinition:
	return load(DECK_PATH) as DeckDefinition


static func layout() -> BattlefieldLayout:
	return load(LAYOUT_PATH) as BattlefieldLayout


static func registry() -> WardenRegistry:
	return load(REGISTRY_PATH) as WardenRegistry


static func state(starting_energy: int = -1) -> BattleState:
	return BattleState.new(config(starting_energy), deck())
