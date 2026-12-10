class_name ViewPool
extends RefCounted
## Reuses view nodes instead of creating and freeing them every spawn.

var _factory: Callable
var _parent: Node
var _free: Array[Node] = []
var created_count: int = 0


## factory: Callable returning a new Node.
func _init(parent: Node, factory: Callable) -> void:
	_parent = parent
	_factory = factory


func take() -> Node:
	var node: Node
	if _free.is_empty():
		node = _factory.call()
		created_count += 1
		_parent.add_child(node)
	else:
		node = _free.pop_back()
	return node


func give_back(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).visible = false
	_free.append(node)


func free_count() -> int:
	return _free.size()
