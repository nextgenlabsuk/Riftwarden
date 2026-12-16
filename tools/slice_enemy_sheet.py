#!/usr/bin/env python3
"""Cut Luke's 8-directional enemy sheet into one transparent atlas.

The source (assets/enemies/source/enemy_sheet_8dir_source.png, 1344 x 756,
16 Dec 2026) has a header row, then one row per enemy and one column per
direction, painted on a dark grey-blue grid. The background is keyed by
colour and flood-filled in from each cell's edge, using the same keying as
tools/slice_ui_kit.py with a darker background family.

    python3 tools/slice_enemy_sheet.py [--sheet SHEET.png]

Writes:
  assets/enemies/enemy_atlas_8dir.png   rows = ROWS, columns = DIR8_ORDER,
                                        CELL x CELL each, feet on BASELINE
  assets/enemies/enemy_atlas_8dir.json  the layout, read by EnemyArt

All enemies share one scale, so their relative sizes match the sheet.
Needs Pillow, numpy and scipy.
"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import slice_ui_kit as kit  # noqa: E402

ROOT = kit.ROOT
DIR8_ORDER = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
ROWS = ["gear_grunt", "spore_spitter", "rift_creeper", "bell_wraith", "rust_juggernaut"]
# Grid lines measured on the source sheet.
COL_X = [41, 199, 357, 514, 672, 830, 987, 1145, 1303]
ROW_Y = [118, 238, 358, 478, 598, 732]
CELL = 160
BASELINE = 150
SCALE = 1.0


def dark_family(rgb):
    """The sheet's grey-blue background and its slightly lighter grid lines."""
    c = rgb * 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    hi = c.max(-1)
    lo = c.min(-1)
    return (b >= g - 3) & (g >= r + 4) & (b - r >= 10) & (b - r <= 40) & (hi - lo <= 40) & (hi <= 120) & (hi >= 22)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sheet", default=os.path.join(ROOT, "assets", "enemies", "source", "enemy_sheet_8dir_source.png"))
    args = parser.parse_args()
    kit.slate_family = dark_family
    sheet = kit.load(args.sheet)
    atlas = np.zeros((CELL * len(ROWS), CELL * len(DIR8_ORDER), 4))
    for row, enemy in enumerate(ROWS):
        for col, direction in enumerate(DIR8_ORDER):
            box = (COL_X[col] + 3, ROW_Y[row] + 3, COL_X[col + 1] - 2, ROW_Y[row + 1] - 2)
            sprite = kit.key_box(sheet, box)
            frame = kit.on_canvas(sprite, SCALE, CELL, BASELINE)
            atlas[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL] = frame
    out_png = os.path.join(ROOT, "assets", "enemies", "enemy_atlas_8dir.png")
    kit.to_image(atlas).save(out_png)
    layout = {
        "cell": CELL,
        "baseline": BASELINE,
        "columns": DIR8_ORDER,
        "rows": ROWS,
        "source": "assets/enemies/source/enemy_sheet_8dir_source.png",
    }
    with open(os.path.join(ROOT, "assets", "enemies", "enemy_atlas_8dir.json"), "w") as f:
        json.dump(layout, f, indent=2)
        f.write("\n")
    print("wrote", os.path.relpath(out_png, ROOT))


if __name__ == "__main__":
    main()
