class_name CardEnemy
extends RefCounted
## An enemy on the card battle's track, with every status effect the 20 card
## abilities can put on it.
##
## Track positions and radii are measured in tiles. Progress 0 is the portal;
## an enemy whose progress reaches the track length has leaked to the core.

const KIND_NORMAL := "normal"
const KIND_ELITE := "elite"
const KIND_MINIBOSS := "miniboss"
const KIND_BOSS := "boss"
## Saboteurs jam a random unit's attack speed every few seconds. They are
## what wards, shields and cleanses protect against.
const KIND_SABOTEUR := "saboteur"

var enemy_id: int = 0
## Which portal route the enemy walks (presentation only).
var lane: int = 0
var kind: String = KIND_NORMAL
var max_hp: float = 100.0
var hp: float = 100.0
var progress: float = 0.0
var base_speed: float = 1.0
var alive: bool = true
var leaked: bool = false
## Seconds until a saboteur jams the board again.
var sabotage_cooldown: float = 0.0

## Poison: one entry per source unit, refreshed rather than stacked.
## Each is {"source_id", "dps", "remaining"}.
var poisons: Array[Dictionary] = []
## Bleed: source unit id -> {"stacks", "dps_per_stack", "remaining"}.
var bleeds: Dictionary = {}
## Slows: {"id", "percent", "remaining"}. Only the strongest applies.
var slows: Array[Dictionary] = []
var stun_remaining: float = 0.0
## Damage-taken amplification from Shell-Spike Volley.
var amp_percent: float = 0.0
var amp_stacks: int = 0
var amp_remaining: float = 0.0
## Discordant Runes: {"source_id", "bonus", "remaining"}.
var runes: Array[Dictionary] = []
## Choir Sigil: id of the unit that marked this enemy (0 = unmarked), and
## how many of its hits have landed since.
var marked_by: int = 0
var sigil_stacks: int = 0

# --- World roster (data/world/world.json) ----------------------------------------
## Roster id ("clockwork_scrapper", "golem_chief"); empty for plain test enemies.
var type_id: String = ""
var display_name: String = ""
## Mana for the kill; below 0 means "use the battle's kill_rewards".
var mana_reward: float = -1.0
## Fraction of every hit ignored (scrap armour, plating).
var armor_percent: float = 0.0
## Damage soaked before hp is touched (Sun-Breaker's barrier).
var barrier_hp: float = 0.0
var barrier_max: float = 0.0
## Below this hp ratio the enemy enrages and moves faster. 0 = never.
var enrage_below: float = 0.0
var enrage_speed_multiplier: float = 1.0
## Shadow Fiend: jumps blink_distance tiles forward every blink_interval s.
var blink_interval: float = 0.0
var blink_distance: float = 0.0
var blink_timer: float = 0.0
## A boss's behaviour script (BossBehavior), or null.
var behavior: RefCounted

# --- Combat profile (world.json "stats", Stage 1 enemy spec) -----------------
## What the enemy is doing, for animation. Its attacks are animation only:
## reaching the gate still costs a heart at once (Luke's choice, 16 Dec 2026).
enum State { WALKING, ATTACKING, STUNNED, DYING }

const ATTACK_MELEE := "melee"
const ATTACK_RANGED := "ranged"
const ATTACK_PULSE := "pulse"
const ATTACK_SLAM := "slam"

## "" (no attack), "melee", "ranged", "pulse" or "slam".
var attack_style: String = ""
## Spec damage. Shown on the enemy's info only; attacks deal no damage.
var attack_damage: float = 0.0
## Tiles before the gate where the enemy starts attacking.
var attack_range: float = 0.0
var attack_interval: float = 1.0
var attack_cooldown: float = 0.0
## True while the gate is within attack_range.
var attacking: bool = false
## Chance (0..1) that a unit's basic attack misses (Rift Creeper).
var evasion: float = 0.0
## Floats over the road (Bell-Wraith). Presentation only.
var hovers: bool = false
## Keeps at least this many tiles behind the front melee ally (Bell-Wraith).
var vanguard_gap: float = 0.0
## Stops for this long the first time the gate comes into range (Spore-Spitter).
var pause_at_range_sec: float = 0.0
var pause_remaining: float = 0.0
var paused_once: bool = false
## Bell pulse: allies within pulse_radius tiles move speed_buff_percent faster.
var pulse_radius: float = 0.0
var speed_buff_percent: float = 0.0
var speed_buff_sec: float = 0.0
## Speed buffs on this enemy: {"percent", "remaining"}. Only the strongest applies.
var speed_buffs: Array[Dictionary] = []


func can_attack() -> bool:
	return not attack_style.is_empty()


func is_melee() -> bool:
	return attack_style == ATTACK_MELEE or attack_style == ATTACK_SLAM


func state() -> State:
	if not alive:
		return State.DYING
	if is_stunned():
		return State.STUNNED
	if attacking:
		return State.ATTACKING
	return State.WALKING


func speed_buff() -> float:
	var strongest := 0.0
	for buff in speed_buffs:
		strongest = maxf(strongest, float(buff["percent"]))
	return strongest


func apply_speed_buff(percent: float, duration: float) -> void:
	if speed_buffs.is_empty():
		speed_buffs.append({"percent": percent, "remaining": duration})
		return
	speed_buffs[0]["percent"] = maxf(float(speed_buffs[0]["percent"]), percent)
	speed_buffs[0]["remaining"] = maxf(float(speed_buffs[0]["remaining"]), duration)


func is_enraged() -> bool:
	return enrage_below > 0.0 and hp_ratio() < enrage_below


func is_boss() -> bool:
	return kind == KIND_BOSS


## Minibosses and bosses: what "miniboss_max_hp_bonus_percent" applies to.
func is_miniboss_or_boss() -> bool:
	return kind == KIND_MINIBOSS or kind == KIND_BOSS


## Elites, minibosses and bosses: what "elite_burst_multiplier" applies to.
func is_elite() -> bool:
	return kind == KIND_ELITE or is_miniboss_or_boss()


func hp_ratio() -> float:
	return hp / maxf(max_hp, 0.001)


func is_stunned() -> bool:
	return stun_remaining > 0.0


func slow_percent() -> float:
	var strongest := 0.0
	for slow in slows:
		strongest = maxf(strongest, float(slow["percent"]))
	return clampf(strongest, 0.0, 0.9)


func current_speed() -> float:
	if is_stunned() or pause_remaining > 0.0:
		return 0.0
	var speed := base_speed * (1.0 - slow_percent()) * (1.0 + speed_buff())
	if is_enraged():
		speed *= enrage_speed_multiplier
	return speed


## Applies a slow or refreshes the same slow id.
func apply_slow(slow_id: String, percent: float, duration: float) -> void:
	for slow in slows:
		if slow["id"] == slow_id:
			slow["percent"] = maxf(float(slow["percent"]), percent)
			slow["remaining"] = maxf(float(slow["remaining"]), duration)
			return
	slows.append({"id": slow_id, "percent": percent, "remaining": duration})


## Stuns (interrupts) the enemy. Returns true when it was moving before, so
## the battle can fire an "enemy stopped" event for craters.
func apply_stun(duration: float) -> bool:
	var was_moving := not is_stunned()
	stun_remaining = maxf(stun_remaining, duration)
	return was_moving


func apply_poison(source_id: int, dps: float, duration: float) -> void:
	for poison in poisons:
		if int(poison["source_id"]) == source_id:
			poison["dps"] = maxf(float(poison["dps"]), dps)
			poison["remaining"] = maxf(float(poison["remaining"]), duration)
			return
	poisons.append({"source_id": source_id, "dps": dps, "remaining": duration})


## Adds one bleed stack from a source, up to max_stacks, and refreshes the
## duration. Returns the new stack count.
func add_bleed_stack(source_id: int, dps_per_stack: float, duration: float, max_stacks: int) -> int:
	var bleed: Dictionary = bleeds.get(source_id, {"stacks": 0, "dps_per_stack": dps_per_stack, "remaining": 0.0})
	bleed["stacks"] = mini(int(bleed["stacks"]) + 1, max_stacks)
	bleed["dps_per_stack"] = dps_per_stack
	bleed["remaining"] = duration
	bleeds[source_id] = bleed
	return int(bleed["stacks"])


func bleed_stacks_from(source_id: int) -> int:
	return int((bleeds.get(source_id, {}) as Dictionary).get("stacks", 0))


## Adds one amplification stack (up to max_stacks) and refreshes it.
func add_amp(percent: float, duration: float, max_stacks: int) -> void:
	amp_percent = maxf(amp_percent, percent)
	amp_stacks = mini(amp_stacks + 1, maxi(max_stacks, 1))
	amp_remaining = maxf(amp_remaining, duration)


func add_rune(source_id: int, bonus: float, duration: float) -> void:
	for rune in runes:
		if int(rune["source_id"]) == source_id:
			rune["bonus"] = maxf(float(rune["bonus"]), bonus)
			rune["remaining"] = maxf(float(rune["remaining"]), duration)
			return
	runes.append({"source_id": source_id, "bonus": bonus, "remaining": duration})


## Multiplier for damage from `attacker_id`: amplification always counts; a
## rune only counts for units other than the one that placed it.
func damage_taken_multiplier(attacker_id: int) -> float:
	var mult := 1.0 + amp_percent * amp_stacks
	var rune_bonus := 0.0
	for rune in runes:
		if int(rune["source_id"]) != attacker_id:
			rune_bonus = maxf(rune_bonus, float(rune["bonus"]))
	return mult * (1.0 + rune_bonus)


## Damage over time due this step, per source unit id: {source_id: damage}.
func collect_dot(delta: float) -> Dictionary:
	var due := {}
	for poison in poisons:
		var id := int(poison["source_id"])
		due[id] = float(due.get(id, 0.0)) + float(poison["dps"]) * delta
	for id: Variant in bleeds.keys():
		var bleed: Dictionary = bleeds[id]
		due[id] = float(due.get(id, 0.0)) + float(bleed["dps_per_stack"]) * int(bleed["stacks"]) * delta
	return due


## Counts every timed status down and drops what expired.
func tick_statuses(delta: float) -> void:
	stun_remaining = maxf(stun_remaining - delta, 0.0)
	pause_remaining = maxf(pause_remaining - delta, 0.0)
	for list: Array[Dictionary] in [poisons, slows, runes, speed_buffs]:
		for i in range(list.size() - 1, -1, -1):
			list[i]["remaining"] = float(list[i]["remaining"]) - delta
			if float(list[i]["remaining"]) <= 0.0:
				list.remove_at(i)
	for id: Variant in bleeds.keys():
		var bleed: Dictionary = bleeds[id]
		bleed["remaining"] = float(bleed["remaining"]) - delta
		if float(bleed["remaining"]) <= 0.0:
			bleeds.erase(id)
	if amp_remaining > 0.0:
		amp_remaining -= delta
		if amp_remaining <= 0.0:
			amp_stacks = 0
			amp_percent = 0.0
