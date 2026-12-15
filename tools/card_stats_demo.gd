extends SceneTree
## Console check for the card stat engine: prints Rank 1 vs Rank 4 stats for
## two cards at power levels 1 and 5.
## Run: godot --headless --path . -s res://tools/card_stats_demo.gd


func _init() -> void:
	var registry := CardRegistry.load_default()
	print("Loaded %d cards (%s). Errors: %d" % [registry.size(), ", ".join(registry.factions), registry.errors.size()])
	for error in registry.errors:
		print("  ", error)
	for card_id: String in ["ig_clockwork_sentinel", "sf_dawnbringer_seraph"]:
		var card := registry.get_card(card_id)
		print("\n%s (%s, %s %s)" % [card["name"], card["faction"], card["rarity"], card["role"]])
		print("  rank  power  damage   speed/s  dps(avg crit)")
		for rank: int in [1, 4]:
			for power: int in [1, 5]:
				var stats := CardStats.get_unit_stats(registry, card_id, rank, power)
				print("  %4d  %5d  %7.2f  %7.3f  %8.1f" % [rank, power, stats.attack_damage, stats.attack_speed, stats.expected_dps()])
		var unit := CardUnitFactory.new(registry).spawn_unit(card_id, 7, 4)
		print("  spawnUnit(rank 4, tile 7): ability '%s' (%s), merge bonus active: %s" % [
			unit.ability["name"], unit.trigger(), unit.merge_bonus_active()])
	quit()
