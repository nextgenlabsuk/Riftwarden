extends TestCase
## One or more tests per card ability, plus the board tile modifiers and
## track hazards they create. Crits are turned off where damage is checked.

var registry: CardRegistry
var battle: CardBattle
var fired: Array = []


func before_each() -> void:
	registry = CardRegistry.load_default()
	battle = CardBattle.new(registry, ["vw_sporeling"], 5)
	fired = []
	battle.ability_fired.connect(func(unit: CardUnit, ability: String, detail: String) -> void:
		fired.append([unit.card_id, ability, detail]))


func _unit(card_id: String, tile: int, rank: int = 1) -> CardUnit:
	var unit := battle.add_unit(card_id, tile, rank)
	unit.stats.crit_chance = 0.0
	return unit


func _enemy(hp: float = 10000.0, progress: float = 5.0, kind: String = CardEnemy.KIND_NORMAL) -> CardEnemy:
	return battle.spawn_enemy(hp, 0.0, kind, progress)


func _fired_count(card_id: String) -> int:
	var count := 0
	for entry: Array in fired:
		if entry[0] == card_id:
			count += 1
	return count


# --- Dispatcher timing -------------------------------------------------------

func test_on_interval_fires_on_schedule() -> void:
	_unit("ac_hex_scribe", 0)
	_enemy()
	battle.run(5.9)
	assert_eq(_fired_count("ac_hex_scribe"), 0)
	battle.run(0.2)
	assert_eq(_fired_count("ac_hex_scribe"), 1, "6 s interval")
	battle.run(6.0)
	assert_eq(_fired_count("ac_hex_scribe"), 2)


func test_on_cooldown_waits_for_a_target() -> void:
	_unit("vw_bramble_hound", 0)
	battle.run(6.0)
	assert_eq(_fired_count("vw_bramble_hound"), 0, "no enemy, no lunge")
	_enemy()
	battle.step(CardBattle.STEP)
	assert_eq(_fired_count("vw_bramble_hound"), 1, "lunges as soon as one appears")


# --- Iron & Gear -------------------------------------------------------------

func test_tinkerer_pip_speeds_up_an_ally() -> void:
	var pip := _unit("ig_tinkerer_pip", 0)
	var ally := _unit("ig_bellows_brute", 1)
	pip.handler.on_trigger(null)
	assert_true(ally.has_buff("tuneup"))
	assert_almost_eq(ally.buff_attack_speed(), 0.25, 0.001)
	var merged := _unit("ig_tinkerer_pip", 5, 2)
	ally.buffs.clear()
	merged.handler.on_trigger(null)
	var buffed := ally if ally.has_buff("tuneup") else pip
	assert_almost_eq(buffed.buff_attack_speed(), 0.35, 0.001, "merge bonus adds 0.1")


func test_bellows_brute_vents_every_fifth_attack() -> void:
	var brute := _unit("ig_bellows_brute", 0)
	var target := _enemy(10000.0, 5.0)
	var near := _enemy(10000.0, 6.5)
	var far := _enemy(10000.0, 8.0)
	for i in 4:
		battle.basic_attack(brute, target)
	assert_eq(_fired_count("ig_bellows_brute"), 0)
	battle.basic_attack(brute, target)
	assert_eq(_fired_count("ig_bellows_brute"), 1)
	assert_almost_eq(near.max_hp - near.hp, 52.0 * 2.2, 0.01, "steam hits within 1.8 tiles")
	assert_eq(far.hp, far.max_hp)
	var merged := _unit("ig_bellows_brute", 1, 2)
	assert_eq(merged.handler.attack_threshold(), 4)


func test_coil_weaver_tethers_tiles_and_zaps() -> void:
	var weaver := _unit("ig_coil_weaver", 7)
	_unit("ig_tinkerer_pip", 6)
	_unit("ig_tinkerer_pip", 2)
	var enemy := _enemy(10000.0, 10.0)
	weaver.handler.on_trigger(null)
	assert_eq(battle.board.tethers.size(), 1)
	var tiles: PackedInt32Array = battle.board.tethers[0]["tiles"]
	assert_eq(tiles, PackedInt32Array([7, 2, 6]), "own tile plus the two nearest allies")
	battle.step(CardBattle.STEP)
	assert_almost_eq(enemy.max_hp - enemy.hp, 30.0 * 3, 0.01, "each tethered tile zaps once")
	assert_almost_eq(enemy.slow_percent(), 0.3, 0.001)
	assert_false(enemy.is_stunned(), "no stun below rank 3")
	battle.run(4.0)
	assert_eq(battle.board.tethers.size(), 0, "expires after 4 s")
	var high := _unit("ig_coil_weaver", 12, 3)
	high.handler.on_trigger(null)
	assert_almost_eq(float(battle.board.tethers[0]["remaining"]), 5.5, 0.001)
	battle.step(CardBattle.STEP)
	assert_true(enemy.is_stunned(), "rank 3 merge bonus micro-stuns")


func test_clockwork_sentinel_slams_on_fourth_beat() -> void:
	var sentinel := _unit("ig_clockwork_sentinel", 0, 2)
	var target := _enemy(100000.0, 5.0)
	var side := _enemy(100000.0, 5.5)
	for i in 3:
		battle.basic_attack(sentinel, target)
	var before := target.hp
	battle.basic_attack(sentinel, target)
	assert_eq(_fired_count("ig_clockwork_sentinel"), 1)
	var damage := sentinel.stats.attack_damage
	assert_true(before - target.hp >= damage + damage * 3.4 - 0.01, "beat plus a 3.4x slam")
	assert_true(side.hp < side.max_hp, "merge bonus splash")


func test_aether_dreadnought_crater_detonates_on_stop_and_death() -> void:
	var dread := _unit("ig_aether_dreadnought", 0)
	var target := _enemy(100000.0, 5.0)
	var bystander := _enemy(1000.0, 6.0)
	battle.basic_attack(dread, target)
	assert_eq(battle.hazards.size(), 1)
	assert_eq(battle.hazards[0]["kind"], &"crater")
	battle.basic_attack(dread, target)
	assert_eq(battle.hazards.size(), 1, "one live crater per Dreadnought")
	battle.stun(bystander, 0.5)
	assert_eq(battle.hazards.size(), 0, "detonated")
	assert_almost_eq(bystander.max_hp - bystander.hp, 180.0, 0.01)
	battle.basic_attack(dread, target)
	var victim := _enemy(1.0, 5.2)
	var boss := _enemy(100000.0, 4.5, CardEnemy.KIND_BOSS)
	battle.deal_damage(victim, 5.0, null)
	assert_eq(battle.hazards.size(), 0, "a death inside sets it off")
	assert_almost_eq(boss.max_hp - boss.hp, 180.0, 0.01, "no max-HP bonus at rank 1")
	battle.run(6.0)
	var merged := _unit("ig_aether_dreadnought", 1, 2)
	battle.basic_attack(merged, target)
	var crater: Dictionary = battle.hazards[battle.hazards.size() - 1]
	assert_almost_eq(float(crater["radius"]), 2.0, 0.001)
	var boss_hp := boss.hp
	battle.stun(boss, 0.5)
	assert_true(boss_hp - boss.hp >= 180.0 + 4000.0 - 0.1, "plus 4% max HP to bosses")


# --- Verdant Wilds -----------------------------------------------------------

func test_sporeling_poisons_and_slows_around_the_target() -> void:
	var spore := _unit("vw_sporeling", 0)
	var target := _enemy(1000.0, 5.0)
	var near := _enemy(1000.0, 5.8)
	var far := _enemy(1000.0, 6.6)
	battle.basic_attack(spore, target)
	assert_eq(near.poisons.size(), 1)
	assert_almost_eq(near.slow_percent(), 0.18, 0.001)
	assert_eq(far.poisons.size(), 0)
	var merged := _unit("vw_sporeling", 1, 2)
	battle.basic_attack(merged, target)
	assert_eq(far.poisons.size(), 1, "merge bonus bounces 1.8 tiles on")
	var hp := near.hp
	battle.run(1.0)
	assert_true(hp - near.hp > 13.0, "poison ticks")


func test_bramble_hound_bleed_stacks_cap() -> void:
	var hound := _unit("vw_bramble_hound", 0)
	var target := _enemy(100000.0)
	for i in 5:
		hound.handler.on_trigger(target)
	assert_eq(target.bleed_stacks_from(hound.unit_id), 3)
	assert_eq(hound.bleed_stacks[target.enemy_id], 3)
	var merged := _unit("vw_bramble_hound", 1, 2)
	for i in 6:
		merged.handler.on_trigger(target)
	assert_eq(target.bleed_stacks_from(merged.unit_id), 5)
	assert_almost_eq(merged.handler.interval(), 3.5, 0.001)


func test_mycelium_sage_makes_mana_per_wilds_ally() -> void:
	var sage := _unit("vw_mycelium_sage", 0)
	_unit("vw_sporeling", 1)
	_unit("vw_bramble_hound", 2)
	_unit("ig_tinkerer_pip", 3)
	battle.mana = 0.0
	sage.handler.on_trigger(null)
	assert_almost_eq(battle.mana, 15.0 + 5.0 * 2, 0.001)


func test_thornback_pangolin_amplifies_damage_taken() -> void:
	var pangolin := _unit("vw_thornback_pangolin", 0)
	var target := _enemy()
	pangolin.handler.on_trigger(target)
	pangolin.handler.on_trigger(target)
	assert_eq(target.amp_stacks, 1, "one stack at rank 1")
	assert_almost_eq(target.damage_taken_multiplier(0), 1.2, 0.001)
	var merged := _unit("vw_thornback_pangolin", 1, 2)
	merged.handler.on_trigger(target)
	assert_eq(target.amp_stacks, 2)
	assert_almost_eq(target.amp_remaining, 6.0, 0.001)


func test_sylvan_archdruid_aura_and_shield() -> void:
	var druid := _unit("vw_sylvan_archdruid", 1, 2)
	var adjacent := _unit("sf_dawn_lancer", 0, 1)
	var far := _unit("sf_dawn_lancer", 4, 3)
	assert_almost_eq(battle.aura_bonus(adjacent), 0.18, 0.001)
	assert_almost_eq(battle.aura_bonus(far), 0.0, 0.001)
	druid.handler.on_trigger(null)
	assert_true(adjacent.has_shield(), "lowest-rank ally")
	assert_false(far.has_shield())
	var saboteur := _enemy(100.0, 1.0, CardEnemy.KIND_SABOTEUR)
	battle.sabotage(saboteur, adjacent)
	assert_false(adjacent.has_shield(), "the shield blocked the jam")
	assert_eq(adjacent.debuffs.size(), 0)
	assert_true(adjacent.has_buff("living_bark"), "merge bonus on shield break")


# --- Abyssal Choir -----------------------------------------------------------

func test_bellringer_interrupts_around_the_front_enemy() -> void:
	var ringer := _unit("ac_bellringer", 0)
	var front := _enemy(1000.0, 10.0)
	var near := _enemy(1000.0, 9.0)
	var far := _enemy(1000.0, 5.0)
	ringer.handler.on_trigger(null)
	assert_true(front.is_stunned())
	assert_true(near.is_stunned())
	assert_false(far.is_stunned())
	assert_almost_eq(front.stun_remaining, 0.45, 0.001)


func test_hex_scribe_rune_boosts_other_units_only() -> void:
	var scribe := _unit("ac_hex_scribe", 0, 2)
	var big := _enemy(5000.0)
	var mid := _enemy(3000.0)
	var small := _enemy(100.0)
	scribe.handler.on_trigger(null)
	assert_eq(big.runes.size(), 1)
	assert_eq(mid.runes.size(), 1, "two targets with the merge bonus")
	assert_eq(small.runes.size(), 0)
	assert_almost_eq(big.damage_taken_multiplier(scribe.unit_id), 1.0, 0.001)
	assert_almost_eq(big.damage_taken_multiplier(scribe.unit_id + 1), 1.25, 0.001)


func test_hollow_cantor_bursts_at_full_stacks() -> void:
	var cantor := _unit("ac_hollow_cantor", 0)
	var target := _enemy(100000.0)
	for i in 5:
		battle.basic_attack(cantor, target)
	assert_eq(cantor.resonance_stacks, 5)
	assert_eq(_fired_count("ac_hollow_cantor"), 0)
	battle.basic_attack(cantor, target)
	assert_eq(_fired_count("ac_hollow_cantor"), 1)
	assert_eq(cantor.resonance_stacks, 0)
	var merged := _unit("ac_hollow_cantor", 1, 2)
	var elite := _enemy(100000.0, 5.0, CardEnemy.KIND_ELITE)
	for i in 3:
		battle.basic_attack(merged, elite)
	var hp := elite.hp
	battle.basic_attack(merged, elite)
	var burst := 140.0 * merged.stats.power_multiplier * 1.5
	assert_true(hp - elite.hp >= burst - 0.01, "4 stacks, x1.5 on elites")


func test_rift_shepherd_merge_pulls_front_enemy_back() -> void:
	_unit("ac_rift_shepherd", 0)
	_unit("ac_rift_shepherd", 1)
	var boss := _enemy(1000.0, 12.0, CardEnemy.KIND_BOSS)
	var front := _enemy(1000.0, 10.0)
	battle.try_merge(0, 1, "ac_rift_shepherd")
	assert_almost_eq(front.progress, 8.5, 0.001, "pulled 1.5 tiles, once")
	assert_almost_eq(boss.progress, 12.0, 0.001, "bosses are immune")
	var shepherd := battle.board.unit_at(1)
	battle.run(18.1)
	assert_almost_eq(front.progress, 8.5 - 2.25, 0.001, "rank 2 passive pull every 18 s")
	assert_eq(shepherd.merge_rank, 2)


func test_vespers_sovereign_marks_and_executes() -> void:
	var vespers := _unit("ac_vespers_sovereign", 0, 2)
	var weak := _enemy(100.0, 10.0)
	var strong := _enemy(2000.0, 5.0)
	var first := battle.pick_target(vespers)
	assert_true(first == strong, "marks the highest-HP enemy")
	assert_eq(strong.marked_by, vespers.unit_id)
	battle.basic_attack(vespers, strong)
	assert_eq(strong.sigil_stacks, 1)
	strong.hp = 300.0
	battle.mana = 0.0
	battle.basic_attack(vespers, strong)
	assert_false(strong.alive, "executed below 12% HP")
	assert_almost_eq(battle.mana, battle.mana_per_kill + 25.0, 0.001, "merge bonus mana on marked kill")
	assert_null(vespers.handler.pick_target(), "short re-mark delay")
	battle.run(0.25)
	assert_true(vespers.handler.pick_target() == weak)


# --- Sunforged ---------------------------------------------------------------

func test_censer_bearer_cleanses_adjacent_allies() -> void:
	var censer := _unit("sf_censer_bearer", 1, 2)
	var ally := _unit("ig_bellows_brute", 0)
	ally.add_debuff("jammed", 3.0, 0.5)
	censer.handler.on_trigger(null)
	assert_eq(ally.debuffs.size(), 0)
	assert_true(ally.buff_flat_damage() > 14.9, "merge bonus flat damage")
	assert_almost_eq(censer.handler.interval(), 5.5, 0.001)


func test_dawn_lancer_pierces_the_next_enemy() -> void:
	var lancer := _unit("sf_dawn_lancer", 0)
	var target := _enemy(10000.0, 8.0)
	var behind := _enemy(10000.0, 6.0)
	var ahead := _enemy(10000.0, 9.0)
	battle.basic_attack(lancer, target)
	assert_almost_eq(behind.max_hp - behind.hp, 64.0 * 0.65, 0.01)
	assert_eq(ahead.hp, ahead.max_hp)
	var merged := _unit("sf_dawn_lancer", 1, 2)
	var boss := _enemy(10000.0, 3.0, CardEnemy.KIND_BOSS)
	assert_almost_eq(merged.handler.bonus_crit_chance(boss), 0.2, 0.001)
	assert_almost_eq(merged.handler.bonus_crit_chance(target), 0.0, 0.001)


func test_aegis_warden_wards_block_sabotage_and_counter() -> void:
	var aegis := _unit("sf_aegis_warden", 1, 2)
	var ally := _unit("ig_bellows_brute", 0)
	aegis.handler.on_trigger(null)
	assert_eq(battle.board.ward_charges(0), 1)
	assert_eq(battle.board.ward_charges(2), 1)
	assert_eq(battle.board.ward_charges(6), 1)
	assert_eq(battle.board.ward_charges(1), 0, "not its own tile")
	var saboteur := _enemy(1000.0, 2.0, CardEnemy.KIND_SABOTEUR)
	battle.sabotage(saboteur, ally)
	assert_eq(ally.debuffs.size(), 0, "ward negated the jam")
	assert_eq(battle.board.ward_charges(0), 0)
	assert_true(saboteur.hp < saboteur.max_hp, "counter-bolt")
	battle.sabotage(saboteur, ally)
	assert_eq(ally.debuffs.size(), 1, "no charges left")


func test_solar_cartographer_refunds_merges_on_star_lines() -> void:
	var carto := _unit("sf_solar_cartographer", 14)
	var stars := battle.board.star_tiles_of(carto.unit_id)
	assert_eq(stars.size(), 2)
	assert_false(stars.has(14))
	var target_tile := stars[0]
	var source_tile := -1
	for tile in CardBoard.tile_count():
		if tile != 14 and not stars.has(tile):
			source_tile = tile
			break
	_unit("ig_tinkerer_pip", source_tile)
	_unit("ig_tinkerer_pip", target_tile)
	battle.mana = 0.0
	battle.spawn_cost = 50.0
	battle.try_merge(source_tile, target_tile, "ig_tinkerer_pip")
	assert_almost_eq(battle.mana, 15.0, 0.001, "30% of the spawn cost")
	battle.run(15.1)
	assert_eq(battle.board.star_tiles_of(carto.unit_id).size(), 2, "star-lines shift")


func test_dawnbringer_seraph_beam_ramps_and_scorches() -> void:
	var seraph := _unit("sf_dawnbringer_seraph", 0)
	var seraph_handler := seraph.handler
	var target := _enemy(1000000.0, 5.0)
	battle.basic_attack(seraph, target)
	battle.run(2.0)
	assert_almost_eq(seraph_handler.call("ramp_multiplier"), 1.7, 0.05, "+35% a second")
	battle.run(10.0)
	assert_almost_eq(seraph_handler.call("ramp_multiplier"), 3.0, 0.001, "capped at 3x")
	var other := _enemy(1000000.0, 9.0)
	seraph_handler.modify_attack_damage(other, 1.0)
	assert_almost_eq(seraph_handler.call("ramp_multiplier"), 1.0, 0.001, "resets on a new target")
	assert_eq(battle.hazard_count(&"scorch", seraph.unit_id), 0, "no scorch at rank 1")
	var merged := _unit("sf_dawnbringer_seraph", 1, 2)
	battle.basic_attack(merged, target)
	assert_eq(battle.hazard_count(&"scorch", merged.unit_id), 1)
	var hp := other.hp
	other.progress = 5.0
	battle.run(1.0)
	assert_true(hp > other.hp, "scorch burns")
