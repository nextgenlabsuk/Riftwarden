# Card engine and portrait menu

This document covers the faction card system built from `data/cards/character_cards.json` (schema 1.0.0). That file is the single source of truth: 20 cards across 4 factions. Unit ids are used exactly as written in it.

## Code map

| Piece | File |
| --- | --- |
| Card registry: load, validate, index by faction, rarity and role | `src/cards/card_registry.gd` |
| Stat calculator, `get_unit_stats(registry, card_id, rank, power)` | `src/cards/card_stats.gd` |
| Unit instance: cooldowns, counters, stacks, buffs, shields, debuffs | `src/cards/card_unit.gd` |
| Unit factory, `spawn_unit(card_id, tile_index, rank)` | `src/cards/card_unit_factory.gd` |
| Ability lookup map (card id → handler) | `src/cards/card_abilities.gd` |
| One handler per card | `src/cards/abilities/*.gd` |
| Event dispatcher (JSON trigger → when a handler runs) | `src/cards/combat/card_ability_dispatcher.gd` |
| Battle: board, track, enemies, mana, summon, merge, power | `src/cards/combat/card_battle.gd` |
| 5×3 board and tile modifiers | `src/cards/combat/card_board.gd` |
| Enemy statuses | `src/cards/combat/card_enemy.gd` |
| Player profile, quests, shop, card text | `src/meta/*.gd` |
| Card levels and upgrades | `src/meta/card_progression.gd` |
| Chests (shop + timed slots) | `src/meta/chest_system.gd` |
| Trophy Road milestones | `src/meta/trophy_road.gd`, `data/progression/trophy_road.json` |
| Leaderboards (mock) | `src/meta/leaderboard.gd` |
| Portrait menu and unit inspector | `src/meta/main_menu.gd`, `src/meta/ui/*.gd`, `scenes/main_menu.tscn` |

Run the console check with `godot --headless --path . -s res://tools/card_stats_demo.gd`.

## Rules

- **Stats.** Damage is `base × (1 + 0.15 × (power − 1)) × (1 + 0.10 × (level − 1)) × damage_per_rank^(rank − 1)`. Attack speed is `base × (1 + 0.05 × (level − 1)) × speed_per_rank^(rank − 1)`. Level is the card's collection level from the Units tab; it is fixed for the match.
  - Rank runs from 1 to 7 and power from 1 to 5. Power level 1 adds nothing, and level 5 adds +60%.
  - Abilities scale their flat numbers (crater damage, poison per second and so on) by the same multiplier.
- **Summon.** A summon costs 10 Mana, and each one after that costs 10 more. It places a random rank 1 card from the 5-card deck on a random empty tile.
- **Merge.** Two units of the same card at the same rank become a random deck card at rank + 1, up to rank 7. Units of rank 2 and above have their `merge_bonus`.
- **Gate.** The gate has 3 lives, and each enemy that leaks costs one. Kills grant Mana.
- **Determinism.** One seeded RNG drives every random choice, and the battle steps at 30 Hz.

## Triggers

| JSON trigger | When the dispatcher fires it | Cards |
| --- | --- | --- |
| `on_interval` | Every `interval_sec` | Tinkerer Pip, Coil Weaver, Mycelium Sage, Thornback Pangolin, Bellringer, Hex Scribe, Censer Bearer, Aegis Warden |
| `passive_aura_and_interval` | Same timer; the aura applies on every attack | Sylvan Archdruid |
| `on_cooldown` | When the cooldown is ready and a target exists | Bramble Hound |
| `on_attack_count` | Every Nth basic attack | Bellows Brute, Clockwork Sentinel |
| `on_stack_full` | One stack per attack, then a burst at the required count | Hollow Cantor |
| `on_hit` | After every basic attack lands | Aether Dreadnought, Sporeling, Dawn Lancer |
| `on_target_mark` / `on_marked_kill` | The handler picks the target; kills reach it | Vespers Sovereign |
| `on_merge` | When the unit is merged away | Rift Shepherd |
| `on_board_event` | Board events named in the card's `event` field | Solar Cartographer |
| `continuous_channel` | Each attack (ramp) and each step (ramp timer) | Dawnbringer Seraph |

Merge bonus triggers (`on_merge`, `on_marked_kill`, `on_shield_break`, `on_ward_break`) reach handlers through the same hooks.

## Board and track state

- **Tethers.** Coil Weaver links its own tile to the 2 nearest tiles, choosing occupied tiles first. Each linked tile zaps the enemy nearest to it once a second.
- **Star-lines.** Solar Cartographer marks 2 tiles and moves them every shift interval.
- **Wards.** Aegis Warden's wards sit on the adjacent tiles. Each charge negates one jam.
- **Craters.** Aether Dreadnought keeps one live crater at a time. It blows up when an enemy inside it stops (is stunned) or dies.
- **Scorch.** Dawnbringer Seraph leaves scorch patches, up to 3 per Seraph.

## Custom additions and interpretations

The JSON and the project rules leave the following open, so each is a placeholder to tune:

- **Saboteur enemies.** These jam a random unit's attack speed (×0.5 for 3 s every 4 s). The JSON has wards, shields and cleanses but nothing for them to block, so these enemies give them a job.
- **Track geometry.** Positions and radii are measured in tiles along a 20-tile track, and each board column faces one stretch of it.
- **Cone and beam shapes.** Bellows Brute's cone reach is `cone_radius × angle / 60°` along the track. Seraph's beam also hits enemies within half its width of the target, for unramped damage.
- **Vespers Sovereign.** It waits 1 s before marking a new enemy (the merge bonus shortens this to 0.2 s).
- **Sylvan Archdruid.** Its shield blocks one jam.
- **Rift Shepherd.** It pulls once per merge of two Shepherds.
- **Mana amounts.** Starting Mana is 50, each kill gives 10, and a power upgrade costs 100 × the current level.
- **Profile.** The new profile starts with 1,000 gold, 120 gems and every Common and Rare unlocked. The arena names, quest list, rewards, shop prices and chest odds are placeholders too.
- **Deck synergy badges.** These only count how many deck cards come from each faction. No synergy bonus is applied yet.
- **Weekend Faction Clash.** The rules shown on its screen are a design preview.
- **Waves, enemies, bosses and trophies.** These now come from `data/world/world.json`. See `docs/WORLD.md`.

## Out-of-game menus

Five tabs in an illustrated bottom bar (`MenuNavBar`): Home, Units, Battle, Clan, Shop. Quests and Settings open as dialogs (`MenuModal`). The menu shows the display title "Aetheria: Clash of Factions"; the project keeps the Riftwarden name.

The look is a deep navy and violet night sky (`LobbyBackdrop`, `src/vfx/lobby_sky.gdshader`) with gold-bordered gradient panels and buttons (`OrnateStyle`, `MenuTheme.ornate` / `style_button`). Buttons squash when pressed, the selected tab glows and pops, pages slide in and their panels fade in one by one, currency icons glint and the PLAY button pulses (`GlowButton`). Reduce motion turns all of that off.

- **Home (the lobby).** Player badge (avatar = first deck card, name, level, XP bar), currencies and settings in the top bar. The arena's floating island (`assets/ui/menu/lobby_island.png`, rendered by `tools/render_lobby_backdrop.gd`) floats in the sky with the featured deck unit on a rune circle in front of it (`FeaturedUnit`; arrows step through the deck, a tap opens the inspector). Around it: stage progress, shortcuts (Quests, Trophy Road, Chests, Ranks) with count badges, the real victory rewards for the current stage, the deck and the PLAY button.
- **Battle tab.** The Trophy Battle mode card (stage, description, waves and bosses, win and loss trophies, gold, BATTLE button), the Weekend Faction Clash card (a preview, not playable yet) and the Trophy Road. The road is a scrolling path with a card per node, lowest trophies at the bottom; it opens scrolled to the player's marker. Reward milestones (gold, gems, cards, chests) come from `data/progression/trophy_road.json` and are claimed once each. Stage nodes are drawn from `PlayerProfile.ARENAS`, which the world-stages work owns.
- **Account level.** *Custom addition:* account XP from battles (win +40, loss +12) and card upgrades (5 × the new level). Level N needs 100 + 50 × (N − 1) XP. Levels are shown on the badge only; they give no rewards.
- **Settings.** Sound effects on/off and volume, Battery saver (75 % battle resolution, no MSAA; `CardArena.apply_graphics`), Reduce motion, player name, account stats, Report a problem (opens the GitHub issues page) and Quit (desktop only). There is no music yet, so there is no music setting.
- **Card levels.** Cards start at level 1 when unlocked (0 = locked). Extra copies are spare copies. Upgrading spends copies + gold. Each level above 1 adds +10% damage and +5% attack speed. Max level 10. *Custom addition:* the copy and gold tables in `CardProgression`.
- **Deck header.** Average card level (Luke chose this over an average Mana cost, since every summon costs the same) and a faction balance badge (Pure / focus / Balanced / Mixed, display only).
- **Inspector.** The portrait is the unit's in-game 3D model (`UnitPortrait` renders `CardUnitView` in its own viewport), so it follows the unit art. It shows lore (`data/cards/card_lore.json`, *custom addition*, original text), role tags, level and copies, the upgrade cost and button, and stats for ranks 1–7 at the card's level.
- **Shop.** Four daily deals rotate at midnight: three card bundles from three factions (gold) and one gold deal (gems). Chests: Bronze, Gold and one per faction. Bought chests open at once. Chests earned from battle wins (Bronze) and the Trophy Road go into 4 slots and unlock on a timer, one at a time; gems skip the rest (1 per 10 min). *Custom addition:* timers, contents, odds and prices.
- **Units tab.** Faction filter buttons with emblems, a collected count, then the unit cards (unlocked first, by rarity). Tiles show rarity frame and gem, level, copies bar and lock state; a tapped tile pops before the inspector opens.
- **Clan tab.** Global and per-faction leaderboards by trophies, plus faction standings. *Mock data:* there's no backend, so the other 80 players are generated from a fixed seed; the player's own trophies are real. The player's faction is the one with most cards in the deck. Joining clans needs online play and is not built.
- **Save migration.** Old saves stored total copies per card; on load the first copy becomes level 1 and the rest become spare copies.

Screenshots are in `docs/screenshots/menus/`.

## Menu notes

- **Layout.** The menu runs in a 720×1280 logical space, which fits a 9:16 portrait screen. On wide screens it shows as a centred column over the full-width sky. Top and bottom bars leave room for the phone's safe areas. On phones it asks for portrait while open and landscape for battles.
- **Unfinished modes.** Only Trophy Battle is playable. The Faction Clash card is marked as a preview, with no button. The PLAY and BATTLE buttons open the 5×3 card arena with the active deck.
- **Shop.** Everything is paid with in-game gold and gems. There are no real-money purchases.
- **Quests.** Quest progress is counted from card arena events (`QuestBoard.watch`).
- **Icons.** The web build's default font has no symbol glyphs, so currency, tab and settings icons are drawn by `MenuIcon`.

## Battle arena

- **Scene.** `scenes/card_arena.tscn` with `CardArena` (`src/cards/presentation/`). Portrait (720×1280 design size). `SkyIsleView` builds the island and `CardBoardView` the board; units, enemies and effects are card views.
- **Look.** A daytime floating island (`src/vfx/day_sky.gdshader`, clouds, side islands with waterfalls). One winding cobblestone path (`data/battlefields/sky_isle_arena.tres`) runs from the violet portal at the back right, behind the board, to the golden gate and castle tower at the back left. Rune stones and trees sit by the path. The 5×3 board is carved sandstone in a dark wood frame with gold corners. All art is original and procedural (primitive meshes and shaders).
- **Bottom bar.** The bar holds only the Summon button, which shows the current cost. If the board is full, a "Board Full" toast shows and no Mana is spent.
- **Merging.** Tap a unit, then tap a glowing twin, or drag one unit onto its twin. A mismatch shows a toast.
- **HUD.** Top bar: player portrait with level shield, trophies and the gate's 3 hearts; the red wave banner (wave, next boss or the boss's health bar, stage name) with the wave timer and a GO button under it; gold and a settings cog (leaves the battle). Bottom: the Mana pill and the round gold Summon button on a wooden ledge. Tapping a unit shows its details under the top bar.
- **Waves.** `CardWaveRunner` runs the stage's 30 waves from `world.json`, with bosses on waves 15 and 30. The arena plays the stage that matches the player's trophies.
- **Old Warden battle.** The card arena replaces the card-select deploy battle from PR 5 in the menu flow. That scene is still in the repo but is no longer opened from the menu.

Screenshots are in `docs/screenshots/arena-restyle/` (before and after) and `docs/screenshots/card-menu/`.

**Custom additions (arena restyle):** the battle now runs in portrait on phones. The portrait's level shield shows the player's highest stage + 1 (there is no player level yet). The gold pill's plus is decorative (no shop link from battle yet). Enemies get simple figures by roster id (goblin, beetle, weaver, boar, construct, shade). The single path is longer on screen than the old lanes, so enemies and craters look larger and faster on screen; the simulation is unchanged.

## Unit visuals and animation

All unit art is procedural (primitive meshes and CPU particles), original, and runs on the web build's Compatibility renderer.

| Piece | File |
| --- | --- |
| Per-card look: figure, palette, idle loop, attack pose, attack and ability effects, timings | `src/cards/presentation/unit_look.gd` |
| Attack state machine (SPAWN, IDLE, WINDUP, STRIKE, RECOVER, CAST, CHANNEL, JAMMED) | `src/cards/presentation/unit_anim_state.gd` |
| Procedural figures (one builder per card), idle loops and poses | `src/cards/presentation/unit_rig.gd` |
| Effects library (projectiles, beams, slashes, cones, lightning, clouds, craters, Merge Burst) | `src/cards/presentation/card_vfx.gd` |
| Rank badge 1–7 | `src/cards/presentation/rank_badge.gd` |
| Unit view (pedestal, rig, badge, rings) | `src/cards/presentation/card_unit_view.gd` |

- **Flow.** The simulation deals damage first. `unit_attacked` asks the view's state machine for an attack; the pose winds up, and at the start of STRIKE the view emits `released` and the arena launches that card's attack effect at the target. Abilities play a CAST pose and their effect straight away. Dawnbringer Seraph's attacks hold a CHANNEL state, and the arena keeps one beam on its target that brightens with the damage ramp.
- **Rank badges.** A dark circle base with a coloured star and the number: 1 Bronze, 2 Silver, 3 Gold, 4 Cyan, 5 Purple, 6 Ruby, 7 Crown (white-gold star plus a crown). The pedestal rim uses the same tier colour and glows from rank 4.
- **Merge feedback.** Twins of the selected or dragged unit get a pulsing gold ring, a bobbing badge and a valid tile. A merge plays the golden Merge Burst (flash, dome, rings, spark and dust poof), the new rank badge rises from the tile, and the `merge_burst` sound plays.
- **Screenshots.** `tests/visual/capture_units.gd` (`--set=a`, `b`, `badges`, `merge`, `merge --burst`); images are in `docs/screenshots/unit-visuals/`.

Custom additions (not in the brief or the JSON, so open to change):

- The brief names effects for 9 cards. The other 11 use effects designed from their ability names: Mycelium Sage spore seeds and a root glow, Thornback Pangolin quills and a quill volley, Sylvan Archdruid leaf bolts and a bark dome, Bellringer sound rings and a toll wave, Hex Scribe rune bolts and rune stamps, Hollow Cantor sonic waves and a resonance burst, Rift Shepherd void orbs and a shadow vortex, Vespers Sovereign sigil bolts and a sigil mark (crimson flash on execute), Censer Bearer embers and an incense ring, Aegis Warden golden bolts and a ward shimmer, Solar Cartographer star darts and a star burst.
- Units turn to face their target while attacking and turn back to the camera when idle.
- A jammed unit shakes and shows a grey ring over its head, and holds its attack until the jam ends.
- Merged-away units shrink into their tile instead of vanishing.
