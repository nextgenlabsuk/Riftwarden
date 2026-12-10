# Riftwarden — Project Architecture

Engine: Godot 4.7.2-stable · Language: typed GDScript · Renderer: Mobile (automatic fallback to Compatibility on devices without Vulkan)

## 1. Guiding principles

1. **Simulation is separate from presentation.** Battle rules live in plain GDScript classes (`RefCounted`) driven by a fixed tick. Scenes, meshes, VFX and UI *observe* the simulation through signals and never change rules themselves. This makes combat, resonance and the economy testable headless and deterministic.
2. **Data drives content.** Wardens, enemies, affinities, resonance rules, waves and balance values are `Resource` files (`.tres`). Adding a Warden or an affinity means adding data, not editing managers.
3. **Few globals.** Only services that genuinely outlive a scene are autoloads. Everything battle-related is owned by the battle scene and is destroyed with it.
4. **A system exists only when its stage needs it.** No empty manager stubs. The brief's 15 managers are mapped below to the stage that introduces each.
5. **Small files.** Target under 300 lines per script; a script over 400 lines is a refactor signal.

## 2. Layers

```
┌───────────────────────────── Presentation ─────────────────────────────┐
│ BattleView (3D) · WardenView · EnemyView · VFX · CameraRig · HUD (UI) │
└──────────────▲─────────────────────────────────────────┬───────────────┘
               │ signals (state changed, events)          │ player intents
┌──────────────┴─────────────────────────────────────────▼───────────────┐
│ Simulation (pure GDScript, fixed 30 Hz tick, no Node dependencies)     │
│ BattleState · GridModel · WardenUnit · EnemyUnit · Economy · Waves ·   │
│ Targeting · Combat · Abilities · StatusEffects · ResonanceGraph        │
└──────────────▲─────────────────────────────────────────────────────────┘
               │ reads
┌──────────────┴─────────────────────────────────────────────────────────┐
│ Data: WardenDefinition · EnemyDefinition · AffinityDefinition ·        │
│ ResonanceRule · WaveDefinition · LevelDefinition · BalanceConfig       │
└────────────────────────────────────────────────────────────────────────┘
```

Player intents (place, move, dismiss, upgrade, trigger ability) go through `BattleController`, which validates them against the simulation and returns a result (`OK`, `TILE_OCCUPIED`, `NOT_ENOUGH_ENERGY`, …). The UI never mutates state directly.

## 3. Manager map

| Brief's system | Implemented as | Scope | Stage |
|---|---|---|---|
| GameManager | `GameFlow` autoload: scene transitions, pause, app lifecycle | Global | 6 |
| BattleManager | `BattleController` node + `BattleState` object | Battle scene | 1 |
| GridManager | `GridModel` (data) + `GridView` (3D tiles, picking) | Battle | 1 |
| WardenManager | `WardenRoster` inside `BattleState` + `WardenView` scenes | Battle | 1 (placement), 3 (behaviour) |
| EconomyManager | `EnergyEconomy` | Battle | 1 (display, spend), 2 (regen, rewards) |
| EnemyManager | `EnemyRoster` + `EnemyView` pool | Battle | 2 |
| WaveManager | `WaveRunner` reading `WaveDefinition` | Battle | 2 |
| TargetingSystem | `Targeting` (static functions + target-priority enum) | Battle | 2 |
| CombatSystem | `Combat` (damage pipeline, projectiles as data) | Battle | 2 |
| AbilitySystem | `AbilityRunner` + per-ability scripts | Battle | 3 |
| ResonanceManager | `ResonanceGraph` + `ResonanceRule` resources | Battle | 4 (graph may land in 3 for testing) |
| ProgressionManager | `PlayerProfile` + `Progression` | Global | 7 |
| SaveManager | `SaveService` autoload (versioned JSON, atomic writes) | Global | 7 |
| AudioManager | `AudioService` autoload (buses, pooled players) | Global | 3 |
| UIManager | `HUD` scene + reusable components; `ScreenRouter` for menus | Battle / Global | 1, 6 |

Autoloads in Stage 1: **none**. The battle scene is the main scene. `GameFlow` arrives with menus in Stage 6 and `SaveService` with persistence in Stage 7, so neither exists as an empty stub before then.

## 4. Directory structure

```
riftwarden/
├── project.godot
├── addons/                     # vendored third-party (GUT) only
├── assets/
│   ├── placeholder/            # ph_* original placeholder meshes, materials, icons
│   └── production/             # final art only; nothing placeholder may live here
├── audio/ (later)
├── data/
│   ├── wardens/                # pyra.tres, glacien.tres, …
│   ├── enemies/
│   ├── affinities/
│   ├── resonance/
│   ├── waves/
│   ├── levels/
│   └── balance/balance_config.tres
├── src/
│   ├── core/                   # GameFlow, Settings, constants, utilities
│   ├── data_types/             # Resource class definitions (WardenDefinition, …)
│   ├── simulation/             # pure logic: battle_state, grid_model, economy, …
│   ├── battle/                 # BattleController, views, camera rig, input
│   ├── ui/
│   │   ├── components/         # reusable: WardenCard, EnergyMeter, Panel, IconButton
│   │   └── hud/
│   └── vfx/
├── scenes/                     # top-level .tscn: main, battle, sanctuary (later)
├── tests/
│   ├── unit/
│   ├── integration/
│   └── visual/                 # screenshot scripts
├── tools/                      # run_tests.sh, screenshot.sh, CI helpers
└── docs/                       # the planning documents, KNOWN_ISSUES.md
```

## 5. Key data types

```gdscript
class_name WardenDefinition extends Resource
@export var id: StringName
@export var display_name: String
@export var affinity: AffinityDefinition
@export var summon_cost: int
@export var stats: WardenStats            # damage, attack_interval, range, crit, …
@export var attack: AttackProfile         # behaviour script + params (area, chain, beam, aura)
@export var ability: AbilityDefinition
@export var view_scene: PackedScene       # presentation only
@export var card_icon: Texture2D
```

`AffinityDefinition` (id, name, colour, icon) and `ResonanceRule` (affinity A, affinity B, modifiers, optional effect script) are resources, so a seventh affinity is a new file plus rules.

## 6. Core conventions

- Grid coordinates: `Vector2i(column, row)`, columns 0–4 left to right, rows 0–2 from the path side back. Cell index = `row * 5 + column`.
- Fixed tick: simulation advances at 30 Hz from `_physics_process`; presentation interpolates.
- Randomness: one seeded `RandomNumberGenerator` per battle, so tests and replays are reproducible.
- Signals: past tense (`warden_placed`, `energy_changed`). Methods: verbs. Files: `snake_case.gd`; classes: `PascalCase` with `class_name` only where reused.
- Type hints everywhere; warnings for untyped declarations enabled in project settings.
- Every rejected player intent returns a reason code that the UI can show.

## 7. Display and input configuration (Stage 0)

- Base viewport 1920×1080, stretch mode `canvas_items`, aspect `expand`, orientation **sensor landscape**.
- Safe-area handling via `DisplayServer.get_display_safe_area()` applied to HUD margins.
- Touch: `emulate_mouse_from_touch` on; input actions `select`, `cancel`, `ability`, `pause`, plus debug actions (`debug_add_energy`, `debug_screenshot`) gated to debug builds.
- Physics picking is not used for tiles. Taps are projected onto the battlefield ground plane and converted to a grid cell mathematically (cheaper and easy to unit test).

## 8. Stage 1 implementation notes

- `BattleController` (`src/battle/`) is the root of `scenes/battle.tscn`. It owns `BattleState` and `PlacementFlow` (`src/simulation/`) and connects them to `BattlefieldView`, `GridView`, `CameraRig`, `WardenView`s and `BattleHud`.
- The HUD and its components are built in code (`src/ui/`), which keeps them easy to review and test. Moving them into `.tscn` scenes later is straightforward if visual editing becomes useful.
- `BattleHud` reports the screen rectangle that its panels leave free. `CameraRig.fit()` solves for the camera position that fits the layout's `gameplay_bounds` into that rectangle, so every aspect ratio frames the battlefield correctly.
- `TilePicker` turns a screen point into a cell by intersecting the camera ray with the tile plane, with no physics.
- Placeholder Wardens are generated by `tools/build_placeholders.gd` into `assets/placeholder/wardens/`.
- Test fixtures are in `tests/support/`, and `tests/integration/battle_harness.gd` hosts the real battle scene in a SubViewport of any size.

## 9. Stage 2 implementation notes

- `BattleSimulation` steps `BattleState` at a fixed 30 Hz. `BattleController._process` feeds frame time into it, and `CombatPresenter` interpolates the views between ticks.
- Systems are small and pure:
  - `WaveRunner` (spawning)
  - `Targeting` (choosing targets)
  - `DamageCalculator` (damage numbers)
  - `RoutePath` (arc-length route sampling)

  `BattleState` owns the enemies and projectiles and emits a signal for every change.
- `CombatPresenter` owns pooled `EnemyView`, `ProjectileView` and damage-number views. It only listens to state signals.
- Data: `data/enemies/*.tres` and `data/waves/*.tres` hold enemy stats and wave sets. `BattleConfig` holds the regeneration rate, tick rate, projectile speed and seed.

## 10. Out of scope until the single-player game is stable

Networking, accounts, backend, analytics, ads and payments. Monetisation code will live in its own module and only ever touch cosmetics.
