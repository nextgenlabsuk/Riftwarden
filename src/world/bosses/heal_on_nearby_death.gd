extends BossBehavior
## The Great Corruptor: heals a share of its max hp whenever another enemy
## dies within `radius` tiles of it on the track, up to max_heals times.
## [Interpretation] Units on the grid never die, so "units die nearby"
## is read as enemies dying near the Corruptor.

var heals_done: int = 0


func on_other_enemy_died(other: CardEnemy) -> void:
	var boss := enemy
	if boss == null or not boss.alive or other == boss:
		return
	if heals_done >= int(number("max_heals", 999.0)):
		return
	if absf(other.progress - boss.progress) > number("radius", 4.0):
		return
	var amount := minf(boss.max_hp * number("heal_percent_max_hp", 0.05), boss.max_hp - boss.hp)
	if amount <= 0.0:
		return
	heals_done += 1
	boss.hp += amount
	battle.boss_healed.emit(boss, amount)
