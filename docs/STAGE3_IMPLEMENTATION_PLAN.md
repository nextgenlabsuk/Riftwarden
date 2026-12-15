# Stage 3 — Six Wardens (plus the wasteland look)

Goal: every Warden has its own identity in how it attacks, what it does to enemies, and its ability. Luke also asked for the world to look like a post-apocalyptic, dystopian wasteland, so this stage includes an interim environment pass.

## What was built

### Simulation (`src/simulation/`, pure logic, tested headless)
- **Attack styles** (`AttackProfile` data): bolt, lobbed splash, chain lightning, shockwave pulse and instant beam. Instant attacks resolve on the tick they fire; projectiles still travel.
- **Status effects** (`StatusEffectDefinition` data, `StatusLogic` rules): Burn and Poison stack and deal damage over time that ignores armour, Chill slows and five Chills Freeze, Root holds an enemy still.
- **Passives** (`PassiveDefinition`): Aegis's Guard adds a regenerating Rift Core shield; Solara's Radiance speeds up orthogonal neighbours.
- **Abilities** (`AbilityDefinition`, `AbilityCaster`): charged by attacking, triggered by the player. Inferno Wave, Frozen Ground, Thunderstorm, Rooted Dominion, Sanctuary Shield and Radiant Restoration. Lasting areas are `GroundZone`s.
- **Targeting**: new "densest group" priority (Pyra and every targeted ability).
- Every number lives in `data/wardens/*.tres` and `data/effects/*.tres`.

### Presentation
- `EffectsPresenter`: lightning arcs, beams, shockwave rings, splash flashes, ability bursts, zone discs (with a storm cloud for Thunderstorm), the Core shield dome and heal burst.
- Enemy views tint by their strongest status (frozen, rooted, burning, poisoned, chilled).
- Warden views: a charge ring under each Warden that pulses when the ability is ready, and a recoil when it attacks.
- Warden panel: attack style and target, passive, charge bar and a large "Use ability" button. The left panel shows the Core shield.
- `AudioService` autoload (call it through `Sfx.play`): synthesised placeholder sounds for summon, each attack style, splash, thunder, kill, Core hit and each ability, rate-limited and pooled.

### Wasteland environment (interim art)
- `tools/build_wasteland_textures.gd` generates original seeded-noise textures with normal maps: cracked earth, broken asphalt with a faded centre line, rusted riveted steel and stained concrete.
- The battlefield is rebuilt with them: rusted steel deployment tiles on a concrete plinth, asphalt routes, a reactor-cage Rift Core, ruined buildings with rebar, wrecked cars, jersey barriers, ember barrels, tyre stacks, leaning utility poles, dead trees, rubble and falling ash. Props stay outside the gameplay bounds.
- Dusty overcast sky, warm low sun, distance haze, and a warm UI palette.

## Acceptance criteria and where they are tested

| Criterion | Test |
|---|---|
| Six Wardens with valid data, six different abilities, five attack styles | `test_warden_behaviours::test_six_wardens_have_distinct_identities` |
| Pyra splash hits the whole cluster, burns it, spares enemies outside | `test_pyra_lobs_splash_that_burns_a_cluster` |
| Pyra aims at the densest group | `test_pyra_aims_at_the_densest_group` |
| Glacien chills, repeated chills freeze | `test_glacien_chills_and_freezes`, `test_status_effects` |
| Volt chains with 25% falloff, never hits an enemy twice, crits about 20% | `test_volt_*` |
| Thorn stacks poison on the strongest enemy | `test_thorn_poisons_the_strongest` |
| Aegis pulse hits all in range only; Guard absorbs, regenerates, stacks, caps on removal | `test_aegis_*`, `test_two_guards_*` |
| Solara beam is instant; Radiance +20% to orthogonal neighbours only | `test_solara_*`, `test_radiance_does_not_reach_diagonals` |
| Status effects: stacking, caps, durations, DoT pulses, armour bypass, slow stacking | `tests/unit/test_status_effects.gd` |
| Abilities charge by attacking, need full charge, need a target when aimed, reset after use | `test_attacks_charge_the_ability`, `test_abilities.gd` |
| Each ability does what its data says | `test_abilities.gd` (one test per ability) |
| Battles with abilities stay deterministic for a seed | `test_battles_with_abilities_are_deterministic` |
| Ability button, charge ring, zone and shield visuals, status tints, sound hooks | `tests/integration/test_warden_presentation.gd` |
| Side-by-side readability review | `docs/screenshots/stage-3/` |

## Not in this stage
See KNOWN_ISSUES.md: balance retune (KI-013), Aegis not in the starter deck (KI-015), interim environment art (KI-016), Solara cleanse (KI-017), synthesised audio (KI-018), ability aiming (KI-019).
