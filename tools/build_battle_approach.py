#!/usr/bin/env python3
"""Build the battle's approach scenery from Luke's battle mockup (IMG_0795).

The mockup paints the Shattered Crossing above the track: a stone wall with
towers, trees, and a cobble path winding down into the track, with the HUD,
the unit card and two enemies on top. This keeps the painting and removes
what the game draws itself:

1. The two enemies on the path and the track's health bars: shift-map
   inpainting (OpenCV xphoto).
2. The unit card (left third): the mirrored right flank (wall, gate, rocks),
   then the seams and the Wave pill are inpainted.
3. The tree line under the top bar: a soft painted canopy (blurred blobs in
   the forest greens) that fades into the wall's trees, 520 px taller than
   the mockup so tall phones never see an edge.

    python3 -I tools/build_battle_approach.py assets/ui/source/battle_mockup.png \
        --out assets/ui/battle/approach_crossing.jpg

Output: 720 x 987. Its bottom row meets the top of the track's frame.
ApproachScenery places it and walks the preview enemies along PATH (its
pixels measured up from the bottom edge, so a taller canopy keeps them).
Needs opencv-contrib-python-headless (cv2.xphoto) and numpy.
"""
import argparse

import cv2
import numpy as np


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("mockup")
    parser.add_argument("--out", default="assets/ui/battle/approach_crossing.jpg")
    args = parser.parse_args()
    im=cv2.imread(args.mockup)
    T,B=118,664
    img=im[T:B].copy()
    def rect(mm,x0,y0,x1,y1): mm[y0-T:y1-T, x0:x1]=255
    def shift(img,m):
        out=np.zeros_like(img); cv2.xphoto.inpaint(img,255-m,out,cv2.xphoto.INPAINT_SHIFTMAP); return out
    # 1. enemies on the path and the track's health bars
    m=np.zeros(img.shape[:2],np.uint8)
    rect(m,398,382,502,462); rect(m,110,610,200,664); rect(m,440,640,510,664)
    img=shift(img,m)
    # 2. the card's area from the mirrored right flank
    flip=img[:, ::-1].copy()
    img[272-T:566-T,0:330]=flip[272-T:566-T,0:330]
    # 3. HUD below the tree line, the Wave pill, and the seams
    m=np.zeros(img.shape[:2],np.uint8)
    rect(m,232,200,524,268); rect(m,526,190,748,200); rect(m,0,190,240,224)
    rect(m,318,272,452,340); rect(m,312,272,356,566); rect(m,0,262,330,284); rect(m,0,556,330,576)
    m[:200-T]=0
    img=shift(img,m)
    # 4. the tree line behind the top bar: smooth fill, softened
    m=np.zeros(img.shape[:2],np.uint8)
    rect(m,0,124,756,200)
    m[:, :]=m
    out=np.zeros_like(img); cv2.xphoto.inpaint(img,255-m,out,cv2.xphoto.INPAINT_FSR_FAST); img=out
    # replace the far tree line (all under the HUD in the mockup) with a soft
    # painted canopy that fades into the wall's tree line, plus 520 px above it
    CUT=56
    h_ext=520+CUT
    rng=np.random.default_rng(7)
    canopy=np.zeros((h_ext,756,3),np.float32)
    top_c=np.array([46,92,52],np.float32)   # BGR deep forest
    low_c=img[CUT:CUT+6].reshape(-1,3).astype(np.float32).mean(0)
    for y in range(h_ext):
        t=y/(h_ext-1)
        canopy[y]=top_c*(1-t)+low_c*t
    for i in range(900):
        x=rng.integers(-30,786); y=rng.integers(0,h_ext); r=int(rng.integers(16,48))
        shade=rng.uniform(0.7,1.3)
        col=(top_c*(1-y/h_ext)+low_c*(y/h_ext))*shade

        cv2.circle(canopy,(int(x),int(y)),r,tuple(float(c) for c in col),-1)
    canopy=cv2.GaussianBlur(canopy,(0,0),4.5)
    canopy=np.clip(canopy,0,255).astype(np.uint8)
    body=img[CUT:]
    # cross-fade 30 px into the tree line
    F=30
    a=np.linspace(0,1,F)[:,None,None]
    mix=(canopy[-F:].astype(np.float32)*(1-a)+body[:F].astype(np.float32)*a).astype(np.uint8)
    img=np.vstack([canopy[:-F],mix,body[F:]])
    img=cv2.resize(img,(720,round(img.shape[0]*720/756)),interpolation=cv2.INTER_AREA)
    cv2.imwrite(args.out,img,[cv2.IMWRITE_JPEG_QUALITY,90])
    print(img.shape)


if __name__ == "__main__":
    main()
