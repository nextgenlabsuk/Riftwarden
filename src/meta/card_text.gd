class_name CardText
extends RefCounted
## Player-facing ability and merge bonus descriptions for the 20 cards.
## Numbers are filled from the card's JSON, so text stays right when values
## are retuned. {key} is a number, {key%} the same number as a percentage.

const ABILITY: Dictionary = {
	"ig_tinkerer_pip": "Every {interval_sec}s, tunes up a random ally: +{attack_speed_bonus%} attack speed for {duration_sec}s.",
	"ig_bellows_brute": "Every {attack_threshold}th attack vents steam: {steam_damage_multiplier}x damage to enemies within {cone_radius} tiles of the target ({cone_angle_deg}° cone).",
	"ig_coil_weaver": "Every {interval_sec}s, tethers itself to {linked_tiles} nearby tiles for {arc_duration_sec}s. Each tethered tile zaps an enemy for {tick_damage} damage a second and slows it {slow_percent%}.",
	"ig_clockwork_sentinel": "Every {attack_threshold}th beat slams the target for {slam_damage_multiplier}x damage with +{slam_bonus_crit_chance%} crit chance.",
	"ig_aether_dreadnought": "Hits leave a crater for {crater_duration_sec}s. When an enemy inside stops or dies, it blows up for {crater_damage} damage in {blast_radius} tiles.",
	"vw_sporeling": "Each hit pops a puffball: enemies within {aoe_radius} tile take {poison_dps} poison a second for {poison_duration_sec}s and are slowed {slow_percent%}.",
	"vw_bramble_hound": "Every {cooldown_sec}s, lunges for {lunge_damage_multiplier}x damage and adds a bleed stack ({bleed_dps_per_stack} damage a second each, up to {max_bleed_stacks} stacks, {bleed_duration_sec}s).",
	"vw_mycelium_sage": "Every {interval_sec}s, makes {base_mana} Mana, plus {bonus_mana_per_wilds_unit} for each other Verdant Wilds unit on the board.",
	"vw_thornback_pangolin": "Every {interval_sec}s, shreds the strongest enemy: it takes +{damage_taken_amplification%} damage from everything for {debuff_duration_sec}s ({max_stacks} stack).",
	"vw_sylvan_archdruid": "Adjacent allies deal +{adjacent_damage_bonus%} damage. Every {interval_sec}s, the lowest-rank ally gets a bark shield for {shield_duration_sec}s that blocks one jam.",
	"ac_bellringer": "Every {interval_sec}s, tolls around the front enemy: everything within {wave_radius} tiles is interrupted for {interrupt_duration_sec}s.",
	"ac_hex_scribe": "Every {interval_sec}s, runes the {targets_per_cast} strongest enemy for {rune_duration_sec}s: other units deal +{cross_unit_bonus_damage%} damage to it.",
	"ac_hollow_cantor": "Each attack adds resonance. At {stacks_required} stacks it bursts for {burst_damage} damage within {burst_radius} tiles of the target.",
	"ac_rift_shepherd": "When two Rift Shepherds merge, the front enemy (not bosses) is pulled {pull_distance_tiles} tiles back along the track.",
	"ac_vespers_sovereign": "Marks the enemy with the most HP and focuses it. Each hit adds +{bonus_damage_per_hit_stack} damage; the mark is executed below {execute_threshold_percent%} HP.",
	"sf_censer_bearer": "Every {interval_sec}s, cleanses {cleanse_count} debuff from each adjacent ally.",
	"sf_dawn_lancer": "Each hit pierces {pierce_targets} enemy behind the target for {pierce_damage_ratio%} damage.",
	"sf_aegis_warden": "Every {interval_sec}s, wards the adjacent tiles: each ward negates {negate_debuff_charges} jam on the unit standing there.",
	"sf_solar_cartographer": "Charts {marked_tiles} star-line tiles that move every {shift_interval_sec}s. A merge on a star-line refunds {mana_refund_percent%} of the summon cost.",
	"sf_dawnbringer_seraph": "Channels a {beam_width}-tile beam. Damage ramps +{ramp_per_sec_on_same_target%} a second on the same target, up to {max_ramp_multiplier}x.",
}

const MERGE_BONUS: Dictionary = {
	"ig_tinkerer_pip": "Tune-ups give +{attack_speed_bonus_add%} more speed and have a {cleanse_minor_debuff_chance%} chance to cleanse a jam.",
	"ig_bellows_brute": "Vents every {attack_threshold_override}th attack with an {cone_angle_deg}° cone.",
	"ig_coil_weaver": "Tethers last {arc_duration_add_sec}s longer. From rank {min_rank_for_stun}, each tile's first zap stuns for {high_rank_micro_stun_sec}s.",
	"ig_clockwork_sentinel": "Slams deal +{slam_damage_multiplier_add}x more and splash {splash_damage_ratio%} within {splash_radius} tiles.",
	"ig_aether_dreadnought": "Blast radius +{blast_radius_add} tiles, and minibosses and bosses also lose {miniboss_max_hp_bonus_percent%} of max HP.",
	"vw_sporeling": "The puffball bounces {bounce_count} time to an enemy within {bounce_range} tiles.",
	"vw_bramble_hound": "Up to {max_bleed_stacks_add} more bleed stacks and a {cooldown_reduction_sec}s shorter cooldown.",
	"vw_mycelium_sage": "+{base_mana_add} base Mana and a {extra_pulse_chance%} chance of a second pulse.",
	"vw_thornback_pangolin": "Shred lasts {debuff_duration_add_sec}s longer and stacks {max_stacks_override} times.",
	"vw_sylvan_archdruid": "When a bark shield breaks, that ally gets +{post_break_attack_speed_bonus%} attack speed for {post_break_duration_sec}s.",
	"ac_bellringer": "Toll radius +{wave_radius_add} tiles and interrupts {interrupt_duration_add_sec}s longer.",
	"ac_hex_scribe": "Runes {targets_per_cast_override} enemies and last {rune_duration_add_sec}s longer.",
	"ac_hollow_cantor": "Bursts at {stacks_required_override} stacks and deals {elite_burst_multiplier}x to elites and bosses.",
	"ac_rift_shepherd": "Pulls {pull_distance_add_tiles} tiles further, and pulls on its own every {passive_cooldown_sec}s.",
	"ac_vespers_sovereign": "Re-marks after {retarget_delay_sec}s and gains {mana_on_kill} Mana for each marked kill.",
	"sf_censer_bearer": "Cleanses {interval_reduction_sec}s sooner and gives adjacent allies +{flat_damage_buff} damage for {buff_duration_sec}s.",
	"sf_dawn_lancer": "Pierce deals {pierce_damage_ratio_override%} damage, and +{boss_crit_chance_bonus%} crit chance against bosses.",
	"sf_aegis_warden": "Wards {interval_reduction_sec}s sooner, and a used ward fires a {counter_bolt_damage}-damage counter-bolt at the saboteur.",
	"sf_solar_cartographer": "Refunds +{mana_refund_percent_add%} more and star-lines move {shift_interval_reduction_sec}s sooner.",
	"sf_dawnbringer_seraph": "Ramps {ramp_speed_multiplier}x faster and leaves scorch that burns {scorch_trail_dps} a second for {scorch_trail_duration_sec}s.",
}


static func ability_text(card: Dictionary) -> String:
	var ability: Dictionary = card.get("ability", {})
	var values := {}
	for key: Variant in ability.keys():
		values[key] = ability[key]
	var params: Dictionary = ability.get("params", {})
	for key: Variant in params.keys():
		values[key] = params[key]
	return _fill(str(ABILITY.get(str(card.get("id", "")), "")), values)


static func merge_bonus_text(card: Dictionary) -> String:
	var ability: Dictionary = card.get("ability", {})
	var bonus: Dictionary = ability.get("merge_bonus", {})
	return _fill(str(MERGE_BONUS.get(str(card.get("id", "")), "")), bonus)


## Formats a number for display: 6.0 -> "6", 1.5 -> "1.5", 0.35 -> "0.35".
static func number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return String.num(value, 2).rstrip("0").rstrip(".")


static func _fill(template: String, values: Dictionary) -> String:
	var out := template
	for key: Variant in values.keys():
		var value: Variant = values[key]
		if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
			out = out.replace("{%s%%}" % str(key), "%s%%" % number(float(value) * 100.0))
			out = out.replace("{%s}" % str(key), number(float(value)))
		else:
			out = out.replace("{%s}" % str(key), str(value))
	return out


const LORE_PATH := "res://data/cards/card_lore.json"
static var _lore: Dictionary = {}


## Short lore line for the inspector (data/cards/card_lore.json, a custom
## addition), or "" when there is none.
static func lore(card_id: String) -> String:
	if _lore.is_empty():
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(LORE_PATH)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			_lore = (json.data as Dictionary).get("lore", {}) as Dictionary
		if _lore.is_empty():
			_lore = {"": ""}  # don't retry every call
	return str(_lore.get(card_id, ""))
