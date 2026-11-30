#!/usr/bin/env python3
"""The game's player against the original's, step by step, on the same input.

    python -I tools/playercmp.py [--script "30:-;60:r;8:rj;40:r"] [--tag NAME] [--show 40]

Runs tools/playertwin.py (the original's GML in the Python runtime) and the game cart on
the fork (tools/playerlog.lua), with the same script, and compares x, y and the state
every step. Prints the first step where they part, the largest gaps, and a side-by-side
of the steps around it. The original's speeds are floats, the cart's 8.8 fixed point:
small differences are expected; the states and whole pixels are what to watch.
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAME = os.environ.get("MAME", os.path.expanduser("~/Documents/mame-fork/a78.exe"))


def load(path):
    rows = {}
    for ln in Path(path).read_text().splitlines()[1:]:
        v = ln.split()
        if len(v) < 6 or v[1] == "dead":
            continue
        blocks = next((w[1:] for w in v[6:] if w.startswith("b")), "")
        enemies = next((w[1:] for w in v[6:] if w.startswith("e")), "")
        pfield = next((w[1:] for w in v[6:] if w.startswith("p") and "," in w), "")
        rows[int(v[0])] = (float(v[1]), float(v[2]), float(v[3]), float(v[4]), int(float(v[5])),
                           blocks, enemies, pfield)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--script", default="30:-;60:r;8:rj;40:r;60:l;10:lj;30:-")
    ap.add_argument("--tag", default="cmp")
    ap.add_argument("--cart", default=str(ROOT / "build" / "game.a78"))
    ap.add_argument("--show", type=int, default=12)
    ap.add_argument("--start", default="", help="x,y: both start here; builds a test cart")
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--nodma", action="store_true", help="a --nodma --prof cart: the CPU's own phase times")
    ap.add_argument("--seed", type=int, default=79191, help="another seed builds a test cart")
    ap.add_argument("--verify", action="store_true",
                    help="build the cart with --verify and report its count of wrong run bytes")
    a = ap.parse_args()
    rd = ROOT / "build" / "runs" / ("pl_" + a.tag)
    shutil.rmtree(rd, ignore_errors=True)
    rd.mkdir(parents=True)
    twin = [sys.executable, "-I", str(ROOT / "tools" / "playertwin.py"),
            "--script", a.script, "-o", str(rd / "twin.log"),
            "--level", str(a.level), "--seed", str(a.seed)]
    if a.start or a.verify or a.seed != 79191 or a.level != 1 or a.nodma:
        a.cart = str(rd / "game_test.a78")
        cmd = [sys.executable, "-I", str(ROOT / "tools" / "stbuild.py"), "--game", "-o", a.cart,
               "--level", str(a.level), "--seed", str(a.seed)]
        if a.start:
            twin += ["--start", a.start]
            cmd += ["--start", a.start]
        if a.verify:
            cmd += ["--verify"]
        if a.nodma:
            cmd += ["--nodma", "--prof"]
        subprocess.run(cmd, cwd=ROOT, check=True, capture_output=True)
    subprocess.run(twin, cwd=ROOT, check=True, capture_output=True)
    (rd / "ui.ini").write_text("skip_warnings 1\n")
    env = dict(os.environ, SCRIPT=a.script, O="cart.log")
    r = subprocess.run([MAME, "a7800", "-cart", a.cart, "-bios", "skip", "-skip_gameinfo",
                        "-video", "none", "-sound", "none", "-nothrottle", "-inipath", ".",
                        "-cfg_directory", "cfg", "-nvram_directory", "nv",
                        "-autoboot_script", str(ROOT / "tools" / "playerlog.lua")],
                       cwd=rd, env=env, capture_output=True, text=True, timeout=600)
    warn = [ln for ln in (r.stdout + r.stderr).splitlines() if "bankset" in ln.lower()]
    if warn:
        print("rules warnings:", warn)
    t, c = load(rd / "twin.log"), load(rd / "cart.log")
    steps = sorted(set(t) & set(c))
    first = None
    worst = (0, None)
    states = 0
    for s in steps:
        dx, dy = abs(t[s][0] - c[s][0]), abs(t[s][1] - c[s][1])
        if t[s][4] != c[s][4]:
            states += 1
        if first is None and (dx or dy or t[s][4] != c[s][4]):
            first = s
        if dx + dy > worst[0]:
            worst = (dx + dy, s)
    if a.verify:
        last = (rd / "cart.log").read_text().splitlines()[-1].split()
        v = next((w[1:] for w in last if w.startswith("v")), "?")
        print(f"verify: wrong run bytes over the run: {v}")
    # the enemies, slot by slot, where the cart has the slot's type ported ("?" not)
    ediff = []
    for s in steps:
        te, ce = t[s][6].split(";"), c[s][6].split(";")
        for k, (a1, b1) in enumerate(zip(te, ce)):
            if b1 != "?" and a1 != b1:
                ediff.append((s, k, a1, b1))
    if ediff:
        s0, k0, a1, b1 = ediff[0]
        print(f"enemies differ on {len(set(e[0] for e in ediff))} steps; first at step {s0}, "
              f"slot {k0}: original {a1} cart {b1}")
    else:
        print("enemies: the ported ones match every step")
    # the player's life and hurt: plife, invincible, stunned, dead, fallTimer
    pdiff = [s for s in steps if t[s][7] != c[s][7]]
    if pdiff:
        print(f"life and hurt differ on {len(pdiff)} steps; first at step {pdiff[0]}: "
              f"original {t[pdiff[0]][7]} cart {c[pdiff[0]][7]}")
    else:
        print("life and hurt (plife, invincible, stunned, dead, fallTimer) match every step")
    bdiff = [s for s in steps if t[s][5] != c[s][5]]
    print(f"push blocks differ on {len(bdiff)} steps" + (f", first at {bdiff[0]}: original "
          f"{t[bdiff[0]][5]} cart {c[bdiff[0]][5]}" if bdiff else ""))
    print(f"{len(steps)} steps compared; states differ on {states}; "
          f"first difference at step {first}; largest |dx|+|dy| {worst[0]:g} at step {worst[1]}")
    if first is not None:
        lo = max(0, first - 3)
        print("step | original: x y xVel yVel state | cart: x y xVel yVel state")
        for s in steps:
            if lo <= s < lo + a.show:
                o, k = t[s], c[s]
                mark = "  " if o[:2] == k[:2] and o[4] == k[4] else "<>"
                print(f"{s:4} {mark} {o[0]:4g} {o[1]:4g} {o[2]:6.2f} {o[3]:6.2f} {o[4]:2} | "
                      f"{k[0]:4g} {k[1]:4g} {k[2]:6.2f} {k[3]:6.2f} {k[4]:2}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
