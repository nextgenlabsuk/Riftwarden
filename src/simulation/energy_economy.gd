class_name EnergyEconomy
extends RefCounted
## Battle Energy: the single in-battle currency used to summon Wardens.
##
## Stage 1 covers spending and adding. Passive regeneration and kill rewards
## arrive with the combat engine in Stage 2.

signal energy_changed(current: int, delta: int)

var current: int:
	get:
		return _current
var cap: int:
	get:
		return _cap

var _current: int = 0
var _cap: int = 0


func _init(starting: int, maximum: int) -> void:
	assert(maximum > 0, "Energy cap must be positive")
	_cap = maximum
	_current = clampi(starting, 0, maximum)


func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= _current


## Spends the amount if affordable. Returns true when spent.
func try_spend(amount: int) -> bool:
	if amount < 0 or not can_afford(amount):
		return false
	if amount == 0:
		return true
	_current -= amount
	energy_changed.emit(_current, -amount)
	return true


## Adds energy up to the cap. Returns the amount actually added.
func add(amount: int) -> int:
	if amount <= 0:
		return 0
	var added := mini(amount, _cap - _current)
	if added > 0:
		_current += added
		energy_changed.emit(_current, added)
	return added
