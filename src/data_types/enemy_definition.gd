class_name EnemyDefinition
extends Resource
## Data definition of a Hollow enemy type. One .tres per enemy in data/enemies/.

@export var id: StringName
@export var display_name: String
@export_range(1.0, 100000.0) var max_health: float = 0.0
## Movement speed along the route, in metres per second.
@export_range(0.1, 20.0) var speed: float = 0.0
## Flat damage reduction per hit (a hit always deals at least 1).
@export_range(0.0, 1000.0) var armour: float = 0.0
@export_range(0, 999) var energy_reward: int = 0
@export_range(0, 100) var core_damage: int = 0
## Presentation only; must not contain gameplay rules.
@export var view_scene: PackedScene


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if id == &"":
		problems.append("missing id")
	if max_health <= 0.0:
		problems.append("%s: max health must be positive" % id)
	if speed <= 0.0:
		problems.append("%s: speed must be positive" % id)
	if core_damage <= 0:
		problems.append("%s: core damage must be positive" % id)
	if view_scene == null:
		problems.append("%s: missing view scene" % id)
	return problems
