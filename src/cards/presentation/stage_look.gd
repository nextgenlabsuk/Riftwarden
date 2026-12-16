class_name StageLook
extends RefCounted
## How each world stage's arena looks: bright, saturated "vibrant tower arena"
## colours (meadow grass, warm sand paths, clear blue water, violet magic) with
## a twist per stage, plus which landmark props stand on the island.
## Presentation only. Keyed by the stage ids in data/world/world.json; an
## unknown id gets Shattered Crossing's look.
##
## Keys: grass, path, curb, cliff, leaves, pine, water, accent, gate, sky
## (zenith, horizon, below), props (Array of prop kinds for SkyIsleView).

const DEFAULT_ID := "shattered_crossing"

const LOOKS: Dictionary = {
	"shattered_crossing": {
		"grass": Color("8ac946"), "path": Color("d8b77c"), "curb": Color("bfa071"), "cliff": Color("c98a55"),
		"leaves": Color("4caf3a"), "pine": Color("2f8f4a"), "water": Color("57c4e5"), "accent": Color("b45cff"),
		"gate": Color("ffc93c"),
		"sky": [Color("2f9fe0"), Color("bfeeff"), Color("7cc8f0")],
		"props": ["bunting", "lamps", "banners", "crystals", "arch", "streams"],
	},
	"cogspire_foundries": {
		"grass": Color("a6c94a"), "path": Color("d9a86a"), "curb": Color("8f7a66"), "cliff": Color("b87545"),
		"leaves": Color("7fae36"), "pine": Color("4c8a3a"), "water": Color("ff8a2a"), "accent": Color("ff9a3c"),
		"gate": Color("ffb347"),
		"sky": [Color("3c8fd6"), Color("ffe1b8"), Color("f2b07a")],
		"props": ["bunting", "lamps", "banners", "gears", "arch", "streams"],
	},
	"sporewood_thicket": {
		"grass": Color("5fcf6a"), "path": Color("d6b88a"), "curb": Color("9f8a6a"), "cliff": Color("a8744a"),
		"leaves": Color("2fb38a"), "pine": Color("1f8f6a"), "water": Color("3fe0d0"), "accent": Color("ff5fa8"),
		"gate": Color("ffd25a"),
		"sky": [Color("2fb0c8"), Color("d4fff2"), Color("7fe0d0")],
		"props": ["bunting", "lamps", "banners", "mushrooms", "crystals", "streams"],
	},
	"abyssal_vaults": {
		"grass": Color("78c98c"), "path": Color("cdb8e6"), "curb": Color("9a86b8"), "cliff": Color("8f6fb0"),
		"leaves": Color("5aa88f"), "pine": Color("3f7f7a"), "water": Color("9a7bff"), "accent": Color("b45cff"),
		"gate": Color("e3b8ff"),
		"sky": [Color("6a6fe0"), Color("f2d6ff"), Color("b8a0f0")],
		"props": ["bunting", "lamps", "banners", "crystals", "obelisks", "streams"],
	},
	"dawnspire_citadel": {
		"grass": Color("9bd94c"), "path": Color("f3e2b4"), "curb": Color("e0c27a"), "cliff": Color("d69a5a"),
		"leaves": Color("66c23a"), "pine": Color("3f9a44"), "water": Color("62d2f2"), "accent": Color("ffcf3c"),
		"gate": Color("ffe07a"),
		"sky": [Color("3aa6ec"), Color("fff2c8"), Color("ffd890")],
		"props": ["bunting", "lamps", "banners", "sun_pillars", "arch", "streams"],
	},
}


static func for_stage(stage_id: String) -> Dictionary:
	return LOOKS.get(stage_id, LOOKS[DEFAULT_ID]) as Dictionary


static func ids() -> PackedStringArray:
	return PackedStringArray(LOOKS.keys())
