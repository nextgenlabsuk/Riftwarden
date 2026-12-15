# Unit paintings (source)

Drop one generated painting per unit here, named by card id:
`ig_tinkerer_pip.png`, `vw_sporeling.png`, ... (png, jpg or webp).

- Character facing right, three-quarter view, whole body in frame.
- Flat background, pure green #00FF00 preferred.
- Any size; 1024 x 1024 is ideal.

Then run:

    godot --headless --path . -s res://tools/import_unit_art.gd

Output: `assets/units/<card_id>.png` (512 x 512 master) and
`assets/units/<card_id>_256.png` (in-game size), transparent, centred, with
the feet on y = 448 (y = 224 in the 256 version). See docs/ARENA_ART.md.
