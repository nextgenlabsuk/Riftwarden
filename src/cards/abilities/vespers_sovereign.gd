extends CardAbility
## Vespers Sovereign · Choir Sigil (on_target_mark).
## Marks the enemy with the most HP and attacks only it. Every hit adds a
## sigil stack worth bonus damage, and a marked enemy below the execute
## threshold dies at once. After the mark dies a new one is chosen after a
## short delay. Merge bonus (on_marked_kill): faster re-marking and mana for
## each marked kill.

const BASE_RETARGET_DELAY := 1.0

var marked: CardEnemy
var _retarget_timer: float = 0.0


func pick_target() -> CardEnemy:
	if marked != null and marked.alive and not marked.leaked:
		return marked
	if _retarget_timer > 0.0:
		return null
	_mark(battle.highest_hp_enemy())
	return marked


func on_tick(delta: float) -> void:
	if _retarget_timer > 0.0:
		_retarget_timer -= delta
	if marked != null and (not marked.alive or marked.leaked):
		marked = null


func modify_attack_damage(target: CardEnemy, damage: float) -> float:
	if target != marked:
		return damage
	return damage + scaled(unit.param("bonus_damage_per_hit_stack")) * target.sigil_stacks


func on_hit(target: CardEnemy, _damage: float) -> void:
	if target != marked or not target.alive:
		return
	target.sigil_stacks += 1
	if target.hp_ratio() <= unit.param("execute_threshold_percent"):
		battle.deal_damage(target, target.hp, unit)
		announce("execute %d" % target.enemy_id)


func on_enemy_killed(enemy: CardEnemy, _killer: CardUnit) -> void:
	if enemy != marked:
		return
	marked = null
	_retarget_timer = unit.bonus("retarget_delay_sec", BASE_RETARGET_DELAY)
	var mana := unit.bonus("mana_on_kill")
	if mana > 0.0:
		battle.add_mana(mana)


func on_removed() -> void:
	if marked != null and marked.marked_by == unit.unit_id:
		marked.marked_by = 0
		marked.sigil_stacks = 0


func _mark(enemy: CardEnemy) -> void:
	marked = enemy
	if enemy != null:
		enemy.marked_by = unit.unit_id
		enemy.sigil_stacks = 0
		announce("mark %d" % enemy.enemy_id)
