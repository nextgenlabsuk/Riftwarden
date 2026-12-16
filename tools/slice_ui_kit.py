#!/usr/bin/env python3
"""Cut Luke's Home-screen art sheets into game sprites.

The sheets are painted on a dark slate-blue grid (not chroma green), so the
background is keyed by colour family and flood-filled in from the edges of
each item's box: anything slate-blue that the outside can reach is
background, and the ink outlines stop the fill. Glow halos left around
items are un-mixed from the local background colour, so they fade out
instead of leaving a grey ring.

    python3 tools/slice_ui_kit.py --squad SQUAD.jpg --dir8 DIR8.png --kit KIT.png

Writes (all transparent PNGs):

  assets/units/<faction>/<id>/<id>_hero.png        Home-screen squad pose
  assets/units/<faction>/<id>/dir8/<id>_<dir>.png  8 directions (CANVAS8 square,
                                                   feet on BASELINE8, shared scale)
  assets/units/<faction>/<id>/<id>_{up,down,left,right}.png and _portrait.png
                                                   only for units that have no
                                                   painted 4-view art yet
  assets/ui/home/<prop>.png                        portal, torches, banners, plaque...
  assets/ui/kit/<icon>.png                         currencies, chests, emblems, icons

Boxes are in sheet pixels for the 1344 x 756 sheets of 16 Dec 2026. Needs
Pillow, numpy and scipy.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
FACTIONS = {"ig": "iron_gear", "vw": "verdant_wilds", "ac": "abyssal_choir", "sf": "sunforged"}
CANVAS = 512
BASELINE = 448
TARGET_HEIGHT = 360
CANVAS8 = 256
BASELINE8 = 232
HEIGHT8 = 200
HALO = 5

SQUAD_UNITS = {
    "ig_tinkerer_pip": (40, 160, 212, 402),
    "ig_bellows_brute": (218, 140, 445, 402),
    "vw_bramble_hound": (448, 185, 636, 402),
    "vw_sporeling": (642, 215, 785, 402),
    "ac_hex_scribe": (792, 165, 950, 406),
}
HOME_PROPS = {
    "portal": (985, 135, 1305, 428),
    "archway": (38, 520, 335, 700),
    "torch_wall": (372, 550, 462, 700),
    "torch_brazier": (458, 555, 562, 700),
    "banner_sun": (578, 510, 668, 696),
    "banner_crown": (664, 525, 758, 696),
    "pedestal": (766, 540, 996, 684),
    "plaque": (1016, 505, 1300, 574),
    "crates": (1016, 605, 1140, 698),
    "lanterns": (1210, 605, 1300, 698),
}
DIR8_ORDER = ["down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"]
DIR8_ROWS = ["ig_tinkerer_pip", "ig_bellows_brute", "vw_bramble_hound", "vw_sporeling", "ac_hex_scribe"]
DIR8_X0, DIR8_CELL_W = 120, 150
DIR8_Y = [112, 237, 362, 487, 612, 737]
KIT_ITEMS = {
    "trophy": (40, 115, 156, 262), "gold": (156, 120, 262, 250), "gem": (268, 115, 352, 255),
    "xp": (360, 120, 482, 258),
    "key_iron": (490, 128, 562, 200), "key_bronze": (564, 128, 640, 200),
    "key_gear": (490, 196, 566, 272), "key_leaf": (562, 196, 644, 272),
    "emblem_iron_gear": (708, 125, 838, 252), "emblem_verdant_wilds": (856, 125, 988, 252),
    "emblem_abyssal_choir": (1008, 125, 1144, 252), "emblem_sunforged": (1160, 118, 1306, 252),
    "chest_bronze": (50, 355, 225, 492), "chest_gold": (255, 352, 435, 492),
    "chest_iron_gear": (465, 345, 640, 492), "chest_verdant_wilds": (45, 535, 232, 690),
    "chest_abyssal_choir": (255, 540, 435, 690), "chest_sunforged": (460, 540, 640, 690),
    "button_play": (700, 335, 915, 418), "button_battle": (718, 428, 896, 500),
    "icon_shop": (940, 340, 1008, 400), "icon_battle": (1038, 338, 1102, 400),
    "icon_clan": (1132, 338, 1196, 400), "icon_bag": (1222, 336, 1292, 400),
    "icon_quests": (940, 430, 1010, 492), "icon_road": (1030, 430, 1108, 492),
    "icon_ranks": (1124, 430, 1200, 492), "icon_chests": (1220, 432, 1292, 492),
    "world_falls": (700, 575, 885, 725), "world_tower": (895, 572, 1010, 725),
    "world_portal": (1022, 580, 1160, 725), "world_grove": (1165, 575, 1302, 725),
}


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float64) / 255.0


def slate_family(rgb):
    """Pixels that look like the sheet's slate-blue background or grid lines."""
    c = rgb * 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    hi = c.max(-1)
    return (b >= g - 4) & (g >= r + 14) & (b - r >= 25) & (b - r <= 60) & (hi <= 175) & (hi >= 25)


def key_box(rgb, box):
    """RGBA float image of one item: background flood-filled from the box edge,
    halos un-mixed, small specks dropped."""
    x0, y0, x1, y1 = box
    crop = rgb[y0:y1, x0:x1]
    fam = slate_family(crop)
    lab, _ = ndi.label(fam)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(edge))
    # Background islands enclosed by the item (gaps between arms and legs):
    # big slate regions whose colour matches the outside background.
    outside = np.median(crop[bg], axis=0) if bg.any() else np.array([0.2, 0.27, 0.33])
    for i in range(1, lab.max() + 1):
        if i in edge:
            continue
        region = lab == i
        if region.sum() >= 40 and np.abs(crop[region].mean(0) - outside).max() < 0.07:
            bg |= region
    fg = ~bg
    # Keep only sizeable pieces (drops label fragments and grid specks).
    flab, n = ndi.label(fg)
    if n:
        sizes = ndi.sum(fg, flab, range(1, n + 1))
        keep = np.isin(flab, [i + 1 for i, s in enumerate(sizes) if s >= max(60, sizes.max() * 0.02)])
        fg = keep
    fg = ndi.binary_fill_holes(fg) & ~bg
    # Local background colour, spread from known background pixels.
    weight = ndi.gaussian_filter(bg.astype(float), 6)
    local = np.dstack([ndi.gaussian_filter(crop[..., k] * bg, 6) for k in range(3)]) / np.maximum(weight, 1e-4)[..., None]
    local = np.where(weight[..., None] > 1e-3, local, outside)
    alpha = fg.astype(float)
    near = fg & ndi.binary_dilation(bg, iterations=HALO)
    dist = np.abs(crop - local).max(-1)
    soft = np.clip((dist - 0.03) / 0.22, 0.0, 1.0)
    alpha = np.where(near, soft, alpha)
    out = crop.copy()
    a = alpha[..., None]
    out = np.where(a > 0.02, np.clip((crop - local * (1.0 - a)) / np.maximum(a, 1e-3), 0, 1), 0)
    alpha = ndi.gaussian_filter(alpha, 0.5) * fg  # soften the 1-px stair-step
    rgba = np.dstack([out, alpha])
    ys, xs = np.nonzero(alpha > 0.03)
    if len(xs) == 0:
        raise SystemExit("nothing found in box %s" % (box,))
    return rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def to_image(rgba):
    return Image.fromarray(np.clip(rgba * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")


def resize(rgba, size):
    pre = rgba.copy()
    pre[..., :3] *= pre[..., 3:4]
    img = Image.fromarray(np.clip(pre * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)
    out = np.asarray(img).astype(np.float64) / 255.0
    a = out[..., 3:4]
    out[..., :3] = np.where(a > 0.001, np.clip(out[..., :3] / np.maximum(a, 1e-6), 0, 1), 0)
    out[out[..., 3] < 0.02] = 0.0
    return out


def feet_x(rgba):
    a = rgba[..., 3] > 0.3
    ys = np.nonzero(a.any(1))[0]
    rows = a[ys.max() - max(2, int(len(ys) * 0.12)):ys.max() + 1]
    xs = np.nonzero(rows.any(0))[0]
    return (xs.min() + xs.max() + 1) / 2.0


def on_canvas(sprite, scale, canvas, baseline):
    size = (max(1, round(sprite.shape[1] * scale)), max(1, round(sprite.shape[0] * scale)))
    small = resize(sprite, size)
    ys, xs = np.nonzero(small[..., 3] > 0.02)
    small = small[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    fx = feet_x(small)
    out = np.zeros((canvas, canvas, 4))
    ox = int(round(canvas / 2 - fx))
    oy = baseline - small.shape[0]
    ys0, xs0 = max(0, oy), max(0, ox)
    ys1, xs1 = min(canvas, oy + small.shape[0]), min(canvas, ox + small.shape[1])
    out[ys0:ys1, xs0:xs1] = small[ys0 - oy:ys1 - oy, xs0 - ox:xs1 - ox]
    return out


def unit_folder(card_id):
    return os.path.join(ROOT, "assets", "units", FACTIONS[card_id[:2]], card_id)


def portrait_from(sprite):
    """Head-and-shoulders square, the same framing as slice_unit_sheet.py."""
    side = min(sprite.shape[1], int(sprite.shape[0] * 0.62))
    cx = int(round(feet_x(sprite)))
    left = int(np.clip(cx - side // 2, 0, max(0, sprite.shape[1] - side)))
    head = sprite[:side, left:left + side]
    square = np.zeros((side + 16, side + 16, 4))
    square[8:8 + head.shape[0], 8:8 + head.shape[1]] = head
    return resize(square, (256, 256))


def save(rgba, path, written):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    to_image(rgba).save(path)
    written.append(os.path.relpath(path, ROOT))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--squad", required=True, help="Active Squad & Rift Gate sheet")
    parser.add_argument("--dir8", required=True, help="8-directional character sheet")
    parser.add_argument("--kit", required=True, help="UI & sprite kit sheet")
    parser.add_argument("--replace-views", action="store_true", help="also overwrite existing 4-view art")
    args = parser.parse_args()
    written = []

    squad = load(args.squad)
    heroes = {}
    for card_id, box in SQUAD_UNITS.items():
        heroes[card_id] = key_box(squad, box)
        save(heroes[card_id], os.path.join(unit_folder(card_id), card_id + "_hero.png"), written)
    for name, box in HOME_PROPS.items():
        save(key_box(squad, box), os.path.join(ROOT, "assets", "ui", "home", name + ".png"), written)

    sheet = load(args.dir8)
    for row, card_id in enumerate(DIR8_ROWS):
        views = {}
        for col, direction in enumerate(DIR8_ORDER):
            x0 = DIR8_X0 + col * DIR8_CELL_W
            views[direction] = key_box(sheet, (x0 + 2, DIR8_Y[row] + 2, x0 + DIR8_CELL_W - 2, DIR8_Y[row + 1] - 2))
        tallest = max(v.shape[0] for v in views.values())
        widest = max(v.shape[1] for v in views.values())
        scale8 = min(HEIGHT8 / tallest, (CANVAS8 - 16) / widest)
        for direction, sprite in views.items():
            save(on_canvas(sprite, scale8, CANVAS8, BASELINE8),
                 os.path.join(unit_folder(card_id), "dir8", "%s_%s.png" % (card_id, direction)), written)
        has_views = all(os.path.exists(os.path.join(unit_folder(card_id), "%s_%s.png" % (card_id, v)))
                        for v in ("up", "down", "left", "right"))
        if args.replace_views or not has_views:
            scale = min(TARGET_HEIGHT / tallest, 440 / widest)
            for view in ("up", "down", "left", "right"):
                save(on_canvas(views[view], scale, CANVAS, BASELINE),
                     os.path.join(unit_folder(card_id), "%s_%s.png" % (card_id, view)), written)
            save(portrait_from(heroes[card_id]), os.path.join(unit_folder(card_id), card_id + "_portrait.png"), written)

    kit = load(args.kit)
    for name, box in KIT_ITEMS.items():
        save(key_box(kit, box), os.path.join(ROOT, "assets", "ui", "kit", name + ".png"), written)

    print("\n".join(written))
    print("%d files" % len(written))
    return 0


if __name__ == "__main__":
    sys.exit(main())
