class_name BossBehavior
extends RefCounted
## Base for a boss's special behaviour. One script per behaviour type,
## looked up in BossBehaviors.SCRIPTS, with tuning values read from the boss's
## "behavior" block in data/world/world.json.
##
## Holds its enemy and battle through weak references, so an enemy that owns
## its behaviour never forms a reference cycle.

var params: Dictionary = {}
var _enemy_ref: WeakRef
var _battle_ref: WeakRef


func setup(enemy: CardEnemy, battle: CardBattle, behavior_params: Dictionary) -> void:
	_enemy_ref = weakref(enemy)
	_battle_ref = weakref(battle)
	params = behavior_params
	on_spawned()


var enemy: CardEnemy:
	get:
		return _enemy_ref.get_ref() as CardEnemy if _enemy_ref != null else null


var battle: CardBattle:
	get:
		return _battle_ref.get_ref() as CardBattle if _battle_ref != null else null


func number(key: String, fallback: float = 0.0) -> float:
	return float(params.get(key, fallback))


## Called once after the boss is set up.
func on_spawned() -> void:
	pass


## Called every simulation step while the boss is alive.
func tick(_delta: float) -> void:
	pass


## Lets the boss change a hit before armour and barriers. `tag` names the
## kind of damage (&"pierce" for Dawn Lancer's pass-through hits).
func modify_damage(amount: float, _tag: StringName) -> float:
	return amount


## Called when any other enemy dies.
func on_other_enemy_died(_other: CardEnemy) -> void:
	pass
