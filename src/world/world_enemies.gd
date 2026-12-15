class_name WorldEnemies
extends RefCounted
## Spawns roster enemies and bosses from world.json into a CardBattle,
## applying their traits (armour, barrier, enrage, blink) and boss behaviour.


## Spawns `entry_id` (a minion, miniboss or boss id) with hp `base_hp` ×
## its hp_multiplier, and speed `base_speed` × its speed.
static func spawn(world: WorldData, battle: CardBattle, entry_id: String, base_hp: float,
		base_speed: float = 1.0) -> CardEnemy:
	var entry := world.get_enemy(entry_id)
	var is_boss := false
	if entry.is_empty():
		entry = world.get_boss(entry_id)
		is_boss = true
	if entry.is_empty():
		push_error("Unknown enemy id %s" % entry_id)
		return null
	var kind := CardEnemy.KIND_BOSS if is_boss else str(entry.get("kind", CardEnemy.KIND_NORMAL))
	var hp := base_hp * float(entry.get("hp_multiplier", 1.0))
	var speed := base_speed * float(entry.get("speed", 1.0))
	var enemy := battle.spawn_enemy(hp, speed, kind, 0.0, false)
	configure(enemy, entry, battle)
	battle.enemy_spawned.emit(enemy)
	return enemy


## Copies roster data onto an enemy. Separate from spawn() so tests can
## configure an enemy placed at any progress.
static func configure(enemy: CardEnemy, entry: Dictionary, battle: CardBattle) -> void:
	enemy.type_id = str(entry.get("id", ""))
	enemy.display_name = str(entry.get("name", ""))
	enemy.mana_reward = float(entry.get("mana_reward", -1.0))
	var traits := entry.get("traits", {}) as Dictionary
	enemy.armor_percent = clampf(float(traits.get("armor_percent", 0.0)), 0.0, 0.9)
	enemy.barrier_max = enemy.max_hp * float(traits.get("barrier_percent", 0.0))
	enemy.barrier_hp = enemy.barrier_max
	enemy.enrage_below = float(traits.get("enrage_below_hp", 0.0))
	enemy.enrage_speed_multiplier = float(traits.get("enrage_speed_multiplier", 1.0))
	enemy.blink_interval = float(traits.get("blink_interval_sec", 0.0))
	enemy.blink_distance = float(traits.get("blink_distance", 0.0))
	enemy.blink_timer = enemy.blink_interval
	var behavior_data := entry.get("behavior", {}) as Dictionary
	if not behavior_data.is_empty():
		var behavior := BossBehaviors.create(str(behavior_data.get("type", "")))
		if behavior != null:
			enemy.behavior = behavior
			behavior.setup(enemy, battle, behavior_data)
