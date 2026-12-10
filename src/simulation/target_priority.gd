class_name TargetPriority
extends RefCounted
## How a Warden chooses between enemies in range.

enum Mode {
	FIRST,      ## Closest to the Rift Core along its route.
	CLOSEST,    ## Closest to the Warden.
	STRONGEST,  ## Highest current health.
	WEAKEST,    ## Lowest current health.
	DENSEST,    ## The enemy with the most other enemies close around it.
}


static func describe(mode: Mode) -> String:
	match mode:
		Mode.FIRST:
			return "First in line"
		Mode.CLOSEST:
			return "Closest"
		Mode.STRONGEST:
			return "Strongest"
		Mode.WEAKEST:
			return "Weakest"
		Mode.DENSEST:
			return "Densest group"
	return "?"
