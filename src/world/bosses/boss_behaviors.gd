class_name BossBehaviors
extends RefCounted
## Behaviour scripts keyed by the "behavior.type" value in world.json.
## Add a boss mechanic by adding a script here and a type to WorldData.BOSS_BEHAVIORS.

const SCRIPTS: Dictionary = {
	"tile_stun": preload("res://src/world/bosses/tile_stun.gd"),
	"web_traps": preload("res://src/world/bosses/web_traps.gd"),
	"heal_on_nearby_death": preload("res://src/world/bosses/heal_on_nearby_death.gd"),
	"pierce_absorb_burst": preload("res://src/world/bosses/pierce_absorb_burst.gd"),
}


static func create(type: String) -> BossBehavior:
	var script := SCRIPTS.get(type) as GDScript
	if script == null:
		return null
	return script.new() as BossBehavior
