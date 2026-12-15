class_name QuestBoard
extends RefCounted
## Daily and weekly quests tied to card mechanics. Progress lives in the
## PlayerProfile; watch(battle) connects a CardBattle so its events count.
## Daily quests reset each day, weekly ones each ISO week.
## [Custom addition] The quest list and rewards are placeholders to tune.

const DAILY := "daily"
const WEEKLY := "weekly"

## Each quest: id, period, title, the event it counts, goal, rewards.
const QUESTS: Array[Dictionary] = [
	{"id": "d_craters", "period": DAILY, "title": "Detonate 10 Scorched Craters", "event": "crater_detonated", "goal": 10, "gold": 150, "gems": 0},
	{"id": "d_starlines", "period": DAILY, "title": "Merge 15 units on Star-Lines", "event": "star_line_merge", "goal": 15, "gold": 150, "gems": 0},
	{"id": "d_summons", "period": DAILY, "title": "Summon 40 units", "event": "unit_summoned", "goal": 40, "gold": 100, "gems": 0},
	{"id": "d_bleed", "period": DAILY, "title": "Stack 60 Bleeds with Bramble Hounds", "event": "bleed_stack", "goal": 60, "gold": 120, "gems": 0},
	{"id": "w_merges", "period": WEEKLY, "title": "Merge 150 units", "event": "unit_merged", "goal": 150, "gold": 400, "gems": 20},
	{"id": "w_executes", "period": WEEKLY, "title": "Execute 20 marked enemies with Vespers Sovereign", "event": "sigil_execute", "goal": 20, "gold": 300, "gems": 25},
	{"id": "w_rank5", "period": WEEKLY, "title": "Reach Rank 5 with any unit 5 times", "event": "rank5_reached", "goal": 5, "gold": 300, "gems": 30},
	{"id": "w_wards", "period": WEEKLY, "title": "Block 25 jams with wards or shields", "event": "jam_blocked", "goal": 25, "gold": 350, "gems": 20},
]

var profile: PlayerProfile


func _init(player: PlayerProfile) -> void:
	profile = player


static func day_key(unix_time: float) -> String:
	return Time.get_date_string_from_unix_time(int(unix_time))


## Monday of the week, so a week runs Monday to Sunday.
static func week_key(unix_time: float) -> String:
	var weekday := int(Time.get_date_dict_from_unix_time(int(unix_time))["weekday"])  # 0 = Sunday
	var days_since_monday := (weekday + 6) % 7
	return Time.get_date_string_from_unix_time(int(unix_time) - days_since_monday * 86400)


## Clears progress from a past day or week.
func refresh(unix_time: float = Time.get_unix_time_from_system()) -> void:
	var day := day_key(unix_time)
	var week := week_key(unix_time)
	if profile.quest_day != day:
		_reset(DAILY)
		profile.quest_day = day
	if profile.quest_week != week:
		_reset(WEEKLY)
		profile.quest_week = week


func _reset(period: String) -> void:
	for quest in QUESTS:
		if quest["period"] == period:
			profile.quest_progress.erase(quest["id"])
			var claimed := profile.quests_claimed.find(str(quest["id"]))
			if claimed >= 0:
				profile.quests_claimed.remove_at(claimed)


func quests(period: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for quest in QUESTS:
		if quest["period"] == period:
			out.append(quest)
	return out


func progress(quest_id: String) -> int:
	return int(profile.quest_progress.get(quest_id, 0))


func goal(quest_id: String) -> int:
	return int(_quest(quest_id).get("goal", 1))


func is_complete(quest_id: String) -> bool:
	return progress(quest_id) >= goal(quest_id)


func is_claimed(quest_id: String) -> bool:
	return profile.quests_claimed.has(quest_id)


## Counts an event towards every quest that tracks it.
func record(event: String, amount: int = 1) -> void:
	for quest in QUESTS:
		if quest["event"] == event:
			var id := str(quest["id"])
			profile.quest_progress[id] = mini(progress(id) + amount, int(quest["goal"]))
	profile.changed.emit()


## Pays out a completed quest once. Returns false if not complete or claimed.
func claim(quest_id: String) -> bool:
	if not is_complete(quest_id) or is_claimed(quest_id):
		return false
	var quest := _quest(quest_id)
	profile.quests_claimed.append(quest_id)
	profile.add_currency(int(quest["gold"]), int(quest["gems"]))
	return true


## Connects a battle's events to quest progress.
func watch(battle: CardBattle) -> void:
	battle.hazard_detonated.connect(func(hazard: Dictionary) -> void:
		if hazard["kind"] == &"crater":
			record("crater_detonated"))
	battle.unit_added.connect(func(unit: CardUnit) -> void:
		if unit.merge_rank == 1:
			record("unit_summoned")
		elif unit.merge_rank == 5:
			record("rank5_reached"))
	# Weak, so the battle's own signal doesn't keep the battle alive.
	var battle_ref: WeakRef = weakref(battle)
	battle.units_merged.connect(func(result: CardUnit, _from: int) -> void:
		record("unit_merged")
		var live := battle_ref.get_ref() as CardBattle
		if live != null and live.board.star_tiles.has(result.tile_index):
			record("star_line_merge"))
	battle.ability_fired.connect(func(unit: CardUnit, _ability: String, detail: String) -> void:
		if unit.card_id == "vw_bramble_hound" and detail.begins_with("bleed"):
			record("bleed_stack")
		elif unit.card_id == "ac_vespers_sovereign" and detail.begins_with("execute"):
			record("sigil_execute"))
	battle.ward_broken.connect(func(_tile: int) -> void: record("jam_blocked"))
	battle.shield_broken.connect(func(_holder: CardUnit) -> void: record("jam_blocked"))


func _quest(quest_id: String) -> Dictionary:
	for quest in QUESTS:
		if quest["id"] == quest_id:
			return quest
	return {}
