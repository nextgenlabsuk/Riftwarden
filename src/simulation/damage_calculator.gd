class_name DamageCalculator
extends RefCounted
## The single place where damage numbers are calculated.

## A hit always deals at least this much, however heavy the armour.
const MIN_DAMAGE: float = 1.0
## Damage bonus per in-battle upgrade tier above 1.
const TIER_BONUS: float = 0.25


static func tier_multiplier(tier: int) -> float:
	return 1.0 + TIER_BONUS * maxi(tier - 1, 0)


## Outgoing damage before the target's defences.
static func outgoing(base_damage: float, tier: int, is_crit: bool, crit_multiplier: float) -> float:
	var amount := base_damage * tier_multiplier(tier)
	if is_crit:
		amount *= crit_multiplier
	return amount


## Damage actually taken by a target with the given flat armour.
static func mitigate(amount: float, armour: float) -> float:
	return maxf(amount - armour, MIN_DAMAGE)
