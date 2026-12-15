extends CardAbility
## Dawnbringer Seraph · Searing Beam (continuous_channel).
## Its fast basic attacks are one channelled beam: damage ramps up the longer
## it stays on the same target, up to a cap, and resets on a new target. The
## beam also clips enemies within half its width of the target.
## Merge bonus: ramps faster and leaves scorch patches on the track.

const MAX_SCORCH_PATCHES := 3

var _beam_target: CardEnemy
var _ramp_time: float = 0.0
var _last_scorch_at: float = -INF


func ramp_multiplier() -> float:
	var rate := unit.param("ramp_per_sec_on_same_target") * unit.bonus("ramp_speed_multiplier", 1.0)
	return minf(1.0 + rate * _ramp_time, unit.param("max_ramp_multiplier", 1.0))


func on_tick(delta: float) -> void:
	if _beam_target != null and _beam_target.alive and not _beam_target.leaked:
		_ramp_time += delta
	else:
		_beam_target = null
		_ramp_time = 0.0


func modify_attack_damage(target: CardEnemy, damage: float) -> float:
	if target != _beam_target:
		_beam_target = target
		_ramp_time = 0.0
	return damage * ramp_multiplier()


func on_hit(target: CardEnemy, _damage: float) -> void:
	for enemy in battle.enemies_near(target.progress, unit.param("beam_width") * 0.5):
		if enemy != target:
			battle.deal_damage(enemy, unit.stats.attack_damage, unit)
	var dps := unit.bonus("scorch_trail_dps")
	if dps <= 0.0 or absf(target.progress - _last_scorch_at) < unit.param("beam_width"):
		return
	_last_scorch_at = target.progress
	if battle.hazard_count(&"scorch", unit.unit_id) >= MAX_SCORCH_PATCHES:
		battle.remove_oldest_hazard(&"scorch", unit.unit_id)
	battle.add_hazard({
		"kind": &"scorch",
		"source_id": unit.unit_id,
		"center": target.progress,
		"radius": unit.param("beam_width") * 0.5,
		"remaining": unit.bonus("scorch_trail_duration_sec"),
		"dps": scaled(dps),
	})
