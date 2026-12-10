class_name BattleConfig
extends Resource
## Centralised battle balance values (data/balance/battle_config.tres).

@export_range(0, 999) var starting_energy: int = 300
@export_range(1, 9999) var energy_cap: int = 999
@export_range(1, 1000) var rift_core_max_health: int = 20
## Energy granted by the debug "add energy" action (debug builds only).
@export_range(0, 999) var debug_energy_grant: int = 100
