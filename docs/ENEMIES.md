# Stage 1 enemies: 8-direction sprites, behaviours and waves

This is Luke's enemy spec for Stage 1, Shattered Crossing (16 Dec 2026), built into the Godot 2D battle (`CardArena2D`). The spec asked for TypeScript/React or Phaser. The game is Godot 4, so it is GDScript on the existing `CardBattle` simulation.

## Code map

| Piece | Where |
| --- | --- |
| Enemy data (stats, traits) | `data/world/world.json` → `enemies` (`gear_grunt`, `spore_spitter`, `rift_creeper`, `bell_wraith`, `rust_juggernaut`) |
| Stage 1 pool, minibosses, scripted waves 1, 2 and 5 | `world.json` → stage `shattered_crossing` (`minion_pool`, `miniboss_rotation`, `scripted_waves`) |
| Enemy state, attack timing, speed buffs | `src/cards/combat/card_enemy.gd` (`CardEnemy.State`: WALKING, ATTACKING, STUNNED, DYING) |
| Movement, attacks, bell pulse, dodges | `src/cards/combat/card_battle.gd` (`_move_enemy`, `_tick_enemy_attack`, `bell_pulse`, `basic_attack`) |
| Wave controller | `src/cards/combat/card_wave_runner.gd` (`WaveState`: WAVE_PENDING, WAVE_ACTIVE, WAVE_COMPLETED, VICTORY, DEFEAT) |
| 8-way facing | `src/cards/arena2d/enemy_facing.gd` (`EnemyFacing`) |
| Atlas lookup (row/column offsets, flip fallback) | `src/cards/arena2d/enemy_art.gd` (`EnemyArt`) |
| Drawing (sprite, shadow, HP bar, state animation) | `src/cards/arena2d/enemy_view_2d.gd` |
| Spit, pool, pulse, slam, miss effects | `card_arena_2d.gd` (`_on_enemy_attacked`, `_on_enemy_pulsed`, `_on_attack_dodged`), `arena_fx_2d.gd` |
| Sheet slicer | `tools/slice_enemy_sheet.py` (source in `assets/enemies/source/`) |
| Balance bot | `tools/sim_stage_waves.gd` (`-- --old-roster` compares with the previous Stage 1 pool) |
| Tests | `tests/unit/test_enemy_spec.gd`, `tests/integration/test_enemy_arena_2d.gd` |
| Screenshot | `tests/visual/capture_enemies_2d.gd` |

## Enemies

| Enemy | Faction | Kind | HP (wave 1) | Speed (tiles/s) | Damage | Range (tiles) | Behaviour |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Gear Grunt | iron_gear | normal | 120 | 1.5 | 12 | 0.8 | Melee wrench-mace swing near the gate |
| Spore-Spitter | verdant_wilds | normal | 100 | 1.1 | 15 | 4.5 | Stops for 1.6 s when the gate comes in range, spits, then walks on, spitting every 1.6 s |
| Rift Creeper | abyssal_choir | normal | 60 | 2.2 | 8 | 0.6 | 25% of basic attacks miss it; spawns 0.35 s behind another creeper (packs) |
| Abyssal Bell-Wraith | abyssal_choir | elite | 220 | 1.2 | 18 | 3.5 | Every 3 s its bell gives enemies within 2.5 tiles +15% speed for 3 s; hovers; keeps 1 tile behind the front melee enemy |
| Rust Juggernaut | iron_gear | miniboss | 600 | 0.7 | 35 | 1.0 | Ground slam with screen shake near the gate |

## Attacks are animation only

Luke chose on 16 Dec 2026 to keep the leak rule. An enemy that reaches the gate costs one heart at once, as before. Inside its range of the gate, an enemy is in the ATTACKING state and plays its attack every `attack_interval_sec`: a swing, a spore spit with a toxic pool, a bell pulse or a slam. Attacks deal no damage, and heroes on the grid are never hit. `damage` is kept in the data for later.

## 8 directions

Each step, an enemy faces the next waypoint of the map's `enemy_path`: `angle = (atan2(dy, dx) in degrees + 360) % 360`, with 45° sectors centred on RIGHT (0°), DOWN_RIGHT (45°), DOWN (90°), DOWN_LEFT, LEFT, UP_LEFT, UP and UP_RIGHT. Screen y grows downwards, so 90° is south. Within 0.6 tiles of a corner, the heading blends toward the next leg, so a turn shows the diagonal frame.

Sprite sheet offsets in `assets/enemies/enemy_atlas_8dir.png` (160 × 160 cells, feet on y = 150):

| Column | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Direction | DOWN | DOWN_RIGHT | RIGHT | UP_RIGHT | UP | UP_LEFT | LEFT | DOWN_LEFT |

| Row | 0 | 1 | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- |
| Enemy | gear_grunt | spore_spitter | rift_creeper | bell_wraith | rust_juggernaut |

Frame rect = `(column × 160, row × 160, 160, 160)`. Luke's sheet has all eight columns, so nothing is flipped. If a future sheet leaves out a column (for example only the right-facing ones), `EnemyArt.frame()` uses the mirrored column with `flip_h` set: LEFT uses RIGHT, UP_LEFT uses UP_RIGHT, and DOWN_LEFT uses DOWN_RIGHT.

To re-cut after a new sheet: replace `assets/enemies/source/enemy_sheet_8dir_source.png` (same 5 × 8 grid layout) and run `python3 tools/slice_enemy_sheet.py`. If the grid moves, update `COL_X` and `ROW_Y`.

## Waves on Stage 1

- Wave 1: 6 Gear Grunts, then 2 Spore-Spitters, 1.5 s apart.
- Wave 2: 10 Gear Grunts, 4 Spore-Spitters and 2 Rift Creepers, 0.9 s apart (creepers 0.35 s).
- Wave 5: 1 Rust Juggernaut leading 2 Bell-Wraiths, 1.5 s apart.
- The other waves are generated as before from the new pool: Grunt ×4 weight, Spitter ×2, Creeper ×2 from wave 2, and Bell-Wraith ×1 from wave 6. Miniboss waves 10, 20 and 25 add a Rust Juggernaut. Bosses are still the Golem Chief on wave 15 and The Great Corruptor on wave 30.
- Stages 2 to 5 keep the older roster, which still draws as round bodies.

## Custom additions and interpretations

These go beyond the spec. All numbers are placeholders to tune.
- **Units.** 1 spec "unit" = 1 track tile (the road is 20 tiles).
- **HP growth.** Spec HP is the wave-1 value on a 1.0× stage. It grows 14% a wave and with the stage multiplier, like every other enemy.
- **Attack intervals**, the spitter's 1.6 s pause, the creeper's 25% dodge and 0.35 s pack gap, and the wraith's 3 s pulse, 2.5-tile radius, 3 s buff and 1-tile gap. The spec gives the behaviours but not these numbers.
- **A dodged attack** deals no damage and fires no on-hit or attack-count triggers.
- **Factions.** The Rift Creeper ("Void/Rift Corrupted") is filed under abyssal_choir. "Corrupted Clockwork" is iron_gear, and "Corrupted Verdant Wilds" is verdant_wilds.
- **Mana rewards**: Grunt 10, Spitter 10, Creeper 6, Wraith 20, Juggernaut 60.
- **Stage 1's minion pool and miniboss rotation** now use only these enemies. The old Stage 1 roster lives on in stages 2 to 5.
- **Balance.** With the greedy bot in `tools/sim_stage_waves.gd`, Stage 1 runs end around wave 21 to 23, against 24 to 28 with the old pool. The bot is weak (it never wins either way), so this is only a relative check. See KI-013 for the full retune.
