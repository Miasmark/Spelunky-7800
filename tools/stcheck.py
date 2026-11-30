#!/usr/bin/env python3
"""Check the scroll test's screenshots against the build's preview, line by line.

    python -I tools/stcheck.py build/runs/sweep

For each snapshot (snap/a7800/NNNN.png, taken at the frames stmeasure.py was given, in
order) the camera is read from st.log at that frame; the preview (stbuild.py --preview:
the level's characters and objects, 2 screen pixels a 160A pixel) is cropped at the
camera and compared with the screenshot's playfield. The player sprite (drawn by the cart
at the screen's centre, not in the preview) and the HUD are left out. Reports, per
snapshot, the lines that differ in the playfield; a wrong fine scroll or a wrong
CHARBASE in the short bottom zone shows as a band of bad lines.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


def main():
    rd = Path(sys.argv[1])
    snaps_at = [int(v) for v in (sys.argv[2] if len(sys.argv) > 2 else
                                 "61,401,901,1501,2201,3001,4501,6001,8001,10001,12001,14001,16001").split(",")]
    log = {}
    for ln in (rd / "st.log").read_text().splitlines()[1:]:
        v = [int(x) for x in ln.split()]
        log[v[0]] = v
    # the preview of the cart the run used (third argument), else the default build's
    pv = Path(sys.argv[3]) if len(sys.argv) > 3 else ROOT / "build" / "scrolltest-preview.png"
    prev = np.asarray(Image.open(pv).convert("RGB")).astype(int)
    shots = sorted((rd / "snap" / "a7800").glob("*.png"))
    for f, shot in zip(snaps_at, shots):
        # the camera the shown picture was built with: the last flip before this frame
        ks = [k for k in log if k <= f]
        if not ks:
            continue
        _, cx, cy, *_ = log[max(ks)]
        img = np.asarray(Image.open(shot).convert("RGB")).astype(int)
        # palettes differ (the fork's against palette.mame7800), so: align by what is
        # background and what is not, over camera offsets of a frame or two (the shot can
        # show the next flip) and the playfield's first line; then map the shot's colours
        # to the preview's by majority and count the pixels whose colour disagrees.
        def bgmask(a):
            flat = a.reshape(-1, 3)
            vals, cnt = np.unique(flat, axis=0, return_counts=True)
            return np.abs(a - vals[cnt.argmax()]).sum(axis=2) > 0
        sm, pm = bgmask(img), bgmask(prev)
        best = None
        for dcx in range(-8, 9):
            for dcy in range(-8, 9):
                X, Y = (cx + dcx) * 2, cy + dcy
                if X < 0 or Y < 0 or Y + 176 > prev.shape[0] or X + 320 > prev.shape[1]:
                    continue
                w = pm[Y:Y + 176, X:X + 320]
                for top in range(16, 48):
                    d = sm[top:top + 176] != w
                    d[70:100, 140:180] = False
                    k = (d.any(axis=1).sum(), d.sum())
                    if best is None or k < best[0]:
                        best = (k, dcx, dcy, top, d)
        (bad, npx), dcx, dcy, top, d = best
        X, Y = (cx + dcx) * 2, cy + dcy
        a = img[top:top + 176].reshape(-1, 3)
        b = prev[Y:Y + 176, X:X + 320].reshape(-1, 3)
        keep = np.ones((176, 320), bool)
        keep[70:100, 140:180] = False       # the player: not in the preview, nor the mapping
        pairs = {}
        for u, v in zip(map(tuple, a[keep.ravel()]), map(tuple, b[keep.ravel()])):
            pairs.setdefault(u, {}).setdefault(v, 0)
            pairs[u][v] += 1
        mp = {u: max(v, key=v.get) for u, v in pairs.items()}
        cbad = np.array([mp.get(tuple(u), tuple(v)) != tuple(v) for u, v in zip(a, b)]).reshape(176, 320)
        cbad[70:100, 140:180] = False
        d = d | cbad
        bad = d.any(axis=1).sum()
        cx, cy = cx + dcx, cy + dcy
        rows = np.nonzero(d.any(axis=1))[0]
        fine = cy & 15
        print(f"{shot.name}: frame {f} camera ({cx},{cy}) fine {fine:2}: playfield at line {top}, "
              f"{bad} of 176 lines differ, {int(d.sum())} pixels"
              + (f" (lines {rows.min()}-{rows.max()}; bottom zone starts at {176 - fine})" if bad else ""))


if __name__ == "__main__":
    main()
