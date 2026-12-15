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
