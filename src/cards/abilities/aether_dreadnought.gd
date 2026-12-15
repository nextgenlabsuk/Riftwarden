extends CardAbility
## Aether Dreadnought · Scorched Crater (on_hit).
## A hit leaves a crater on the track under the target (one live crater per
## Dreadnought). The crater detonates when an enemy inside it stops (is
## stunned) or dies, hitting everything in the blast radius.
## Merge bonus: a bigger blast that also deals a share of max HP to
## minibosses and bosses.


func on_hit(target: CardEnemy, _damage: float) -> void:
	if battle.hazard_count(&"crater", unit.unit_id) > 0:
		return
	battle.add_hazard({
		"kind": &"crater",
		"source_id": unit.unit_id,
		"center": target.progress,
		"radius": unit.param("blast_radius") + unit.bonus("blast_radius_add"),
		"remaining": unit.param("crater_duration_sec"),
		"damage": scaled(unit.param("crater_damage")),
		"miniboss_max_hp_percent": unit.bonus("miniboss_max_hp_bonus_percent"),
	})
	announce("crater at %.1f" % target.progress)
