extends TestCase
## World stages, enemy roster, boss behaviours, wave plans and trophy
## progression from data/world/world.json.

var registry: CardRegistry
var world: WorldData
var battle: CardBattle


func before_each() -> void:
	registry = CardRegistry.load_default()
	world = WorldData.load_default()
	battle = CardBattle.new(registry, ["ig_tinkerer_pip"], 11)


## Spawns a roster enemy (or boss) standing still at `progress`.
func _spawn(id: String, base_hp: float = 1000.0, progress: float = 5.0) -> CardEnemy:
	var enemy := WorldEnemies.spawn(world, battle, id, base_hp, 0.0)
	enemy.progress = progress
	return enemy


func _unit(card_id: String, tile: int, rank: int = 1) -> CardUnit:
	var unit := battle.add_unit(card_id, tile, rank)
	unit.stats.crit_chance = 0.0
	return unit


# --- Data ----------------------------------------------------------------------

func test_shipped_world_file_is_valid() -> void:
	assert_true(world.is_valid(), "; ".join(world.errors))
	assert_eq(world.game_title, "Aetheria: Clash of Factions")
	assert_eq(world.factions.size(), 4)
	assert_eq(world.stages.size(), 5)
	assert_eq(world.enemies_of_tier("minion").size(), 8, "4 roster minions + 4 Stage 1 spec enemies")
	assert_eq(world.enemies_of_tier("miniboss").size(), 5, "4 roster minibosses + Rust Juggernaut")
	assert_eq(world.boss_ids().size(), 4)


func test_every_card_faction_has_a_world_faction() -> void:
	for id in registry.all_ids():
		var faction := str(registry.get_card(id)["faction"])
		assert_false(world.faction_for_card_faction(faction).is_empty(), faction)
	assert_eq(str(world.faction_for_card_faction("Sunforged")["homeland"]), "Dawnspire")


func test_stage_thresholds_follow_the_brief() -> void:
	var expected := {0: "shattered_crossing", 199: "shattered_crossing", 200: "cogspire_foundries",
			499: "cogspire_foundries", 500: "sporewood_thicket", 1000: "abyssal_vaults",
			1799: "abyssal_vaults", 1800: "dawnspire_citadel", 9000: "dawnspire_citadel"}
	for trophies: int in expected:
		assert_eq(str(world.stage_for_trophies(trophies)["id"]), str(expected[trophies]), "at %d" % trophies)
	assert_eq(world.next_stage_threshold(250), 500)
	assert_eq(world.next_stage_threshold(2000), -1)
	assert_almost_eq(world.stage_progress(350), 0.5, 0.001)
	assert_almost_eq(world.stage_progress(5000), 1.0, 0.001)


func test_validator_reports_broken_data() -> void:
	var data := JSON.parse_string(FileAccess.get_file_as_string(WorldData.DEFAULT_PATH)) as Dictionary
	var stages := data["stages"] as Array
	(stages[0] as Dictionary)["bosses"] = {"15": "no_such_boss", "30": "golem_chief"}
	(stages[1] as Dictionary)["trophy_max"] = 450
	((stages[2] as Dictionary)["minion_pool"] as Array).append({"enemy": "steam_juggernaut", "weight": 1})
	((data["bosses"] as Array)[0] as Dictionary)["behavior"] = {"type": "dance"}
	var broken := WorldData.new()
	broken.load_data(data)
	var text := "\n".join(broken.errors)
	assert_true(text.contains("no valid boss for wave 15"), text)
	assert_true(text.contains("trophy_max should be 499"), text)
	assert_true(text.contains("unknown minion"), text)
	assert_true(text.contains("unknown behavior type"), text)


# --- Waves ---------------------------------------------------------------------

func test_waves_have_bosses_on_15_and_30_and_minibosses_on_rotation() -> void:
	var runner := CardWaveRunner.new(battle, world, "sporewood_thicket")
	assert_eq(runner.wave_count, 30)
	assert_eq(runner.plan(15).back()["enemy"], "great_corruptor")
	assert_eq(runner.plan(30).back()["enemy"], "gloom_weaver")
	assert_eq(runner.plan(5).back()["enemy"], "thornback_grizzly")
	assert_eq(runner.plan(20).back()["enemy"], "shadow_fiend")
	for number: int in [1, 2, 7, 14]:
		var last := str(runner.plan(number).back()["enemy"])
		assert_eq(str(world.get_enemy(last)["tier"]), "minion", "wave %d has no miniboss or boss" % number)


func test_wave_plans_are_deterministic_and_respect_from_wave() -> void:
	var runner := CardWaveRunner.new(battle, world, "cogspire_foundries")
	assert_eq(runner.plan(9), runner.plan(9))
	for entry in runner.plan(1):
		assert_false(["bramble_boar", "void_beetle"].has(str(entry["enemy"])), "wave 1 has no from_wave 2+ minions")
	assert_eq(runner.plan(1).size(), 6)
	assert_eq(runner.plan(30).size(), 6 + 14 + 1, "6 + 0.5 per wave, plus the boss")


func test_stage_difficulty_scales_wave_hp() -> void:
	var first := CardWaveRunner.new(battle, world, "shattered_crossing")
	var last := CardWaveRunner.new(battle, world, "dawnspire_citadel")
	assert_almost_eq(first.wave_hp(1), 70.0, 0.01)
	assert_almost_eq(first.wave_hp(2), 70.0 * 1.14, 0.01)
	assert_almost_eq(last.wave_hp(1), 70.0 * 3.2, 0.01)
	assert_true(last.wave_speed() > first.wave_speed())


func test_runner_spawns_named_roster_enemies() -> void:
	var runner := CardWaveRunner.new(battle, world, "cogspire_foundries")
	var spawned: Array[CardEnemy] = []
	battle.enemy_spawned.connect(func(enemy: CardEnemy) -> void: spawned.append(enemy))
	runner.begin_now()
	for i in 30:
		runner.step(0.5)
	assert_eq(spawned.size(), 6)
	for enemy in spawned:
		assert_false(enemy.display_name.is_empty())
		assert_true(enemy.mana_reward >= 10.0)


func test_kills_pay_each_enemys_mana_reward() -> void:
	var beetle := _spawn("void_beetle", 10.0)
	battle.mana = 0.0
	battle.deal_damage(beetle, 1000.0, null)
	assert_almost_eq(battle.mana, 15.0, 0.001)
	var chief := _spawn("golem_chief", 1.0)
	battle.deal_damage(chief, 1.0e6, null)
	assert_almost_eq(battle.mana, 165.0, 0.001)


# --- Enemy traits --------------------------------------------------------------

func test_armor_and_barrier_reduce_damage() -> void:
	var scrapper := _spawn("clockwork_scrapper", 1000.0)
	assert_almost_eq(battle.deal_damage(scrapper, 100.0, null), 90.0, 0.001)
	var breaker := _spawn("sun_breaker", 100.0)
	assert_almost_eq(breaker.barrier_hp, 210.0, 0.001, "30% of 700 hp")
	assert_almost_eq(battle.deal_damage(breaker, 200.0, null), 0.0, 0.001)
	assert_almost_eq(battle.deal_damage(breaker, 60.0, null), 50.0, 0.001, "10 left in the barrier")


func test_enrage_and_blink_move_enemies_faster() -> void:
	var boar := _spawn("bramble_boar", 100.0)
	boar.base_speed = 1.0
	assert_almost_eq(boar.current_speed(), 1.0, 0.001)
	boar.hp = boar.max_hp * 0.4
	assert_almost_eq(boar.current_speed(), 1.6, 0.001)
	var fiend := _spawn("shadow_fiend", 100.0, 1.0)
	battle.run(6.05)
	assert_almost_eq(fiend.progress, 3.0, 0.05, "one 2-tile blink after 6 s")


# --- Bosses --------------------------------------------------------------------

func test_golem_chief_stuns_tiles_and_wards_block_it() -> void:
	var stunned_events: Array = []
	battle.tiles_stunned.connect(func(tiles: PackedInt32Array, _boss: CardEnemy) -> void: stunned_events.append(tiles))
	var left := _unit("ig_clockwork_sentinel", 0)
	var right := _unit("ig_clockwork_sentinel", 4)
	var chief := _spawn("golem_chief", 1.0e6)
	battle.board.add_ward(4, 1, 999)
	(chief.behavior as TimedBossBehavior).timer = 0.0
	battle.step(CardBattle.STEP)
	assert_eq(stunned_events.size(), 1)
	assert_true(battle.board.is_tile_stunned(0))
	assert_false(battle.board.is_tile_stunned(4), "the ward took the stun")
	assert_eq(battle.board.ward_charges(4), 0)
	var before_left := left.total_attacks
	var before_right := right.total_attacks
	battle.run(2.0)
	assert_eq(left.total_attacks, before_left, "a stunned unit does not attack")
	assert_true(right.total_attacks > before_right)
	battle.run(1.0)
	assert_false(battle.board.is_tile_stunned(0), "the stun wears off")


func test_gloom_weaver_webs_slow_units_and_block_summons() -> void:
	var unit := _unit("ig_clockwork_sentinel", 0)
	var weaver := _spawn("gloom_weaver", 1.0e6)
	var behavior := weaver.behavior as TimedBossBehavior
	var normal_speed := unit.effective_attack_speed()
	battle.board.add_web(0, 8.0, 0.4, true)
	battle.step(CardBattle.STEP)
	assert_almost_eq(unit.effective_attack_speed(), normal_speed * 0.4, 0.001)
	for tile in range(1, CardBoard.tile_count()):
		battle.board.add_web(tile, 8.0, 0.4, true)
	battle.mana = 100.0
	assert_null(battle.try_spawn())
	assert_eq(battle.last_error, "Webs cover every free tile.")
	battle.board.webs.erase(7)
	assert_eq(battle.try_spawn().tile_index, 7, "summon only uses unwebbed tiles")
	battle.board.webs.clear()
	behavior.timer = 0.0
	battle.step(CardBattle.STEP)
	assert_eq(battle.board.webs.size(), 3)


func test_great_corruptor_heals_when_enemies_die_nearby() -> void:
	var corruptor := _spawn("great_corruptor", 100.0, 5.0)
	corruptor.hp = corruptor.max_hp * 0.5
	var near := _spawn("spore_goblin", 1.0, 7.0)
	var far := _spawn("spore_goblin", 1.0, 15.0)
	battle.deal_damage(far, 100.0, null)
	assert_almost_eq(corruptor.hp_ratio(), 0.5, 0.0001, "too far away to feed on")
	battle.deal_damage(near, 100.0, null)
	assert_almost_eq(corruptor.hp_ratio(), 0.56, 0.0001)


func test_sunstone_goliath_absorbs_pierce_and_small_hits() -> void:
	var goliath := _spawn("sunstone_goliath", 1000.0, 5.0)  # 20,000 hp; threshold 200
	assert_almost_eq(battle.deal_damage(goliath, 500.0, null, false, 0.0, 0, &"pierce"), 0.0, 0.001)
	assert_almost_eq(battle.deal_damage(goliath, 100.0, null), 35.0, 0.001, "a small hit is cut")
	assert_almost_eq(battle.deal_damage(goliath, 400.0, null), 400.0, 0.001, "a burst hit lands in full")
	var lancer := _unit("sf_dawn_lancer", 0)
	var front := _spawn("clockwork_scrapper", 1.0e6, 9.0)
	var hp_before := goliath.hp
	lancer.handler.on_hit(front, 1000.0)
	assert_almost_eq(goliath.hp, hp_before, 0.001, "Dawn Lancer's pierce is absorbed")


# --- Progression ---------------------------------------------------------------

func test_trophies_unlock_stages_once_and_pay_rewards() -> void:
	var profile := PlayerProfile.create_new(registry)
	var gold := profile.gold
	var unlocked := profile.add_trophies(520)
	assert_eq(unlocked.size(), 2)
	assert_eq(str(unlocked[1]["id"]), "sporewood_thicket")
	assert_eq(profile.gold, gold + 300 + 500)
	assert_eq(str(profile.current_stage()["id"]), "sporewood_thicket")
	assert_eq(profile.add_trophies(-100).size(), 0)
	assert_eq(str(profile.current_stage()["id"]), "cogspire_foundries")
	assert_eq(profile.add_trophies(100).size(), 0, "no second reward")
	var copy := PlayerProfile.from_dict(profile.to_dict(), registry)
	assert_eq(copy.highest_stage, 2)
	assert_eq(PlayerProfile.ARENAS.size(), 5)
	assert_eq(str(PlayerProfile.ARENAS[4]["id"]), "dawnspire_citadel")
	assert_eq(int(PlayerProfile.ARENAS[4]["trophies"]), 1800)


func test_win_gold_grows_with_stage() -> void:
	assert_eq(world.win_gold(world.get_stage("shattered_crossing")), 120)
	assert_eq(world.win_gold(world.get_stage("dawnspire_citadel")), 280)
	assert_eq(world.win_trophies(), 30)
	assert_eq(world.loss_trophies(), -10)
