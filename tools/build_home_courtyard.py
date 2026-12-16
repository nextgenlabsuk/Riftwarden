#!/usr/bin/env python3
"""Build the Home courtyard backdrop from Luke's Home-screen mockup.

The mockup (IMG_0787, 756 x 1344) paints the courtyard with the squad and
the HUD on top. This keeps the painted scene and removes what the game
draws itself:

1. The five squad units are found with GrabCut inside a box each, dilated,
   and removed. Above the wall line the gap is filled by cloning the wall
   from 66 px higher (one course of stones); below it, OpenCV's shift-map
   inpainting rebuilds the cobblestones.
2. The Quests/Road and Chests/Ranks buttons are replaced by mirroring the
   scenery next to them, and the stage banner by a blurred stretch of the
   tree line under it (all of these sit under real buttons in game).
3. Below the squad plaque everything is UI, so the cobblestone rows are
   rebuilt from a shift-map pass over the whole picture.

    python3 tools/build_home_courtyard.py MOCKUP.png [--out assets/ui/home/courtyard.jpg]

The bottom rows (from output row 596) are one TILE-row cobblestone tile
repeated, which HomeCourtyard keeps repeating on tall screens.

Output: 756 x 1058, the mockup's rows 186..1244 (under the top bar to the
nav bar). Needs opencv-contrib-python-headless (cv2.xphoto) and numpy.
HomeCourtyard places the portal, torches and squad in these pixels.
"""
import argparse
import os

import cv2
import numpy as np

TOP, BOTTOM = 186, 1244
WALL_LINE = 600
TILE = 210
FADE = 60
BLOCK_END = 1230
COURSE = 66
SQUAD_BOXES = [(112, 500, 298, 705), (188, 605, 318, 760), (305, 548, 465, 780), (452, 570, 566, 752), (515, 488, 662, 712)]
EXTRA = [(592, 572, 652, 618), (224, 494, 242, 522)]  # scroll and antenna tips GrabCut misses
PLAQUE = (186, 782, 574, 842)
# Everything the HUD draws over the courtyard in the mockup.
UI_RECTS = [(10, 188, 746, 308), (14, 318, 106, 412), (14, 420, 106, 515), (648, 318, 742, 412), (648, 420, 742, 515),
            (190, 782, 570, 840), (14, 842, 742, 948), (86, 952, 672, 1090), (150, 1090, 610, 1202), (180, 1200, 575, 1232)]


def squad_mask(im):
    h, w = im.shape[:2]
    mask = np.zeros((h, w), np.uint8)
    for (x0, y0, x1, y1) in SQUAD_BOXES:
        gm = np.zeros((h, w), np.uint8)
        bgd, fgd = np.zeros((1, 65)), np.zeros((1, 65))
        cv2.grabCut(im, gm, (x0, y0, x1 - x0, y1 - y0), bgd, fgd, 6, cv2.GC_INIT_WITH_RECT)
        fg = ((gm == 1) | (gm == 3)).astype(np.uint8)
        n, lab, stats, _ = cv2.connectedComponentsWithStats(fg)
        if n > 1:
            fg = (lab == 1 + np.argmax(stats[1:, cv2.CC_STAT_AREA])).astype(np.uint8)
        flood = fg * 255
        cv2.floodFill(flood, np.zeros((h + 2, w + 2), np.uint8), (0, 0), 128)
        mask |= (((flood == 255) | (flood == 0)).astype(np.uint8) * 255)
    for (x0, y0, x1, y1) in EXTRA:
        cv2.rectangle(mask, (x0, y0), (x1, y1), 255, -1)
    return cv2.dilate(mask, np.ones((9, 9), np.uint8))


def shift_fill(img, mask):
    out = img.copy()
    cv2.xphoto.inpaint(img, 255 - mask, out, cv2.xphoto.INPAINT_SHIFTMAP)
    return out


def build(mockup):
    im = cv2.imread(mockup)
    h, w = im.shape[:2]
    mask = squad_mask(im)
    everything = mask.copy()
    for (x0, y0, x1, y1) in UI_RECTS:
        cv2.rectangle(everything, (x0, y0), (x1, y1), 255, -1)
    everything = cv2.dilate(everything, np.ones((5, 5), np.uint8))
    whole = shift_fill(im[TOP:BOTTOM].copy(), everything[TOP:BOTTOM])  # cobble source for step 3
    out = im.copy()
    for y in range(WALL_LINE):
        for x in np.nonzero(mask[y])[0]:
            sy = y
            while sy >= 0 and mask[sy, x]:
                sy -= COURSE
            out[y, x] = out[max(sy, 0), x]
    ground = mask.copy()
    ground[:WALL_LINE] = 0
    x0, y0, y1 = PLAQUE[0], PLAQUE[1], PLAQUE[3]
    ground[y0:y1, x0:PLAQUE[2]] = 255
    left = 112
    ground[:, :left + 6] = 0
    out[560:950, left:] = shift_fill(out[560:950, left:].copy(), ground[560:950, left:])
    seams = ((out.max(-1) < 20) & (mask > 0)).astype(np.uint8) * 255
    out = cv2.inpaint(out, cv2.dilate(seams, np.ones((5, 5), np.uint8)), 5, cv2.INPAINT_TELEA)
    for x in range(10, 110):
        out[314:518, x] = out[314:518, 220 - x]
    for x in range(644, 746):
        out[314:518, x] = out[314:518, 1288 - x]
    band = cv2.resize(out[312:330], (w, 126), interpolation=cv2.INTER_LINEAR)
    out[186:312] = cv2.GaussianBlur(band, (0, 0), 6)
    # A TILE-row cobblestone tile whose first rows cross-fade from the rows
    # after its end, so it repeats without a seam (HomeCourtyard.TILE).
    block = whole[BLOCK_END - TOP - TILE - FADE:BLOCK_END - TOP].astype(np.float64)
    tile = block[:TILE].copy()
    k = np.linspace(0.0, 1.0, FADE)[:, None, None]
    tile[:FADE] = block[TILE:TILE + FADE] * (1.0 - k) + block[:FADE] * k
    start = PLAQUE[3] - FADE  # fade in above the (painted) rewards panel
    rows = np.concatenate([tile, tile, tile])[:BOTTOM - start]
    above = out[start:start + FADE].astype(np.float64)
    rows[:FADE] = above * (1.0 - k) + rows[:FADE] * k
    out[start:BOTTOM] = np.clip(rows + 0.5, 0, 255).astype(np.uint8)
    return out[TOP:BOTTOM]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("mockup")
    parser.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "home", "courtyard.jpg"))
    args = parser.parse_args()
    cv2.imwrite(os.path.normpath(args.out), build(args.mockup), [cv2.IMWRITE_JPEG_QUALITY, 92])
    print("wrote", os.path.normpath(args.out))


if __name__ == "__main__":
    main()
