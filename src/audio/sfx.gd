class_name Sfx
extends RefCounted
## Static entry point for sound effects. Looks up the AudioService autoload
## at call time, so scripts that are compiled before autoloads exist (tools,
## test runners) can still use it. Does nothing when the service is absent.


static func service() -> SoundBank:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"AudioService") as SoundBank


static func play(event: StringName) -> void:
	var node := service()
	if node != null:
		node.play(event)


## A unit's attack sound (its own for the squad, else by attack kind).
static func unit_attack(card_id: String, kind: String = "bolt") -> void:
	play(SoundBank.attack_event(card_id, kind))


## An enemy taking a hit; crits add a bright ting.
static func enemy_hit(is_crit: bool = false) -> void:
	play(&"enemy_hit_crit" if is_crit else &"enemy_hit")


## The Rift Portal's low hum (wave starts, tapping the portal).
static func rift_pulse() -> void:
	play(&"rift_pulse")
