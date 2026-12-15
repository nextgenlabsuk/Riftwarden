class_name UnitLook
extends RefCounted
## The visual profile of each of the 20 cards in character_cards.json:
## which procedural figure UnitRig builds, its palette, its idle loop, how
## its basic attack and its ability look, and the attack timings for
## UnitAnimState. Presentation only: no gameplay numbers live here.
##
## Keys are the card ids exactly as written in the JSON.
##
## figure   UnitRig builder (one per card)
## idle     idle loop style
## pose     attack pose (throw, pump, zap, swing, thrust, lob, lunge, recoil,
##          channel, cast, toll, quill, croon)
## attack   CardVfx kind for each basic attack
## ability  CardVfx kind when the ability fires
## colors   [primary, secondary, accent, fx]
## timing   [windup, strike, recover] in seconds
## channel  true if the basic attack is one continuous beam

const LOOKS: Dictionary = {
	# --- Iron & Gear --------------------------------------------------------
	"ig_tinkerer_pip": {
		"figure": "gnome", "idle": "tinker", "pose": "throw",
		"attack": "wrench_toss", "ability": "wrench_buff",
		"colors": [Color(0.42, 0.5, 0.62), Color(0.85, 0.55, 0.25), Color(0.95, 0.85, 0.55), Color(1.0, 0.8, 0.35)],
		"timing": [0.12, 0.06, 0.2],
	},
	"ig_bellows_brute": {
		"figure": "brute", "idle": "smoke", "pose": "pump",
		"attack": "steam_puff", "ability": "steam_cone",
		"colors": [Color(0.55, 0.36, 0.24), Color(0.3, 0.3, 0.34), Color(1.0, 0.55, 0.15), Color(1.0, 0.55, 0.18)],
		"timing": [0.18, 0.1, 0.25],
	},
	"ig_coil_weaver": {
		"figure": "weaver", "idle": "crackle", "pose": "zap",
		"attack": "lightning_arc", "ability": "lightning_web",
		"colors": [Color(0.72, 0.45, 0.25), Color(0.25, 0.28, 0.35), Color(0.45, 0.85, 1.0), Color(0.5, 0.85, 1.0)],
		"timing": [0.1, 0.08, 0.18],
	},
	"ig_clockwork_sentinel": {
		"figure": "sentinel", "idle": "sway", "pose": "swing",
		"attack": "pendulum_slash", "ability": "pendulum_slam",
		"colors": [Color(0.78, 0.62, 0.3), Color(0.35, 0.3, 0.26), Color(0.95, 0.92, 0.8), Color(1.0, 0.82, 0.3)],
		"timing": [0.16, 0.1, 0.24],
	},
	"ig_aether_dreadnought": {
		"figure": "dreadnought", "idle": "hover", "pose": "recoil",
		"attack": "cannon_volley", "ability": "crater_blast",
		"colors": [Color(0.38, 0.4, 0.46), Color(0.7, 0.55, 0.3), Color(0.55, 0.9, 1.0), Color(1.0, 0.5, 0.2)],
		"timing": [0.22, 0.1, 0.35],
	},
	# --- Verdant Wilds ------------------------------------------------------
	"vw_sporeling": {
		"figure": "sporeling", "idle": "bounce", "pose": "lob",
		"attack": "puffball", "ability": "poison_cloud",
		"colors": [Color(0.62, 0.85, 0.4), Color(0.95, 0.9, 0.75), Color(0.85, 1.0, 0.5), Color(0.55, 0.95, 0.35)],
		"timing": [0.12, 0.06, 0.2],
	},
	"vw_bramble_hound": {
		"figure": "hound", "idle": "sniff", "pose": "lunge",
		"attack": "claw_swipe", "ability": "claw_lunge",
		"colors": [Color(0.35, 0.5, 0.25), Color(0.5, 0.32, 0.2), Color(0.85, 0.25, 0.3), Color(0.9, 0.3, 0.3)],
		"timing": [0.1, 0.08, 0.22],
	},
	"vw_mycelium_sage": {
		"figure": "sage", "idle": "sway", "pose": "cast",
		"attack": "spore_seed", "ability": "root_glow",
		"colors": [Color(0.55, 0.4, 0.6), Color(0.9, 0.85, 0.7), Color(0.6, 1.0, 0.8), Color(0.6, 1.0, 0.75)],
		"timing": [0.14, 0.06, 0.22],
	},
	"vw_thornback_pangolin": {
		"figure": "pangolin", "idle": "sniff", "pose": "recoil",
		"attack": "quill", "ability": "quill_volley",
		"colors": [Color(0.55, 0.45, 0.3), Color(0.35, 0.55, 0.25), Color(0.9, 0.85, 0.55), Color(0.75, 0.9, 0.4)],
		"timing": [0.12, 0.06, 0.2],
	},
	"vw_sylvan_archdruid": {
		"figure": "druid", "idle": "channel", "pose": "cast",
		"attack": "leaf_bolt", "ability": "bark_shield",
		"colors": [Color(0.3, 0.5, 0.25), Color(0.5, 0.35, 0.2), Color(0.7, 1.0, 0.5), Color(0.55, 1.0, 0.45)],
		"timing": [0.14, 0.06, 0.24],
	},
	# --- Abyssal Choir ------------------------------------------------------
	"ac_bellringer": {
		"figure": "bellringer", "idle": "ring", "pose": "toll",
		"attack": "sound_ring", "ability": "toll_wave",
		"colors": [Color(0.3, 0.25, 0.45), Color(0.8, 0.55, 0.25), Color(0.9, 0.7, 0.35), Color(0.95, 0.75, 0.4)],
		"timing": [0.14, 0.08, 0.22],
	},
	"ac_hex_scribe": {
		"figure": "scribe", "idle": "write", "pose": "quill",
		"attack": "rune_bolt", "ability": "rune_stamp",
		"colors": [Color(0.25, 0.2, 0.38), Color(0.85, 0.8, 0.65), Color(0.85, 0.45, 1.0), Color(0.8, 0.4, 1.0)],
		"timing": [0.12, 0.06, 0.2],
	},
	"ac_hollow_cantor": {
		"figure": "cantor", "idle": "channel", "pose": "croon",
		"attack": "sonic_wave", "ability": "resonance_burst",
		"colors": [Color(0.18, 0.16, 0.28), Color(0.55, 0.5, 0.7), Color(0.6, 0.85, 1.0), Color(0.6, 0.7, 1.0)],
		"timing": [0.08, 0.06, 0.14],
	},
	"ac_rift_shepherd": {
		"figure": "shepherd", "idle": "sway", "pose": "cast",
		"attack": "void_orb", "ability": "shadow_pocket",
		"colors": [Color(0.22, 0.18, 0.32), Color(0.5, 0.4, 0.3), Color(0.7, 0.35, 1.0), Color(0.65, 0.3, 1.0)],
		"timing": [0.14, 0.06, 0.22],
	},
	"ac_vespers_sovereign": {
		"figure": "sovereign", "idle": "channel", "pose": "cast",
		"attack": "sigil_bolt", "ability": "choir_sigil",
		"colors": [Color(0.3, 0.12, 0.3), Color(0.85, 0.7, 0.35), Color(1.0, 0.35, 0.6), Color(1.0, 0.35, 0.65)],
		"timing": [0.16, 0.08, 0.24],
	},
	# --- Sunforged ----------------------------------------------------------
	"sf_censer_bearer": {
		"figure": "censer", "idle": "ring", "pose": "toll",
		"attack": "ember", "ability": "incense_ring",
		"colors": [Color(0.92, 0.88, 0.78), Color(0.85, 0.65, 0.3), Color(1.0, 0.8, 0.45), Color(1.0, 0.85, 0.5)],
		"timing": [0.12, 0.06, 0.2],
	},
	"sf_dawn_lancer": {
		"figure": "lancer", "idle": "breathe", "pose": "thrust",
		"attack": "sun_lance", "ability": "sun_lance",
		"colors": [Color(0.95, 0.85, 0.6), Color(0.75, 0.55, 0.25), Color(1.0, 0.9, 0.35), Color(1.0, 0.88, 0.3)],
		"timing": [0.16, 0.12, 0.24],
	},
	"sf_aegis_warden": {
		"figure": "aegis", "idle": "breathe", "pose": "cast",
		"attack": "golden_bolt", "ability": "ward_shimmer",
		"colors": [Color(0.85, 0.75, 0.5), Color(0.4, 0.55, 0.8), Color(1.0, 0.92, 0.6), Color(1.0, 0.9, 0.5)],
		"timing": [0.12, 0.06, 0.22],
	},
	"sf_solar_cartographer": {
		"figure": "cartographer", "idle": "write", "pose": "cast",
		"attack": "star_dart", "ability": "star_chart",
		"colors": [Color(0.25, 0.3, 0.55), Color(0.92, 0.85, 0.65), Color(1.0, 0.9, 0.5), Color(1.0, 0.92, 0.55)],
		"timing": [0.12, 0.06, 0.2],
	},
	"sf_dawnbringer_seraph": {
		"figure": "seraph", "idle": "channel", "pose": "channel",
		"attack": "golden_laser", "ability": "golden_laser",
		"colors": [Color(0.98, 0.95, 0.88), Color(0.95, 0.75, 0.3), Color(1.0, 0.85, 0.35), Color(1.0, 0.82, 0.3)],
		"timing": [0.0, 0.0, 0.0], "channel": true,
	},
}

const FALLBACK: Dictionary = {
	"figure": "generic", "idle": "breathe", "pose": "cast", "attack": "bolt", "ability": "pulse",
	"colors": [Color(0.7, 0.7, 0.7), Color(0.4, 0.4, 0.4), Color(1, 1, 1), Color(1, 1, 1)],
	"timing": [0.12, 0.06, 0.2],
}


static func for_card(card_id: String) -> Dictionary:
	return LOOKS.get(card_id, FALLBACK) as Dictionary


static func has_look(card_id: String) -> bool:
	return LOOKS.has(card_id)


static func color(look: Dictionary, index: int) -> Color:
	var colors: Array = look.get("colors", FALLBACK["colors"])
	return colors[clampi(index, 0, colors.size() - 1)] as Color


static func new_state(look: Dictionary) -> UnitAnimState:
	var timing: Array = look.get("timing", FALLBACK["timing"])
	return UnitAnimState.new(float(timing[0]), float(timing[1]), float(timing[2]), bool(look.get("channel", false)))
