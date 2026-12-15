class_name CardAbilities
extends RefCounted
## The ability lookup map: card id -> handler script. To retune a card, edit
## its numbers in data/cards/character_cards.json; to change what an ability
## does, edit its handler in src/cards/abilities/.

const HANDLERS: Dictionary = {
	"ig_tinkerer_pip": preload("res://src/cards/abilities/tinkerer_pip.gd"),
	"ig_bellows_brute": preload("res://src/cards/abilities/bellows_brute.gd"),
	"ig_coil_weaver": preload("res://src/cards/abilities/coil_weaver.gd"),
	"ig_clockwork_sentinel": preload("res://src/cards/abilities/clockwork_sentinel.gd"),
	"ig_aether_dreadnought": preload("res://src/cards/abilities/aether_dreadnought.gd"),
	"vw_sporeling": preload("res://src/cards/abilities/sporeling.gd"),
	"vw_bramble_hound": preload("res://src/cards/abilities/bramble_hound.gd"),
	"vw_mycelium_sage": preload("res://src/cards/abilities/mycelium_sage.gd"),
	"vw_thornback_pangolin": preload("res://src/cards/abilities/thornback_pangolin.gd"),
	"vw_sylvan_archdruid": preload("res://src/cards/abilities/sylvan_archdruid.gd"),
	"ac_bellringer": preload("res://src/cards/abilities/bellringer.gd"),
	"ac_hex_scribe": preload("res://src/cards/abilities/hex_scribe.gd"),
	"ac_hollow_cantor": preload("res://src/cards/abilities/hollow_cantor.gd"),
	"ac_rift_shepherd": preload("res://src/cards/abilities/rift_shepherd.gd"),
	"ac_vespers_sovereign": preload("res://src/cards/abilities/vespers_sovereign.gd"),
	"sf_censer_bearer": preload("res://src/cards/abilities/censer_bearer.gd"),
	"sf_dawn_lancer": preload("res://src/cards/abilities/dawn_lancer.gd"),
	"sf_aegis_warden": preload("res://src/cards/abilities/aegis_warden.gd"),
	"sf_solar_cartographer": preload("res://src/cards/abilities/solar_cartographer.gd"),
	"sf_dawnbringer_seraph": preload("res://src/cards/abilities/dawnbringer_seraph.gd"),
}


static func has_handler(card_id: String) -> bool:
	return HANDLERS.has(card_id)


## A new handler for the unit. Cards without one get the plain base class,
## which does nothing, so a new card in the JSON still attacks normally.
static func create(unit: CardUnit) -> CardAbility:
	var script: GDScript = HANDLERS.get(unit.card_id) as GDScript
	if script == null:
		return CardAbility.new(unit)
	return script.new(unit) as CardAbility
