#!/usr/bin/env python3
"""Slice a generated unit turnaround sheet into four directional sprites.

A sheet holds one or more units on a flat chroma-green background. Each unit
is a 2 x 2 block of views. The default layout is:

    up    down
    left  right

For one unit:

    python3 tools/slice_unit_sheet.py SHEET --region X0,Y0,X1,Y1 --id ig_tinkerer_pip

writes assets/units/<faction>/<id>/<id>_{up,down,left,right}.png and
<id>_portrait.png. The steps are:

1. Key the green out using the pixel's "green excess" (g - max(r, b)). Green
   characters, leaves and glows stay solid, and only the screen goes. Soft
   edge pixels are un-mixed from the key colour (despill), so outlines keep
   their own colour.
2. Split the region into the 2 x 2 views along the empty gaps between them.
3. Check that no view touches the edge of its cell (a crop would cut limbs).
4. Scale all four views by one shared factor (the largest view fits
   TARGET_HEIGHT x MAX_WIDTH), so proportions match between directions.
5. Place each view on a CANVAS x CANVAS transparent canvas: feet (the centre
   of the bottom rows) at x = CANVAS / 2, the lowest pixel on y = BASELINE.
6. Report any green left behind and any view that would leave the canvas.

Needs Pillow and numpy. Same constants as tools/import_unit_art.gd and
src/cards/presentation/unit_art.gd.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image

CANVAS = 512
BASELINE = 448
TARGET_HEIGHT = 360
MAX_WIDTH = 440
MARGIN = 12
GREEN_SOLID = 0.35
GREEN_CLEAR = 0.85
EDGE = 2
ALPHA_FLOOR = 0.02
FACTIONS = {"ig": "iron_gear", "vw": "verdant_wilds", "ac": "abyssal_choir", "sf": "sunforged"}
DEFAULT_LAYOUT = [["up", "down"], ["left", "right"]]


def key_green(rgb):
    """Return RGBA float image with the chroma green keyed out and despilled."""
    corners = np.concatenate([rgb[:8, :8].reshape(-1, 3), rgb[:8, -8:].reshape(-1, 3),
                              rgb[-8:, :8].reshape(-1, 3), rgb[-8:, -8:].reshape(-1, 3)])
    key = np.median(corners, axis=0)
    excess = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
    alpha = np.clip((GREEN_CLEAR - excess) / (GREEN_CLEAR - GREEN_SOLID), 0.0, 1.0)
    soft = (alpha > 0.0) & (alpha < 1.0)
    out = rgb.copy()
    a = alpha[soft][:, None]
    out[soft] = np.clip((rgb[soft] - key[None, :] * (1.0 - a)) / a, 0.0, 1.0)
    out[alpha <= 0.0] = 0.0
    # Edge despill: pixels within EDGE px of the background lose leftover
    # green cast (the thin green line generators leave around outlines).
    # Interior greens (leaves, caps, glows) are untouched.
    clear = alpha < 0.5
    near = clear.copy()
    for dy in range(-EDGE, EDGE + 1):
        for dx in range(-EDGE, EDGE + 1):
            near |= np.roll(np.roll(clear, dy, 0), dx, 1)
    edge = near & ~clear
    cap = np.maximum(out[..., 0], out[..., 2]) + 0.06
    fix = edge & (out[..., 1] > cap)
    out[..., 1] = np.where(fix, cap, out[..., 1])
    return np.dstack([out, alpha]), key


def gaps(profile, min_len=4):
    found, start = [], None
    for i, v in enumerate(profile):
        if v == 0 and start is None:
            start = i
        elif v > 0 and start is not None:
            if i - start >= min_len:
                found.append((start, i))
            start = None
    if start is not None and len(profile) - start >= min_len:
        found.append((start, len(profile)))
    return found


def split(profile):
    """Index to cut a 1-D occupancy profile into two halves: the middle of the
    widest inner gap, or the emptiest column near the middle if none."""
    n = len(profile)
    inner = [g for g in gaps(profile) if g[0] > 0 and g[1] < n]
    if inner:
        best = max(inner, key=lambda g: (g[1] - g[0]) - abs((g[0] + g[1]) / 2 - n / 2) * 0.2)
        return (best[0] + best[1]) // 2
    lo, hi = n // 3, 2 * n // 3
    return lo + int(np.argmin(profile[lo:hi]))


def bbox(mask):
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return None
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def slice_region(rgba, region, layout):
    x0, y0, x1, y1 = region
    block = rgba[y0:y1, x0:x1]
    solid = block[..., 3] > 0.05
    row_cut = split(solid.sum(1))
    cells = {}
    for r, (top, bottom) in enumerate([(0, row_cut), (row_cut, block.shape[0])]):
        band = solid[top:bottom]
        col_cut = split(band.sum(0))
        for c, (left, right) in enumerate([(0, col_cut), (col_cut, block.shape[1])]):
            cell = block[top:bottom, left:right]
            box = bbox(cell[..., 3] > 0.02)
            if box is None:
                raise SystemExit("empty view %s in region %s" % (layout[r][c], region))
            cells[layout[r][c]] = (cell, box)
    return cells


def feet_x(alpha, box):
    """Horizontal centre of the bottom 12% of the figure (where it stands)."""
    bx0, by0, bx1, by1 = box
    rows = max(2, int((by1 - by0) * 0.12))
    foot = alpha[by1 - rows:by1, bx0:bx1]
    weights = foot.sum(0)
    if weights.sum() <= 0:
        return (bx0 + bx1) / 2
    return bx0 + (weights * (np.arange(bx1 - bx0) + 0.5)).sum() / weights.sum()


def to_image(arr):
    return Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")


def premultiplied_resize(arr, size):
    """Resize RGBA without dark or green halos: work in premultiplied alpha."""
    pre = arr.copy()
    pre[..., :3] *= pre[..., 3:4]
    img = Image.fromarray(np.clip(pre * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")
    img = img.resize(size, Image.LANCZOS)
    out = np.asarray(img).astype(np.float64) / 255.0
    a = out[..., 3:4]
    out[..., :3] = np.where(a > 0.001, np.clip(out[..., :3] / np.maximum(a, 1e-6), 0, 1), 0)
    out[out[..., 3] < ALPHA_FLOOR] = 0.0  # drop resampling haze so edges are exact
    return out


def process(sheet_path, region, card_id, out_root, layout=DEFAULT_LAYOUT):
    rgb = np.asarray(Image.open(sheet_path).convert("RGB")).astype(np.float64) / 255.0
    rgba, key = key_green(rgb)
    cells = slice_region(rgba, region, layout)
    report = {"card_id": card_id, "key": [round(float(v), 3) for v in key], "views": {}}
    for name, (cell, box) in cells.items():
        bx0, by0, bx1, by1 = box
        h, w = cell.shape[:2]
        touches = bx0 <= 0 or by0 <= 0 or bx1 >= w or by1 >= h
        report["views"][name] = {"source_box": [int(bx0), int(by0), int(bx1), int(by1)], "touches_cell_edge": bool(touches)}
    tallest = max(b[3] - b[1] for _, b in cells.values())
    widest = max(b[2] - b[0] for _, b in cells.values())
    scale = min(TARGET_HEIGHT / tallest, MAX_WIDTH / widest)
    report["scale"] = round(scale, 4)
    folder = os.path.join(out_root, FACTIONS[card_id[:2]], card_id)
    os.makedirs(folder, exist_ok=True)
    for name, (cell, box) in cells.items():
        bx0, by0, bx1, by1 = box
        pad = 2
        crop = cell[max(0, by0 - pad):by1 + pad, max(0, bx0 - pad):bx1 + pad]
        size = (max(1, round(crop.shape[1] * scale)), max(1, round(crop.shape[0] * scale)))
        small = premultiplied_resize(crop, size)
        sbox = bbox(small[..., 3] > 0.02)
        fx = feet_x(small[..., 3], sbox)
        canvas = np.zeros((CANVAS, CANVAS, 4))
        ox = int(round(CANVAS / 2 - fx))
        oy = BASELINE - sbox[3]
        clipped = ox + sbox[0] < 0 or ox + sbox[2] > CANVAS or oy + sbox[1] < 0
        ys, xs = slice(max(0, oy), min(CANVAS, oy + size[1])), slice(max(0, ox), min(CANVAS, ox + size[0]))
        canvas[ys, xs] = small[ys.start - oy:ys.stop - oy, xs.start - ox:xs.stop - ox]
        path = os.path.join(folder, "%s_%s.png" % (card_id, name))
        to_image(canvas).save(path)
        excess = canvas[..., 1] - np.maximum(canvas[..., 0], canvas[..., 2])
        leftover = int(((canvas[..., 3] > 0.5) & (excess > GREEN_SOLID) & (canvas[..., 1] > 0.8)).sum())
        used = bbox(canvas[..., 3] > 0.02)
        report["views"][name].update({
            "file": os.path.relpath(path, out_root),
            "bbox": [int(v) for v in used],
            "height": int(used[3] - used[1]),
            "clipped_by_canvas": bool(clipped),
            "corner_alpha": float(canvas[:8, :8, 3].max()),
            "green_screen_pixels": leftover,
        })
        if name == "down":
            fig = canvas[used[1]:used[3], used[0]:used[2]]
            side = min(fig.shape[1], int(fig.shape[0] * 0.62))
            cx = int(round(CANVAS / 2 - used[0]))
            left = int(np.clip(cx - side // 2, 0, max(0, fig.shape[1] - side)))
            head = fig[:side, left:left + side]
            square = np.zeros((side + 16, side + 16, 4))
            square[8:8 + head.shape[0], 8:8 + head.shape[1]] = head
            portrait = premultiplied_resize(square, (256, 256))
            to_image(portrait).save(os.path.join(folder, "%s_portrait.png" % card_id))
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("sheet")
    parser.add_argument("--region", required=True, help="x0,y0,x1,y1 of the unit's 2x2 block in the sheet")
    parser.add_argument("--id", required=True, help="card id from character_cards.json")
    parser.add_argument("--layout", default="up,down;left,right")
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "assets", "units"))
    args = parser.parse_args()
    if args.id[:2] not in FACTIONS:
        raise SystemExit("unknown faction prefix in %s" % args.id)
    layout = [row.split(",") for row in args.layout.split(";")]
    region = [int(v) for v in args.region.split(",")]
    report = process(args.sheet, region, args.id, os.path.normpath(args.out), layout)
    print(json.dumps(report, indent=2))
    bad = [n for n, v in report["views"].items() if v["touches_cell_edge"] or v["clipped_by_canvas"]]
    if bad:
        print("WARNING: views that may be cropped: %s" % ", ".join(bad), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
