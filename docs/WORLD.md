# World of Aetheria: stages, enemies, bosses and waves

`data/world/world.json` is the single source for the world. `WorldData` (`src/world/world_data.gd`) loads and validates it, the same way `CardRegistry` handles `character_cards.json`.

## Code map

| Piece | Where |
| --- | --- |
| Loader, validator, stage lookups, trophy progression | `src/world/world_data.gd` (WorldData) |
| Spawning roster enemies and applying their traits | `src/world/world_enemies.gd` (WorldEnemies) |
| Boss behaviours, keyed by `behavior.type` | `src/world/bosses/boss_behaviors.gd` (BossBehaviors.SCRIPTS) |
| Behaviour scripts | `tile_stun.gd`, `web_traps.gd`, `heal_on_nearby_death.gd`, `pierce_absorb_burst.gd` |
| Wave plans from stage data | `src/cards/combat/card_wave_runner.gd` (CardWaveRunner) |
| Trophies, stage unlocks and rewards | `PlayerProfile.add_trophies()`, `PlayerProfile.ARENAS` (built from the stages) |
| Tests | `tests/unit/test_world_data.gd` |

To add a boss mechanic, write a `BossBehavior` script, add it to `BossBehaviors.SCRIPTS`, and add its type to `WorldData.BOSS_BEHAVIORS`.

## Factions

Each world faction links to a card faction by `card_faction`:

| Card faction | Realm | Homeland |
| --- | --- | --- |
| Iron & Gear | The Steamwork Bastion | Cogspire |
| Verdant Wilds | The Deeproot Canopy | The Great Canopy |
| Abyssal Choir | The Echoing Void | The Dark Sunder |
| Sunforged | The Celestial Citadel | Dawnspire |

## Stages

| # | Stage | Trophies | HP × | Speed × | Boss wave 15 | Boss wave 30 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Shattered Crossing | 0–199 | 1.0 | 1.0 | Golem Chief | The Great Corruptor |
| 2 | Cogspire Foundries | 200–499 | 1.35 | 1.05 | Golem Chief | Sunstone Goliath |
| 3 | Sporewood Thicket | 500–999 | 1.8 | 1.1 | The Great Corruptor | Gloom Weaver |
| 4 | Abyssal Vaults | 1000–1799 | 2.4 | 1.15 | Gloom Weaver | The Great Corruptor |
| 5 | Dawnspire Citadel | 1800+ | 3.2 | 1.2 | Sunstone Goliath | Golem Chief |

Each stage also has:
- a minion pool, weighted towards its home faction's enemies
- a miniboss rotation for waves 5, 10, 20 and 25
- a one-time unlock reward
- theme notes (terrain, path, landmarks and colours) for the art pass

## Enemies

Stage 1 (Shattered Crossing) uses the five enemies from Luke's 16 Dec spec: Gear Grunt, Spore-Spitter, Rift Creeper, Abyssal Bell-Wraith and Rust Juggernaut. They have 8-direction sprites, absolute stats and scripted waves 1, 2 and 5. See [ENEMIES.md](ENEMIES.md). The roster below is used by stages 2 to 5.

| Enemy | Tier | Kind | HP × | Speed | Mana | Trait |
| --- | --- | --- | --- | --- | --- | --- |
| Clockwork Scrapper | minion | normal | 1.0 | 1.0 | 10 | 10% armour |
| Spore-Goblin | minion | normal | 0.7 | 1.45 | 10 | Fast |
| Bramble Boar | minion | elite | 2.5 | 0.85 | 15 | Charges (×1.6 speed) below 50% HP |
| Void Beetle | minion | saboteur | 1.4 | 1.0 | 15 | Jams a random unit every 4 s |
| Steam Juggernaut | miniboss | | 8.0 | 0.65 | 60 | 30% armour |
| Thornback Grizzly | miniboss | | 8.0 | 0.7 | 60 | Rampages (×1.8 speed) below 50% HP |
| Shadow Fiend | miniboss | | 6.5 | 0.75 | 60 | Blinks 2 tiles forward every 6 s |
| Sun-Breaker | miniboss | | 7.0 | 0.7 | 60 | Barrier worth 30% of its HP soaks damage first |

## Bosses

- **Golem Chief** (`tile_stun`). Every 7 s, it stuns 2 random occupied tiles for 2.5 s. Units on those tiles neither attack nor use abilities.
- **Gloom Weaver** (`web_traps`). Every 9 s, it webs 3 random tiles for 8 s. A webbed unit attacks at 40% speed, and Summon never uses a webbed tile.
- **The Great Corruptor** (`heal_on_nearby_death`). When another enemy dies within 4 tiles of it, it heals 6% of its max HP, up to 25 times.
- **Sunstone Goliath** (`pierce_absorb_burst`). It absorbs all pierce damage. Hits under 1% of its max HP deal only 35%.

## Waves

- There are 30 waves, with bosses on waves 15 and 30 and minibosses on 5, 10, 20 and 25.
- Base HP is 70 × 1.14^(wave − 1) × the stage multiplier. Each enemy multiplies that by its own HP ×.
- Enemy count is 6 + 0.5 per wave, capped at 22.
- Minions are drawn from the stage pool, honouring `from_wave`.
- The plan for a given stage and wave is always the same. It is seeded by the stage id and wave number.

## Progression

- A win gives +30 trophies and 120 gold, plus 40 gold per stage above the first. A loss costs 10 trophies.
- Reaching a new stage pays its unlock reward once.
- Stages stay unlocked after a trophy drop, but you battle in the stage that matches your current trophies.

## Custom additions and interpretations

These go beyond Luke's brief:
- **Trophy ranges for stages 4 and 5.** The brief gives none. Abyssal Vaults is 1000–1799 and Dawnspire Citadel is 1800+.
- **Numbers.** Every number above is a placeholder to tune: HP, speed, mana, traits, boss timings, the wave growth and count, and the stage multipliers and rewards.
- **Which boss appears on which wave in each stage.**
- **Minion and miniboss traits.** The brief only names these enemies, so their armour, enrage, blink and barrier traits are invented.
- **Golem Chief.** A ward or shield blocks its stun, the same way they block a jam.
- **Gloom Weaver.** Its webs slow units and block summons.
- **The Great Corruptor.** "Heals when units die nearby" is read as enemies dying near it, because units on the grid never die.
- **Sunstone Goliath.** "Demands burst damage" is implemented as a small-hit reduction. Pierce damage means Dawn Lancer's pass-through hits.
- **Stage visuals.** All five stages still use the Shattered Crossing island. Each stage's look is described in its `theme` block, ready for an art pass.
