extends CardAbility
## Rift Shepherd · Shadow Pocket (on_merge).
## When two Shepherds merge, the front non-boss enemy is pulled back along the
## track. Merge bonus: Shepherds of rank 2+ pull further, and also pull on
## their own every passive_cooldown_sec.


func pull_distance(rank_unit: CardUnit) -> float:
	return rank_unit.param("pull_distance_tiles") + rank_unit.bonus("pull_distance_add_tiles")


func on_consumed_in_merge(partner: CardUnit, _result: CardUnit) -> void:
	# Both merged Shepherds get this call; only the one with the lower id acts,
	# so a merge pulls once.
	if partner.unit_id < unit.unit_id:
		return
	_pull()


func on_tick(delta: float) -> void:
	var cooldown := unit.bonus("passive_cooldown_sec")
	if cooldown <= 0.0:
		return
	unit.passive_cooldown -= delta
	if unit.passive_cooldown <= 0.0:
		unit.passive_cooldown += cooldown
		_pull()


func _pull() -> void:
	var front := battle.front_enemy(true)
	if front == null:
		return
	battle.pull_back(front, pull_distance(unit))
	announce("pulled %d" % front.enemy_id)
