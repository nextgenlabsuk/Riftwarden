# Riftwarden — Stage 2 Implementation Plan: Combat Engine

Branch: `stage-2`. Builds on Stage 1 (merged in PR #1).

## Scope

**In scope:** enemy spawning from Rifts, movement along routes, Warden targeting, automatic attacks, projectiles, damage calculation, enemy health and death, Energy rewards on kills, passive Energy regeneration, Rift Core damage when enemies get through, wave progression, a wave counter and a preparation countdown on the HUD.

**Out of scope:**
- Unique Warden behaviours such as splash, chain and status effects (Stage 3). In Stage 2 every Warden fires a single-target projectile using its own stats and target priority.
- The full enemy roster and bosses (Stage 5). Stage 2 ships Hollowling and Brute.
- Victory and defeat screens and restart (Stage 6). Stage 2 stops the battle and says so plainly when the Core falls or the last wave is cleared.

## Design

- **Fixed tick.** `BattleSimulation.step()` advances the battle in 1/30 s steps. `BattleController` feeds real frame time into an accumulator, with at most 8 steps per frame. Views interpolate between ticks.
- **Tick order:** waves, then enemy movement, then Warden attacks, then projectiles, then Energy regeneration. Deaths are processed once, at the moment health reaches 0. A projectile whose target has died fizzles, so a target can never hold a Warden in place.
- **Determinism.** Each battle uses one seeded `RandomNumberGenerator` for crits. Two simulations with the same seed and inputs produce identical results.
- **Data:**
  - `EnemyDefinition` holds health, speed, armour, Energy reward, Core damage and the view scene.
  - `WaveDefinition` contains `SpawnGroup`s, each with an enemy, count, interval, delay and route.
  - `WaveSet` lists the waves, with the preparation time and the gap between waves.
  - `WardenDefinition` gains a target priority.
  - `BattleConfig` gains the regeneration rate, projectile speed and tick rate.
- **Damage:** `base × tier multiplier × crit`, then minus flat armour, with a minimum of 1. It lives in one pure function, `DamageCalculator`.
- **Targeting priorities:** first (closest to the Core along its route), closest, strongest and weakest. All use range on the ground plane and ignore dead enemies.
- **Pooling.** Enemy and projectile views are pooled and reused.

## Acceptance criteria

- [x] Enemies spawn at their Rift and follow their route to the Core (position matches route sampling).
- [x] Wardens only target living enemies within range, using their priority.
- [x] Damage dealt equals `DamageCalculator` output, including armour floor and crits.
- [x] Enemies die exactly once at 0 health. Their views are removed, and the Energy reward is granted exactly once even with several projectiles in flight.
- [x] Energy regenerates at the configured rate, up to the cap.
- [x] Enemies reaching the Core damage it once and are removed.
- [x] Waves start after the preparation countdown or when the player taps "Begin". Wave N+1 starts after wave N's spawns finish plus the gap.
- [x] No permanent combat locks. Headless scenario runs of the whole wave set finish with every enemy resolved (killed or reached the Core) and no errors.
- [x] 60 simultaneous enemies simulate well within budget (under 2 ms per tick on desktop, measured).

## Result (10 December 2026)

Implemented on branch `stage-2`. **94 automated tests pass** (33 of them new). The run is free of Godot errors, warnings and leaks.

| Criterion | Evidence |
|---|---|
| Enemies follow routes | `test_route_path.gd`, `test_enemy_follows_route_at_its_speed`, `test_enemy_views_track_enemies` |
| Valid targeting only | `test_wardens_only_fire_at_targets_in_range` checks every shot from 15 Wardens over 20 s, at the moment of firing; `test_damage_and_targeting.gd` |
| Correct damage | `test_warden_kills_enemy_with_exact_hits_and_reward_once` (5, 5, 5, 5, 3 on 23 health), `test_armour_reduces_each_hit`, `test_damage_pipeline` |
| Death once, reward once | `test_overkill_projectiles_fizzle_without_double_reward` (4 shots, 1 hit, 3 fizzles, 1 reward) |
| Regeneration | `test_energy_regeneration` (5/s for 10 s = 50) |
| Core breaches | `test_enemy_reaching_core_damages_it_once`, `test_core_destroyed_stops_battle` |
| Waves | `test_wave_runner.gd`, `test_hud_counts_down_and_begin_button_starts_wave` |
| No combat locks | `scenarios/test_battle_scenarios.gd` runs whole battles; every spawned enemy is killed or breaches |
| Performance | 60 enemies and 15 Wardens: about 0.08 ms per tick (budget 2 ms) |
| Determinism | `test_same_seed_same_battle` |

Balance smoke test: a naive scripted player that summons the next card every second just survives with 3/20 Core health. Values are provisional until the Wardens get their real behaviours in Stage 3.
