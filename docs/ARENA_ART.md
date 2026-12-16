# Arena art plan

The arena works with no art files: everything is drawn or built in code. Painted
PNGs make it look like the illustrated mockup. All art must be original.

## Pass 1 (done): HUD, Summon button and board skins

Put these in `res://assets/ui/arena/`. Each one is optional, and a missing file
falls back to the drawn style. `ArenaSkin` (`src/cards/presentation/arena_skin.gd`)
lists the names and the 9-slice margins.

| File | Size (suggested) | Used as |
|---|---|---|
| `hud_pill.png` | 96×64, 9-slice 24/18 | Trophy and gold pills |
| `hud_banner.png` | 128×96, 9-slice 28/24/28/28 | Red wave banner |
| `hud_bar_bg.png`, `hud_bar_fill.png` | 48×24, 9-slice 12/8 | Wave/boss bar |
| `mana_pill.png` | 128×64, 9-slice 28/20 | Mana readout |
| `avatar_frame.png` | 128×128 | Gold frame over the portrait |
| `heart_full.png`, `heart_empty.png` | 64×64 | Gate hearts |
| `summon_button.png` (+ `_hover`, `_pressed`, `_disabled`) | 500×344 | Summon face per state |
| `summon_glow.png` | 512×512, soft alpha | Halo behind Summon |
| `board_tile.png` | 256×256 | Tile tops (3D material) |
| `board_frame.png` | 512×128, tiles in X | Board frame wood (3D material) |

The board is 3D, so its skins are material textures, not StyleBoxTextures.

## Later passes (planned)

- **Pass 2, island and path landmarks:** texture swaps for grass, cliff and cobble
  (`assets/environment/island/`), plus portal, gate and tower detail.
- **Pass 3, comic outline look:** an inverted-hull outline shader and toon
  shading on units, enemies and props, generated in code.
- **Pass 4, beams and particles:** brighter attack trails and impact bursts
  (CardVfx).
- **Painted portraits and figures:** only if you want hand-drawn characters.
  That would need production art in `assets/production/`.

## Unit sprite sheets (8 directions)

`assets/cards/sprites/<card_id>.png` holds one sheet per card, rendered by
`tools/render_sprite_sheets.gd` from the same procedural UnitRig figures used in
battle (all original art, nothing third-party).

- 256×256 frames, transparent background, rendered at 2× with 8× MSAA and
  Lanczos-downscaled.
- Look: stylised 2D casual-fantasy painting, for the sprites only.
  `src/vfx/painted_toon.gdshader` gives hard light bands with violet-shifted
  shadows, a painted highlight, a warm rim and a soft top-to-bottom gradient.
  The figures also get a thick warm-dark outline and a soft contact shadow,
  under one warm key light from a low 20° camera.
- Columns (facing): down, down_right, right, up_right, up, up_left, left, down_left.
- Rows: 4 idle frames (loop, 4 fps), then 4 attack frames (windup, strike,
  follow-through, recover; 12 fps).
- One fixed orthographic camera per card (30° down), so the feet stay on the
  same pixel in every frame. That pixel is the card's `pivot` in
  `assets/cards/sprites/sprite_sheets.json`.
- `CardSpriteSheet.frames(card_id)` builds a `SpriteFrames` with animations
  `idle_<facing>` / `attack_<facing>`; `CardSpriteSheet.facing_for(dir)` maps a
  screen direction to a facing.
- The sheets (~25 MB) are left out of the web export until the game uses them
  (`exclude_filter` in export_presets.cfg).

Re-render after changing a figure (needs a display, not `--headless`):

    xvfb-run -a godot --path . --rendering-method gl_compatibility \
      -s res://tools/render_sprite_sheets.gd [-- --only=<card_id>]

## Painted unit art (generated)

Painted units come from an image generator using the prompts in the art style
guide (Claude Doc "Riftwarden unit art: style guide, prompts and Godot sprite
pipeline"). Each unit has its own folder, keyed by its card id:

    assets/units/<faction>/<card_id>/<card_id>_{up,down,left,right}.png
    assets/units/<faction>/<card_id>/<card_id>_portrait.png

Faction folders: `iron_gear`, `verdant_wilds`, `abyssal_choir`, `sunforged`.
Every view is a 512 x 512 transparent PNG, about 360 px tall, with the feet
centred on x = 256 and the lowest pixel on y = 448. All four views of a unit
share one scale factor.

### From a turnaround sheet (2 x 2 per unit)

    python3 tools/slice_unit_sheet.py SHEET --region x0,y0,x1,y1 --id <card_id> \
        [--layout "up,down;left,right"]

`--layout` names the view in each cell, row by row. Check which way the side
views really face: the first sheet had the Sporeling's sides the other way
round (`"up,down;right,left"`). The tool keys the green out (green excess, so
green characters and glows stay solid), despills the edges, checks nothing
touches the cell edge, and prints a JSON report. Then run
`godot --headless --path . --import`.

### From single paintings

Save `assets/units/source/<card_id>_<view>.png` (no suffix means `right`) on
flat green and run `godot --headless --path . -s res://tools/import_unit_art.gd`.

### In the game

- `UnitArt.has_art(id)` is true only when all four views exist. Then
  `CardUnitView` adds a `UnitSprite` (a billboard `Sprite3D`) and hides the
  procedural rig. The rig keeps running unseen, so facing, attack timing and
  projectile muzzles are unchanged.
- `UnitSprite.animate()` picks the view from the unit's facing relative to the
  camera (`UnitArt.view_for_yaw`) and adds idle bob, wind-up, strike lunge,
  cast glow and jam shake from the existing `UnitAnimState`.
- `CardPortraits` prefers `<card_id>_portrait.png` on cards.
- Units without art keep their procedural figure.

Integrated so far: `ig_tinkerer_pip`, `vw_sporeling`, `ac_bellringer`.

## Bright "Vibrant Tower Arena" palette and stage looks

The menus, HUD and arena use a bright daytime palette: meadow green `#8AC946`,
warm sand/stone `#D8B77C`, sky/water blue `#57C4E5`, violet magic `#B45CFF`,
gold/amber highlights and dark ink outlines `#2B241B` (`MenuTheme`,
`OrnateStyle`, `CardArenaHud`). Panels are parchment with ink text; light
text (titles, buttons) gets the ink outline.

Each world stage has its own arena look in `StageLook`
(`src/cards/presentation/stage_look.gd`): grass, path, kerb, cliff, tree,
water, accent and gate colours, a matching sky, and a list of props.
`CardArena` applies it before building `SkyIsleView`. Every stage has two
streams from spring ponds that spill off the island as waterfalls, with a
stone bridge where each crosses the path, lamp posts with bunting at the
board, and banners at the portal and gate. Stages differ by their landmarks:
crystals and an archway (Shattered Crossing), spinning gears (Cogspire
Foundries), giant mushrooms (Sporewood Thicket), floating-gem obelisks
(Abyssal Vaults) and sun pillars (Dawnspire Citadel).

Custom addition (presentation only): StageLook and the stage props. The
simulation, routes and board never read them.
