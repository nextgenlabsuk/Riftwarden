extends CardAbility
## Aegis Warden · Golden Ward (on_interval).
## Every interval it wards the adjacent tiles: each ward charge negates one
## saboteur debuff on the unit standing there. Merge bonus (on_ward_break):
## a shorter interval, and a counter-bolt at the saboteur when a ward is used.


func on_trigger(_target: CardEnemy) -> void:
	var charges := int(unit.param("negate_debuff_charges", 1.0))
	var tiles := CardBoard.neighbours(unit.tile_index)
	for tile in tiles:
		battle.board.add_ward(tile, charges, unit.unit_id)
	announce("%d tiles" % tiles.size())


func on_ward_break(_tile: int, saboteur: CardEnemy) -> void:
	var damage := unit.bonus("counter_bolt_damage")
	if damage > 0.0 and saboteur != null and saboteur.alive:
		battle.deal_damage(saboteur, scaled(damage), unit)
		announce("counter-bolt")


func on_removed() -> void:
	for tile: Variant in battle.board.wards.keys():
		if int((battle.board.wards[tile] as Dictionary)["source_id"]) == unit.unit_id:
			battle.board.wards.erase(tile)
