#!/usr/bin/env python3
"""Run the scroll test on the MAME fork, windowless, and summarise the frames.

    python -I tools/stmeasure.py [CART] [--tag sweep] [--still] [--snaps 60,600]

Runs in build/runs/<tag>/ with a ui.ini that skips MAME's warnings (no window, no
prompts). Prints MAME's own warnings (the BankSet rules) and the frame numbers:
spare CPU (idle loops x 14 cycles), headers, runs, drops, and the line each build
finished on (MAME's line numbering: vblank starts at 243 here, as in Triangulum's
frametime.lua).
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAME = os.environ.get("MAME", os.path.expanduser("~/Documents/mame-fork/a78.exe"))
LOOP = 14          # cycles in one idle loop (scrolltest.asm idl1/idl2, no carry)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cart", nargs="?", default=str(ROOT / "build" / "scrolltest.a78"))
    ap.add_argument("--tag", default="sweep")
    ap.add_argument("--still", action="store_true")
    ap.add_argument("--fast", action="store_true", help="hold the button: 6 a frame")
    ap.add_argument("--end", type=int, default=6000)
    ap.add_argument("--snaps", default="60,400,900,1500,2200")
    a = ap.parse_args()
    cart = Path(a.cart).resolve()
    sym = {}
    for ln in cart.with_suffix(".sym").read_text().splitlines():
        k, v = ln.split()
        sym[k] = int(v[1:], 16)
    rd = ROOT / "build" / "runs" / a.tag
    shutil.rmtree(rd, ignore_errors=True)
    rd.mkdir(parents=True)
    (rd / "ui.ini").write_text("skip_warnings 1\n")
    env = dict(os.environ, DONE=f"{sym['frame_done']:04X}", FLIP=f"{sym['flipped']:04X}",
               O="st.log", SNAPS=a.snaps, END=str(a.end), SWEEP="0" if a.still else "1", FAST="1" if a.fast else "0")
    r = subprocess.run([MAME, "a7800", "-cart", str(cart), "-bios", "skip", "-skip_gameinfo",
                        "-video", "none", "-sound", "none", "-nothrottle", "-inipath", ".",
                        "-cfg_directory", "cfg", "-nvram_directory", "nv",
                        "-snapshot_directory", "snap",
                        "-autoboot_script", str(ROOT / "tools" / "stmeasure.lua")],
                       cwd=rd, env=env, capture_output=True, text=True, timeout=1200)
    warn = [ln for ln in (r.stdout + r.stderr).splitlines()
            if "bankset" in ln.lower() or "warning" in ln.lower() or "error" in ln.lower()]
    print("MAME exit", r.returncode, "; warnings:", warn if warn else "none")
    rows = []
    for ln in (rd / "st.log").read_text().splitlines()[1:]:
        rows.append([int(v) for v in ln.split()])
    rows = rows[2:]  # the first frames include the start
    if not rows:
        print("no frames logged")
        return 1
    n = len(rows)
    gaps = [b[0] - a[0] for a, b in zip(rows, rows[1:])]
    late = sum(1 for g in gaps if g > 1)
    print(f"flips: {n} in {rows[-1][0] - rows[0][0] + 1} frames; flips a frame late or "
          f"more: {late} ({late / max(1, len(gaps)):.1%})"
          + ("  -- the spare figures below are then what was left of the LAST frame "
             "before the flip, not of one frame" if late else ""))
    spare = sorted(x[3] * LOOP for x in rows)
    print(f"{n} frames; spare CPU cycles a frame: min {spare[0]}, 1% {spare[n // 100]}, "
          f"median {spare[n // 2]}, max {spare[-1]}")
    work = sorted(29850 - x[3] * LOOP for x in rows)
    print(f"frame work (29,850 - spare; with --nodma carts the CPU's own): median "
          f"{work[n // 2]}, 99% {work[n * 99 // 100]}, max {work[-1]}")
    hd = [x[4] for x in rows]
    ru = [x[5] for x in rows]
    dr = [x[6] for x in rows]
    print(f"sprite headers: max {max(hd)}, mean {sum(hd) / n:.1f}; background runs: max "
          f"{max(ru)}, mean {sum(ru) / n:.1f}; frames with drops {sum(1 for v in dr if v)}")
    dl = [x[7] for x in rows]
    late = sum(1 for v in dl if v >= 243 or v < 16)
    print(f"build finished on line: min {min(dl)}, max {max(v for v in dl if v < 243) if any(v < 243 for v in dl) else '-'}; "
          f"in the blank or later: {late}")
    worst = min(rows, key=lambda x: x[3])
    print(f"least spare at frame {worst[0]}: camera ({worst[1]},{worst[2]}), "
          f"{worst[4]} headers, {worst[5]} runs")
    names = {1: "input+derive", 2: "lists' start", 3: "background runs", 4: "sprites",
             5: "list ends", 6: "DLL", 7: "HUD"}
    ph = rd / "phases.txt"
    if ph.exists():
        print("phases (CPU cycles; true CPU time only on a --nodma cart): mean / max")
        for ln in ph.read_text().splitlines():
            k, mean, mx, cnt = ln.split()
            print(f"  {names[int(k)]:16} {float(mean):7.0f} / {float(mx):6.0f}")
    print("snapshots:", sorted(p.name for p in (rd / "snap").rglob("*.png")) if (rd / "snap").exists() else "none")
    return 0


if __name__ == "__main__":
    sys.exit(main())
