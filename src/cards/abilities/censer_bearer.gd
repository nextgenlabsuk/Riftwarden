extends CardAbility
## Censer Bearer · Purifying Incense (on_interval).
## Every interval it cleanses debuffs from adjacent allies. Merge bonus: a
## shorter interval, and the incense also gives adjacent allies flat damage
## for a few seconds.


func on_trigger(_target: CardEnemy) -> void:
	var count := int(unit.param("cleanse_count", 1.0))
	var cleansed := 0
	var flat := scaled(unit.bonus("flat_damage_buff"))
	for ally in battle.board.adjacent_units(unit.tile_index):
		cleansed += ally.cleanse(count)
		if flat > 0.0:
			ally.add_buff("incense", unit.bonus("buff_duration_sec"), 0.0, 0.0, flat)
	announce("%d cleansed" % cleansed)
