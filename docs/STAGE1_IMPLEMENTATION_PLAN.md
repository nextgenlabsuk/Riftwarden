# Riftwarden — Stage 1 Implementation Plan: Playable Battlefield

Branch: `stage-1`. Prerequisite: Stage 0 skeleton committed.

## Scope

In: landscape viewport, 3D camera rig, greybox battlefield, 5×3 grid, tile selection, Warden placement (static placeholder Wardens), HUD shell with energy display and five cards.
Out (later stages): combat, enemies, regen, abilities, resonance, upgrades. Cards for unbuilt features are **not shown** rather than shown as dead buttons.

## Steps

| # | Task | Files (new) | Tests |
|---|---|---|---|
| 1 | `GridModel`: 5×3 occupancy, cell/index conversions, neighbours, place/remove with result codes | `src/simulation/grid_model.gd` | Conversions, bounds, neighbours, occupancy |
| 2 | `EnergyEconomy` (spend, add, signals; no regen yet) | `src/simulation/energy_economy.gd` | Spend/insufficient/cap |
| 3 | `WardenDefinition`, `WardenStats`, `AffinityDefinition` resources; six `.tres` with cost, name, affinity, placeholder view | `src/data_types/*`, `data/wardens/*`, `data/affinities/*` | All six load and validate |
| 4 | `BattleState` + `BattleController`: `try_place(cell, warden_id)` → result; emits `warden_placed` | `src/simulation/battle_state.gd`, `src/battle/battle_controller.gd` | Place OK; occupied rejected; energy deducted once; insufficient energy rejected |
| 5 | Greybox battlefield scene: ground, raised tile platforms, two Rift portals, route meshes, Rift Core, lighting (one directional + ambient, baked later), simple sky | `scenes/battle.tscn`, `src/battle/battle_view.gd`, `assets/placeholder/*` | Scene loads headless with zero errors |
| 6 | `GridView`: tile meshes generated from `GridModel` layout; states: idle, hover, selected, valid, invalid, occupied | `src/battle/grid_view.gd` | Integration: view reflects model after placement |
| 7 | `TilePicker`: screen point → ground plane ray → cell (no physics) | `src/battle/tile_picker.gd` | Centre of every tile maps to the right cell at all 6 resolutions; taps in the narrow gaps count for the nearest tile; points outside the grid map to none |
| 8 | `CameraRig`: fixed three-quarter angle; computes distance/FOV so the battlefield bounds fit the HUD-free rectangle on resize | `src/battle/camera_rig.gd` | Projected battlefield corners stay inside the safe rectangle at all 6 resolutions |
| 9 | Placeholder Warden views (six distinct primitive silhouettes) with a short summon pop animation | `assets/placeholder/wardens/ph_*.tscn` | Each scene instantiates; screenshot review |
| 10 | HUD: left panel (Core health, wave, objective – static values clearly labelled "Stage 1"), right panel (selected Warden info), bottom bar (5 cards + energy meter). Reusable `WardenCard`, `EnergyMeter`, `InfoPanel`. Safe-area margins. | `src/ui/components/*`, `src/ui/hud/*` | Cards disabled when unaffordable; HUD fits at all 6 resolutions |
| 11 | Interaction flow: tap card → valid tiles highlight → tap tile → place; tap occupied tile → select Warden and show info; tap empty space/cancel → deselect. Also drag card onto tile. Rejection feedback (shake + reason text). | `src/battle/placement_flow.gd` | Integration: full flow via simulated input events |
| 12 | Debug overlay (debug builds only): add energy, clear board, show cell indices | `src/battle/debug_overlay.gd` | Absent in release export preset |
| 13 | Screenshot set, docs update, KNOWN_ISSUES.md, stage PR | `tools/screenshot.sh`, `docs/*` | Full suite green |

## Acceptance criteria (from the brief, made measurable)

- [ ] `battle.tscn` loads headless and with rendering with **zero** errors or warnings in output.
- [ ] At all six reference resolutions, the whole grid and both routes are visible and not covered by HUD (automated corner check + screenshots).
- [ ] Every one of the 15 tiles is selectable by tap (automated, all resolutions).
- [ ] Placing a Warden on an empty tile succeeds, shows its model, and deducts its cost exactly once.
- [ ] Placing on an occupied tile is rejected with visible feedback and no energy change.
- [ ] Unaffordable cards are visibly disabled and cannot place.
- [ ] Each tile's tap area is ≥ 72 px (virtual) at every reference resolution.
- [ ] No HUD element pretends to work: anything not yet functional is not displayed.

## Regression risks

None (greenfield). Dependencies: Stage 0 skeleton, test runner, GUT or fallback runner.

## How you can verify

Open the project in Godot 4.7.2 on your PC, press F5, place Wardens with the mouse. I will also attach screenshots at each resolution with the stage PR.

## Result (10 December 2026)

Implemented on branch `stage-1`. 61 automated tests pass (unit + integration), and the run is free of Godot errors and warnings.

| Acceptance criterion | Status | Evidence |
|---|---|---|
| Battle scene loads without errors | Pass | Headless and windowed runs print no errors; CI test run |
| Grid and routes visible, not covered by HUD, at all 6 resolutions | Pass | `test_layout_resolutions.gd` projects every gameplay-bounds corner into the free rectangle; screenshots in `docs/screenshots/stage-1/` |
| All 15 tiles selectable by tap | Pass | Screen-tap round trip for every tile at every resolution; full placement on all 15 tiles |
| Placement works and costs Energy exactly once | Pass | `test_battle_state.gd`, `test_battle_scene.gd` |
| Occupied tiles reject a second Warden, no Energy change, visible feedback | Pass | Unit and integration tests; red flash, shake and message |
| Unaffordable cards disabled | Pass | `test_energy_display_and_card_affordability_follow_spending` |
| Tile tap area ≥ 72 px | Pass, but see KI-004 | Smallest tile: desktop 76 px, phone 97 px, 4:3 tablet 81 px |
| No pretend controls | Pass | Wave counter, upgrades and abilities are not shown until their stages |

Changes from the plan:
- Taps in the gaps between tiles count for the nearest tile (better on touch screens).
- No autoloads were needed for Stage 1.
- The HUD is built in code from small reusable components (`src/ui/components/`), with the theme in `src/ui/theme/ui_theme.gd`.
- The battlefield layout was tightened and the tiles enlarged after the first screenshots showed the tiles were too small on phones.
