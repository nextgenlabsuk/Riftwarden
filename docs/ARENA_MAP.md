# ArenaMap (2D portrait arena from JSON)

`scenes/ArenaMap.tscn` + `src/arena_map/arena_map.gd` build a 720×1280 portrait
arena at runtime from `data/arenas/enchanted_courtyard.json`.

## The battle uses it

Since PR 21 the menu's Battle button opens `scenes/card_arena_2d.tscn`
(`CardArena2D`, `src/cards/arena2d/`). It runs the same `CardBattle` and
`CardWaveRunner` as the 3D arena, so summon, merge, waves, Mana, hearts and
results are unchanged; only the presentation is 2D:

- units (`UnitView2D`) stand on the map's slots: card portrait on a faction
  disc with the rank badge; twins glow, the selected unit's slot lights up;
- enemies (`EnemyView2D`) walk the map's Path2D, progress mapped from
  `battle.track_length` onto the curve's length;
- `ArenaFx2D` draws shots (straight, lobbed or beams per `UnitLook` attack),
  bursts, captions, star/ward/stun/web tile marks, tethers and road hazards;
- the portrait `CardArenaHud` sits on top; the camera fits the arena into the
  HUD's free area, sat just above the Summon dock. The map's placeholder UI
  zones, slot labels and captions are hidden in battle.

The 3D arena (`scenes/card_arena.tscn`) is kept, with its tests, but the menu
no longer opens it. Screenshot: `tests/visual/capture_arena_2d.gd` (same flags
as `capture_arena.gd`).

## What is read from the JSON

| JSON field | Used for |
|---|---|
| `viewport` | map size; the built-in `Camera` fits it into any window (`fit_camera`) |
| `grid_config.slots` | one `ArenaSlot` (Area2D, tappable) per entry, centred on `x,y` |
| `grid_config.tile_size_px` | slot size and collision shape |
| `enemy_path.waypoints` | `EnemyPath` (Path2D) Curve2D, in `index` order |
| `enemy_path.path_width_px` | road width |
| `enemy_path.spawn_point` / `goal_point` | `SpawnPoint` (portal) and `GoalPoint` (gate) markers |
| `ui_zones` | dashed placeholder outlines (`show_ui_zones`), `get_ui_zone(name)` |
| `gameplay_rules_metadata.starting_hearts` | hearts row beside the gate |

`tilemap_layout_12x16` is kept (`get_tile_layout()`) but not drawn: it has 8
rows, not 16, and its cells do not line up with the pixel coordinates.

## Art slots (Inspector → Art)

`scenes/ArenaMap.tscn` ships painted textures for every slot from
`assets/arena/enchanted_courtyard/`: tiled mossy grass, the same lawn mown for
the courtyard, sandstone lane straights and corners with engraved lane
chevrons, a thick mossy stone border wall, a violet rune portal, a stone gateway,
stone-framed slot pads (one idle, one lit gold when selected) and a crystal
heart. Every slot falls back to a placeholder shape when its texture is
cleared.

| Export | Drawn as |
|---|---|
| `grass_texture` | tiled over the whole viewport |
| `courtyard_texture` | tiled inside the arena frame |
| `path_straight_texture` | road, tiled along each segment; art runs **left → right** |
| `path_corner_texture` | road corner; art joins the **bottom and right** edges (┌), rotated per turn |
| `border_texture` | stone wall band around the arena, `border_width` thick; art runs left → right, so its height should match `border_width` (30 px) |
| `portal_texture`, `gate_texture` | Sprite2D on the markers, scaled to `portal_size` / `gate_size` |
| `slot_empty_texture`, `slot_selected_texture` | slot pads |
| `heart_texture` | each heart (lost hearts are greyed) |

## Script API

- Signals: `slot_pressed(slot)`, `selection_changed(slot)`, `map_loaded`.
- `load_map(path)`, `get_slot(row, col)`, `get_slot_by_id(id)`, `slot_at(point)`,
  `get_empty_slots()`, `select_slot(slot)`, `spawn_follower()` (a PathFollow2D
  at the portal; raise `progress` to walk to the gate), `get_path_length()`.
- `ArenaSlot.place_unit(node)` / `take_unit()` park a unit node on a pad.

Tapping a slot selects it; tapping it again clears the selection. Summon and
merge rules stay in the card engine (`docs/CARD_ENGINE.md`); this scene does
not choose units or tiles.

## Custom additions (presentation only)

- Direction chevrons on the placeholder road, `r,c` slot labels, and the
  hearts row position (left of the gate) are not in the JSON.
- The data file was renamed from the supplied file name to
  `enchanted_courtyard.json`, and its `game_style` value was changed to
  `merge_tower_defense`, to keep third-party names out of the project.

## Known data issue

Column 4 slots (x = 600, 544–656 px) overlap the right-hand road, whose inner
edge is at 644 px (676 − 64/2). The grid is 576 px wide from x = 80, but the
gap between the roads is only 568 px. Left as supplied; fix in the JSON by
narrowing `slot_spacing_px`/`tile_size_px` or moving the right road out.

Screenshot: `godot --path . --resolution 720x1280 -s res://tests/visual/capture_arena_map.gd -- --out=<png> [--art] [--debug]` (needs xvfb).

## Battle top section (approach scenery and top bar)

Above the track the battle paints the Shattered Crossing from Luke's battle
mockup (`assets/ui/source/battle_mockup.png`, cleaned by
`tools/build_battle_approach.py` into `assets/ui/battle/approach_crossing.jpg`).
`ApproachScenery` sits the picture on the track's frame and stretches it a
little wider than the frame, so tall and wide phones see scenery to every edge.

Custom addition (presentation only): the next enemies to spawn walk down the
painted path (`CardWaveRunner.upcoming()` gives their spawn times), fading out
where the path meets the track as the real enemy leaves the portal. Spawning,
the road and timings are unchanged.

The top bar is one row: hearts | WAVE X / Y · STAGE with the boss bar and the
wave timer under it | 1x / 2x and Pause (Resume, Leave battle). 2x runs the
same fixed simulation steps twice as fast. The unit card opens on the left
under the bar; an empty tile, the scenery or Escape closes it, and Escape
pauses when no card is open. Rising captions never overlap: a repeat over the
same spot is dropped and at most two stack.
