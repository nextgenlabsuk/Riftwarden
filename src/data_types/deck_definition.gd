class_name DeckDefinition
extends Resource
## The Warden cards a player brings into battle (five in the standard deck).

const STANDARD_SIZE: int = 5

@export var wardens: Array[WardenDefinition] = []


func find(warden_id: StringName) -> WardenDefinition:
	for warden in wardens:
		if warden != null and warden.id == warden_id:
			return warden
	return null


func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if wardens.size() != STANDARD_SIZE:
		problems.append("deck must contain %d Wardens, has %d" % [STANDARD_SIZE, wardens.size()])
	var seen := {}
	for warden in wardens:
		if warden == null:
			problems.append("deck contains an empty slot")
			continue
		if seen.has(warden.id):
			problems.append("deck contains %s twice" % warden.id)
		seen[warden.id] = true
	return problems
