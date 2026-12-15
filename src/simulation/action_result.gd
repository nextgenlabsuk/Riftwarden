class_name ActionResult
extends RefCounted
## Result codes for player intents (place, select, remove).
##
## Every rejected intent returns one of these, so the UI can always tell the
## player why something did not happen.

enum Code {
	OK,
	OUT_OF_BOUNDS,
	TILE_OCCUPIED,
	TILE_EMPTY,
	NOT_ENOUGH_ENERGY,
	UNKNOWN_WARDEN,
	NOT_IN_DECK,
	UNKNOWN_UNIT,
	ABILITY_NOT_READY,
	NO_TARGET_IN_RANGE,
	BATTLE_OVER,
	MERGE_SAME_UNIT,
	MERGE_DIFFERENT_WARDEN,
	MERGE_DIFFERENT_RANK,
	MAX_RANK,
}


static func is_ok(code: int) -> bool:
	return code == Code.OK


## Player-facing explanation of a rejection. Empty for OK.
static func describe(code: int) -> String:
	match code:
		Code.OK:
			return ""
		Code.OUT_OF_BOUNDS:
			return "Choose a deployment tile."
		Code.TILE_OCCUPIED:
			return "That tile already has a Warden."
		Code.TILE_EMPTY:
			return "There is no Warden on that tile."
		Code.NOT_ENOUGH_ENERGY:
			return "Not enough Energy."
		Code.UNKNOWN_WARDEN, Code.NOT_IN_DECK:
			return "That Warden is not in your deck."
		Code.UNKNOWN_UNIT:
			return "That Warden is no longer on the field."
		Code.ABILITY_NOT_READY:
			return "The ability is still charging."
		Code.NO_TARGET_IN_RANGE:
			return "No enemies in range yet."
		Code.BATTLE_OVER:
			return "The battle is over."
		Code.MERGE_SAME_UNIT:
			return "Drag onto a different Warden to merge."
		Code.MERGE_DIFFERENT_WARDEN:
			return "Only two of the same Warden can merge."
		Code.MERGE_DIFFERENT_RANK:
			return "Merging needs two Wardens of the same rank."
		Code.MAX_RANK:
			return "That Warden is already at the highest rank."
	return "Action not possible."
