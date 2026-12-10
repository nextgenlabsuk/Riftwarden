class_name BattleHarness
extends RefCounted
## Hosts the real battle scene inside a SubViewport of a chosen size, so
## integration tests can check layout and input at any resolution headless.

const BATTLE_SCENE: String = "res://scenes/battle.tscn"

var container: SubViewportContainer
var viewport: SubViewport
var battle: BattleController


func _init(host: Node, size: Vector2i) -> void:
	container = SubViewportContainer.new()
	container.size = Vector2(size)
	viewport = SubViewport.new()
	viewport.size = size
	viewport.handle_input_locally = true
	viewport.gui_disable_input = false
	container.add_child(viewport)
	host.add_child(container)
	battle = (load(BATTLE_SCENE) as PackedScene).instantiate() as BattleController
	viewport.add_child(battle)


## Waits until deferred layout and camera fitting have happened.
func settle(test: TestCase) -> void:
	await test.wait_frames(4)
	battle.refit_camera()
	await test.wait_frames(1)


## Simulates a pointer moving to a point and tapping it.
func click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	viewport.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	viewport.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.position = position
	press.global_position = position
	viewport.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	viewport.push_input(release, true)


func dispose() -> void:
	container.queue_free()
