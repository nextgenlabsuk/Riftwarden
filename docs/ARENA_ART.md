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
pipeline"). To bring them in:

1. Save each painting as `assets/units/source/<card_id>.png` (or jpg/webp):
   facing right, three-quarter view, whole body, flat background (pure green
   #00FF00 is best; green characters stay solid because the key uses "green
   excess", not plain colour distance).
2. Run `godot --headless --path . -s res://tools/import_unit_art.gd`
   (`-- --only=<card_id>` for one).
3. You get `assets/units/<card_id>.png` (512 master) and `<card_id>_256.png`:
   transparent, centred, 360 px tall in the master, feet on y = 448 (224 at 256).
4. Load with `UnitArt.texture(card_id)`; `UnitArt.feet_offset(size)` puts a
   Sprite2D's origin at the feet. Missing art returns null (procedural fallback).
