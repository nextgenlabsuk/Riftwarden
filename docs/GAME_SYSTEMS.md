# Riftwarden — Game Systems

Numbers here are **starting values for tuning**, kept in `data/balance/` and never hard-coded.

## 1. Battle overview

- One battlefield per level: a 5×3 deployment grid, one or more **Rifts** (spawn points), one or more **routes** (`Curve3D`) and the **Rift Core**.
- Original layout direction: Rifts open on the far side of the field, routes wind past the grid's front edge and converge on the Core on the player's left. Different levels change Rift count and route shape, so grid positioning matters differently per level (a front-row tile is close to one route and far from another).
- Enemies that reach the Core deal their `core_damage`. Core at 0 health means defeat. Surviving all waves means victory.

## 2. Energy economy

| Parameter | Start value |
|---|---|
| Starting Energy | 100 |
| Passive regeneration | +5 per second |
| Kill reward | per enemy definition (Hollowling 4, Brute 10, boss 50) |
| Energy cap | 999 |
| Summon cost | per Warden (60–120) |
| Reposition | 10 Energy, 3 s cooldown per Warden |
| Dismiss | refund 50% of summon cost |

No out-of-battle stamina or energy timers on campaign play.

## 3. Wardens

Each Warden differs in **attack behaviour**, **targeting**, **status effect** and **ability**, not only colour.

| Warden | Affinity | Attack behaviour | Default target | Effect / passive | Ability (charge-triggered) |
|---|---|---|---|---|---|
| Pyra | Flame | Lobbed fireball, 1.6 m splash | Densest group | Burn: 4 dmg/s per stack, stacks to 3, 3 s | **Inferno Wave**: 60 damage + full Burn to every enemy within 3 m of the densest group in range |
| Glacien | Frost | Ice bolt, single target | First (nearest the Core) | Chill: −30% speed for 2 s; 5 Chills = Freeze 1.5 s | **Frozen Ground**: 3 m zone at the densest group, −70% speed for 6 s |
| Volt | Storm | Instant lightning, chains 3 jumps (3.5 m), −25% per jump | Closest | 20% crit, ×2 | **Thunderstorm**: 3.5 m zone strikes a random enemy every 0.4 s for 5 s (20 dmg, can crit) |
| Thorn | Nature | Fast thorn bolts (2.5/s) | Strongest (highest HP) | Poison: 1.5% max HP/s per stack, stacks to 5, 4 s | **Rooted Dominion**: roots every enemy within 3 m of the densest group for 2.5 s |
| Aegis | Light | Shockwave hitting every enemy within 6 m | First | Guard (passive): +3 regenerating Core shield (1 point / 5 s) | **Sanctuary Shield**: +6 Core shield for 15 s and knocks enemies within 6 m of the Core 4 m back |
| Solara | Light | Instant light beam | First | Radiance (passive): orthogonal neighbours attack 20% faster | **Radiant Restoration**: heals the Core by 3 and every Warden attacks 40% faster for 6 s |

Rules (Stage 3, all in `src/simulation/`):
- Abilities charge by attacking (`charge_attacks` in each Warden's data, 10 to 30 attacks). The player triggers a full ability from the Warden panel. Targeted abilities need an enemy in range and keep their charge if there is none.
- Damage over time ignores armour and is dealt in pulses every 0.5 s. Re-applying an effect refreshes its duration and adds a stack up to the cap.
- Slows multiply (Chill × Frozen Ground). Freeze and Root stop movement entirely.
- Breaches hit the temporary shield first, then Guard shields, then the Core.
- Solara's "cleanse" is deferred to Stage 5, when enemies first get abilities that disable Wardens (KI-017).

### Merging and ranks (added 15 Dec 2026, Luke's direction)

- A card summons a **rank 1** Warden of that type on an empty tile.
- Drag a Warden onto another Warden of the **same type and same rank**, or select one and tap the other, to merge them. Both leave; a Warden of the **next rank**, drawn at random from the deck, appears on the target tile, and the other tile is freed. Merging is free.
- Each rank adds +25% damage (DamageCalculator.TIER_BONUS) and +10% attack speed (`BattleConfig.rank_attack_speed_bonus`). Abilities scale their damage with rank too. The highest rank is `BattleConfig.max_rank` (7).
- When a Warden is selected, tiles holding a valid merge partner glow. Each Warden shows its rank on a medallion above it.
- The random draw uses the battle's seeded RNG, so battles stay reproducible.

## 4. Resonance Formations (signature system)

### Rules
1. A **link** forms between two Wardens on **orthogonally adjacent** tiles when a `ResonanceRule` exists for their affinity pair (order-independent).
2. Links are stored as a set keyed by `(min(cell_a, cell_b), max(cell_a, cell_b))`, so the same link can never be counted twice.
3. The whole graph is **recomputed** after any board change (place, move, swap, dismiss, upgrade). 15 cells and at most 22 adjacencies make a full recompute trivially cheap and far less bug-prone than incremental updates.
4. **Link strength** = `min(tier_a, tier_b)`, so upgrades strengthen links.
5. Each Warden receives the bonuses of all its links. Bonuses of the same type add, then clamp to a per-stat cap in `BalanceConfig`.
6. A Warden with 2+ links of the same rule gains a small "harmonic" bonus (encourages lines and clusters, not just pairs).

### Starting rule set

| Pair | Bonus |
|---|---|
| Flame + Flame | Burn damage +25%, burn stacks +1 |
| Frost + Frost | Chill duration +40% |
| Storm + Storm | Chain +1 target |
| Nature + Nature | Poison tick rate +25% |
| Light + Light | Core shield regen +30% |
| Frost + Storm | "Superconduct": hits on chilled enemies deal +35% Storm damage and can chain through frozen enemies |
| Nature + Light | Healing and shields +30%; Thorn roots last longer |
| Flame + Frost | "Thermal Burst": burning enemies that get chilled (or vice versa) explode for area damage, 2 s internal cooldown |
| Flame + Nature | Poisoned enemies take +20% burn damage |
| Storm + Light | Crits restore 1 Energy (capped per second) |
| Void + Storm | Crit damage +50% (active once a Void Warden exists) |
| Any other pair | No link (no line drawn) |

### Presentation
- Active links are drawn as glowing beams between tile centres, coloured by the pair's affinities, kept low and thin so they never hide enemies.
- Selecting a Warden shows its links and a **Resonance panel** on the right listing each active bonus in plain language.
- During drag/placement, a **preview** shows which links would form at the hovered tile before you commit.

## 5. Enemies (Stage 5)

Stage 2 values (provisional): Hollowling 40 health, 2.2 m/s, 4 Energy, 1 Core damage. Brute 220 health, 1.1 m/s, 4 armour, 12 Energy, 3 Core damage. The Shattered Crossing wave set has 3 waves and 49 enemies, with 15 s of preparation and 6 s between waves.


| Enemy | Role |
|---|---|
| Hollowling | Basic, fast, weak; comes in swarms |
| Brute | Slow, heavy armour (flat damage reduction) |
| Rift Stalker | Periodically phases out (untargetable 1 s) |
| Disruptor | Pulses to silence nearby Wardens briefly |
| Void Carrier | On death, splits into Hollowlings |
| Rift Titan | Boss: three phases, ground slams that disable a row, summons |

## 6. Damage pipeline

`base damage × tier multiplier × (1 + resonance bonuses) × crit → minus armour (flat, min 1) → × vulnerability (status effects) → applied`. One function, fully unit-tested.

## 7. Tactical upgrades

Per Warden type, 4 tiers in battle, costs rising (100/200/350). Each tier: +damage, and at tier 3 a behaviour upgrade (e.g. Volt +1 chain).

## 8. Progression (Stage 7) and free-to-play

Gold, Warden Essence and XP earned only by playing. Warden levels raise base stats modestly; matchmaking-free campaign means no competitive pay-to-win pressure. Cosmetics never change stats.
