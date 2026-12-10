class_name WardenRegistry
extends Resource
## Every Warden definition in the game. Used instead of scanning folders,
## which is unreliable in exported builds.

@export var wardens: Array[WardenDefinition] = []


func find(warden_id: StringName) -> WardenDefinition:
	for warden in wardens:
		if warden != null and warden.id == warden_id:
			return warden
	return null
