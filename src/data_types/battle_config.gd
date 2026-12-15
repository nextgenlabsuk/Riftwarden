class_name BattleConfig
extends Resource
## Centralised battle balance values (data/balance/battle_config.tres).

@export_range(0, 999) var starting_energy: int = 300
@export_range(1, 9999) var energy_cap: int = 999
@export_range(0.0, 100.0) var energy_regen_per_second: float = 0.0
@export_range(1, 1000) var rift_core_max_health: int = 20
## Simulation steps per second (fixed tick).
@export_range(10, 120) var tick_rate: int = 30
## Speed of Warden projectiles, metres per second.
@export_range(1.0, 200.0) var projectile_speed: float = 20.0
## Highest rank a Warden can reach by merging.
@export_range(1, 20) var max_rank: int = 7
## Attack speed bonus per rank above 1 (damage per rank is in DamageCalculator).
@export_range(0.0, 1.0) var rank_attack_speed_bonus: float = 0.1
## Seed for the battle's random numbers; 0 picks a random seed.
@export var random_seed: int = 0
## Energy granted by the debug "add energy" action (debug builds only).
@export_range(0, 999) var debug_energy_grant: int = 100
