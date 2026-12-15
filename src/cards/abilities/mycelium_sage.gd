extends CardAbility
## Mycelium Sage · Root Network (on_interval).
## Every interval it makes mana: a base amount plus more for each other
## Verdant Wilds unit on the board. Merge bonus: more base mana and a chance
## of a second pulse.


func on_trigger(_target: CardEnemy) -> void:
	var gained := _pulse()
	var chance := unit.bonus("extra_pulse_chance")
	if chance > 0.0 and battle.rng.randf() < chance:
		gained += _pulse()
	announce("+%d mana" % roundi(gained))


func _pulse() -> float:
	var wilds := 0
	for ally in battle.allies_of(unit):
		if str(ally.card.get("faction", "")) == str(unit.card.get("faction", "")):
			wilds += 1
	var amount := unit.param("base_mana") + unit.bonus("base_mana_add") + unit.param("bonus_mana_per_wilds_unit") * wilds
	battle.add_mana(amount)
	return amount
