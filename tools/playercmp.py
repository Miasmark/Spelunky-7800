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


FCNT = 22                          # (load()'s row: the loot and kill counters)


def load(path):
    rows = {}
    for ln in Path(path).read_text().splitlines()[1:]:
        v = ln.split()
        if len(v) < 6 or v[1] == "dead":
            continue
        blocks = next((w[1:] for w in v[6:] if w.startswith("b")), "")
        enemies = next((w[1:] for w in v[6:] if w.startswith("e")), "")
        pfield = next((w[1:] for w in v[6:] if w.startswith("p") and "," in w), "")
        mfield = next((w[1:] for w in v[6:] if w.startswith("m") and "," in w), "")
        ifield = next((w[1:] for w in v[6:] if w.startswith("i")), "")
        kfield = next((w[1:] for w in v[6:] if w.startswith("k")), "")
        qfield = next((w[1:] for w in v[6:] if w.startswith("q")), "")
        tfield = next((w[1:] for w in v[6:] if w.startswith("t")), "")
        ofield = next((w[1:] for w in v[6:] if w.startswith("o")), "")
        dfield = next((w[1:] for w in v[6:] if w.startswith("d")), "")
        gfield = next((w[1:] for w in v[6:] if w.startswith("g")), "")
        ufield = next((w[1:] for w in v[6:] if w.startswith("u")), "")
        rfield = next((w[1:] for w in v[6:] if w.startswith("r")), "0")
        zfield = next((w[1:] for w in v[6:] if w.startswith("z")), "")
        ffield = next((w[1:] for w in v[6:] if w.startswith("f")), "0,0")
        nfield = next((w[1:] for w in v[6:] if w.startswith("n")), None)
        hfield = next((w[1:] for w in v[6:] if w.startswith("h")), "")
        cfield = next((w[1:] for w in v[6:] if w.startswith("c")), "")
        lfield = next((w[1:] for w in v[6:] if w.startswith("l")), "")
        afield = next((w[1:] for w in v[6:] if w.startswith("a")), "")
        jfield = next((w[1:] for w in v[6:] if w.startswith("j")), "")
        yfield = next((w[1:] for w in v[6:] if w.startswith("y")), "")
        hpfield = next((w[1:] for w in v[6:] if w.startswith("H")), "")
        wfield = next((w[1:] for w in v[6:] if w.startswith("W")), "")
        blfield = next((w[1:] for w in v[6:] if w.startswith("V")), "")
        if int(v[0]) in rows and int(v[0]) >= 0:   # (a later level's rows: the step count starts
            continue                             #   again after the exit)
        rows[int(v[0])] = (float(v[1]), float(v[2]), float(v[3]), float(v[4]), int(float(v[5])),
                           blocks, enemies, pfield, mfield, ifield, kfield, qfield, tfield,
                           ofield, dfield, gfield, ufield, rfield, zfield, ffield, nfield,
                           hfield, cfield, lfield, afield, jfield, yfield, hpfield, wfield, blfield)
    return rows


def stats(rd, c, steps):
    """The extended stats (src/scores.asm), each step: the original's globals and the cart's STB (but
    the kills, saves and deaths by level, which join it at the level's or the game over's end)."""
    def rd_(f):
        rows = [(int(w.split()[0]), [int(v) for v in w.split()[1].split(",")]) for w in f.read_text().splitlines()]
        end = next((n for n in range(1, len(rows)) if rows[n][0] < rows[n - 1][0]), len(rows))
        return rows[:end]                 # (a later level's: the step count starts again)
    def at(rows, s):
        got = [v for k, v in rows if k <= s]
        return got[-1] if got else rows[0][1]
    if not (rd / "cart.stats").exists() or not (rd / "twin.stats").exists():
        print("the statistics: not logged")
        return
    ts, cs = rd_(rd / "twin.stats"), rd_(rd / "cart.stats")
    if len(cs[-1][1]) != 48:
        return
    bad = []
    for s in steps:
        o, k = list(at(ts, s)), at(cs, s)
        g = k[:14] + k[19:34]
        cnt = [int(v) for v in c[s][FCNT].split(",")]
        g[8] += cnt[20]                             # (her deaths this level)
        g += [cnt[n] for n in (13, 14, 15, 18, 17, 16, 19)]
        o[7] = g[7]                       # (damselsSavedTotal: the exit's, tools/transcmp.py)
        stolen, o[10] = (o[10], g[10]), g[10]   # (itemsStolen: another rule, GAME.md)
        if g != o:
            bad.append((s, o, g))
    if steps and stolen[0] != stolen[1]:
        print(f"things stolen (counted differently): original {stolen[0]} cart {stolen[1]}")
    if bad:
        d = [(n, x, y) for n, (x, y) in enumerate(zip(bad[0][1], bad[0][2])) if x != y]
        print(f"the statistics differ on {len(bad)} steps, first at step {bad[0][0]}, last at {bad[-1][0]}: "
              + "; ".join(f"number {n}: original {x} cart {y}" for n, x, y in d))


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
    ap.add_argument("--dark", action="store_true", help="a dark level allowed (noDarkLevel 0)")
    ap.add_argument("--dmat", default="", help="x,y: the level's damsel moved there (a test)")
    ap.add_argument("--cartseed", type=lambda v: int(v, 0), default=None,
                    help="the level the cart's generator makes from this seed (the game cart, "
                         "no preloaded level)")
    ap.add_argument("--verify", action="store_true",
                    help="build the cart with --verify and report its count of wrong run bytes")
    a = ap.parse_args()
    if a.dark:                     # the generator's noDarkLevel, for the twin and the build
        os.environ["SPL_DARK"] = "1"
    if a.dmat:                     # the damsel moved (levelgen.generate), for both
        os.environ["SPL_DMAT"] = a.dmat
    rd = ROOT / "build" / "runs" / ("pl_" + a.tag)
    shutil.rmtree(rd, ignore_errors=True)
    rd.mkdir(parents=True)
    # (PC_TWIN, PC_LUA: wrappers of playertwin.py and playerlog.lua for injected tests,
    #  e.g. build/harness/murtwin.py and murcart.lua; PL gives the wrapper playerlog.lua)
    twin = [sys.executable, "-I", os.environ.get("PC_TWIN", str(ROOT / "tools" / "playertwin.py")),
            "--script", a.script, "-o", str(rd / "twin.log"),
            "--level", str(a.level), "--seed", str(a.seed)]
    if True:                       # its own cart: the original's level, preloaded
        a.cart = str(rd / "game_test.a78")
        cmd = [sys.executable, "-I", str(ROOT / "tools" / "stbuild.py"), "--game", "--fixed",
               "-o", a.cart, "--level", str(a.level), "--seed", str(a.seed),
               "--genlevel", str(a.level)]     # (global.currLevel: the prices)
        if a.cartseed is not None:     # the game cart on a seed: generated, as the twin's
            cmd = [sys.executable, "-I", str(ROOT / "tools" / "stbuild.py"), "--game",
                   "-o", a.cart, "--genseed", str(a.cartseed), "--genlevel", str(a.level)]
            cmd += ["--gendark"] if a.dark else []
            twin += ["--cartseed", str(a.cartseed)]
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
    plog = str(ROOT / "tools" / "playerlog.lua")
    env = dict(os.environ, SCRIPT=a.script, O="cart.log", PL=plog)
    r = subprocess.run([MAME, "a7800", "-cart", a.cart, "-bios", "skip", "-skip_gameinfo",
                        "-video", "none", "-sound", "none", "-nothrottle", "-inipath", ".",
                        "-cfg_directory", "cfg", "-nvram_directory", "nv",
                        "-autoboot_script", os.environ.get("PC_LUA", plog)],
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
    # the messages (timer:line1|line2). After the death the cart's row has GAME OVER (W6), which
    # the original draws elsewhere: one still running there is behind it, not a difference
    over = [s for s in steps if t[s][15] != c[s][15] == '0' and t[s][7].split(",")[3] == "1"
            and c[s][7].split(",")[3] == "1"]
    gdiff = [s for s in steps if t[s][15] != c[s][15] and s not in over]
    if gdiff:
        print(f"messages differ on {len(gdiff)} steps; first at step {gdiff[0]}: original "
              f"{t[gdiff[0]][15]} cart {c[gdiff[0]][15]}")
    elif any(t[s][15] != '0' for s in steps):
        print("messages match every step")
    if over:
        print(f"messages behind GAME OVER on {len(over)} steps, from step {over[0]}")
    mdiff = [s for s in steps if t[s][8] != c[s][8]]
    mseen = sorted({t[s][8] for s in steps})
    if mdiff:
        print(f"money differs on {len(mdiff)} steps; first at step {mdiff[0]}: original "
              f"{t[mdiff[0]][8]} cart {c[mdiff[0]][8]}")
    else:
        print(f"money and collected match every step ({len(mseen)} values, the last "
              f"{t[steps[-1]][8]})")
    kdiff = [s for s in steps if t[s][10] != c[s][10]]
    if kdiff:
        print(f"solids differ on {len(kdiff)} steps; first at step {kdiff[0]}: original "
              f"{t[kdiff[0]][10]} cart {c[kdiff[0]][10]}")
    elif steps and t[steps[0]][10] != t[steps[-1]][10]:
        print(f"solids match every step ({t[steps[0]][10]} -> {t[steps[-1]][10]})")
    idiff = [s for s in steps if t[s][9] != c[s][9]]
    iseen = sum(1 for s in steps if t[s][9])
    if idiff:
        print(f"bombs differ on {len(idiff)} steps; first at step {idiff[0]}: original "
              f"{t[idiff[0]][9]} cart {c[idiff[0]][9]}")
    elif iseen:
        print(f"bombs match every step ({iseen} steps with one)")
    # the bullets (oBullet: whole x, y, sorted; G2-1): shown only when there are any
    udiff = [s for s in steps if t[s][16] != c[s][16]]
    useen = sum(1 for s in steps if t[s][16] or c[s][16])
    if udiff:
        print(f"bullets differ on {len(udiff)} steps; first at step {udiff[0]}: original "
              f"{t[udiff[0]][16]} cart {c[udiff[0]][16]}")
    elif useen:
        print(f"bullets match every step ({useen} steps with any)")
    # every live enemy, sorted (G3-6: those made in play too)
    ndiff = [s for s in steps if t[s][20] is not None and c[s][20] is not None
             and t[s][20] != c[s][20]]
    if ndiff:
        print(f"all enemies (sorted) differ on {len(ndiff)} steps; first at step {ndiff[0]}: "
              f"original {t[ndiff[0]][20]} cart {c[ndiff[0]][20]}")
    # the loot and kill counters (G3-9): shown when they differ, or when any is counted
    cdiff = [s for s in steps if t[s][22] != c[s][22]]
    if cdiff:
        print(f"counters differ on {len(cdiff)} steps; first at step {cdiff[0]}: original "
              f"{t[cdiff[0]][22]} cart {c[cdiff[0]][22]}")
    elif any(v not in ("0", "") for v in t[steps[-1]][22].split(",")):
        print(f"counters match every step (the last {t[steps[-1]][22]})")
    # xmoney and the times (G3-9b): shown when they differ
    wdiff = [s for s in steps if t[s][23] != c[s][23]]
    if wdiff:
        print(f"xmoney and times differ on {len(wdiff)} steps; first at step {wdiff[0]}: "
              f"original {t[wdiff[0]][23]} cart {c[wdiff[0]][23]}")
    # the player's image_index and image_speed (G3-9b2): the frame shown (floor, modulo
    # the original's sprite's frames, the twin's third value) and the gap, taken around
    # the sprite's frames (8.8 against floats: 0.1 is 26/256, so the cart drifts about
    # 0.0015 a step, and a 1-frame sprite's wrap can turn the drift into a whole frame);
    # outside the exit's animation ("-")
    def anim(f):
        if not f or f == "-":
            return None
        return [float(v) for v in f.split(",")]
    afr, agap, an = [], (0, None), 0
    for s in steps:
        ta, ca = anim(t[s][24]), anim(c[s][24])
        if ta is None or ca is None:
            if (ta is None) != (ca is None) and (t[s][24] or c[s][24]):
                afr.append(s)
            continue
        an += 1
        nf = int(ta[2]) if len(ta) > 2 else 1
        if int(ta[0]) % nf != int(ca[0]) % nf:
            afr.append(s)
        g = abs(ta[0] - ca[0]) % nf
        g = min(g, nf - g)
        if g > agap[0]:
            agap = (g, s)
    if an or afr:
        s0 = afr[0] if afr else agap[1]
        print(f"image_index: the frame differs on {len(afr)} of {an} steps; the largest gap "
              f"{agap[0]:.3f} (step {agap[1]})"
              + (f"; first at step {s0}: original {t[s0][24]} cart {c[s0][24]}" if afr else ""))
    # the shopkeepers' look, gun, anger and the crime (G4): shown when they differ
    for name, part in (("the crime", lambda f: f.split(";")[0]),
                       ("the shopkeepers' look, gun or anger", lambda f: ";".join(f.split(";")[1:]))):
        jdiff = [s for s in steps if part(t[s][25]) != part(c[s][25])]
        if jdiff:
            print(f"{name} differs on {len(jdiff)} steps; first at step {jdiff[0]}: original "
                  f"{part(t[jdiff[0]][25])} cart {part(c[jdiff[0]][25])}")
    # the fuel, kJumped, the cape open, a parachute (G5): shown when one of them is had
    ydiff = [s for s in steps if t[s][26] != c[s][26]]
    if ydiff:
        print(f"fuel, kJumped, cape or parachute differ on {len(ydiff)} steps; first at step "
              f"{ydiff[0]}: original {t[ydiff[0]][26]} cart {c[ydiff[0]][26]}")
    elif any(t[s][26] for s in steps):
        print("fuel, kJumped, cape and parachute match every step")
    # the enemies' hp (SPL_HPLOG=1)
    hpd = [s for s in steps if t[s][27] != c[s][27]]
    if hpd:
        print(f"the enemies' hp differ on {len(hpd)} steps; first at step {hpd[0]}: original "
              f"{t[hpd[0]][27]} cart {c[hpd[0]][27]}")
    elif any(t[s][27] for s in steps):
        print(f"the enemies' hp match every step ({len({t[s][27] for s in steps})} values)")
    # the whips and the slash (SPL_WLOG=1)
    wld = [s for s in steps if t[s][28] != c[s][28]]
    if wld:
        print(f"the whips differ on {len(wld)} steps; first at step {wld[0]}: original "
              f"{t[wld[0]][28]} cart {c[wld[0]][28]}")
    elif any(t[s][28] for s in steps):
        print(f"the whips match every step ({sum(1 for s in steps if t[s][28][0] != '/')} steps with "
              f"one; webs {t[steps[0]][28].split('/')[1]} -> {t[steps[-1]][28].split('/')[1]})")
    # the web balls and the webs they leave (SPL_BLOG=1)
    bld = [s for s in steps if t[s][29] != c[s][29]]
    if bld:
        print(f"the web balls and free webs differ on {len(bld)} steps; first at step {bld[0]}: "
              f"original {t[bld[0]][29]} cart {c[bld[0]][29]}")
    elif any(t[s][29] for s in steps):
        print(f"the web balls and free webs match every step ({sum(1 for s in steps if t[s][29])} "
              f"steps with one, {max(t[s][29].count(',') for s in steps)} numbers at most)")
    # the ghost (G3-8): shown when there is one
    hdiff = [s for s in steps if t[s][21] != c[s][21]]
    hseen = sum(1 for s in steps if t[s][21] or c[s][21])
    if hdiff:
        print(f"the ghost differs on {len(hdiff)} steps; first at step {hdiff[0]}: original "
              f"{t[hdiff[0]][21]} cart {c[hdiff[0]][21]}")
    elif hseen:
        print(f"the ghost matches every step ({hseen} steps with one)")
    # Kali's favour and kaliGift (G3-5): shown when not 0,0 anywhere
    fdiff = [s for s in steps if t[s][19] != c[s][19]]
    fseen = sum(1 for s in steps if t[s][19] != "0,0" or c[s][19] != "0,0")
    if fdiff:
        print(f"favour differs on {len(fdiff)} steps; first at step {fdiff[0]}: original "
              f"{t[fdiff[0]][19]} cart {c[fdiff[0]][19]}")
    elif fseen:
        print(f"favour matches every step (the last {t[steps[-1]][19]})")
    # the boulders and the armed tiki heads (G3): shown only when there are any
    zdiff = [s for s in steps if t[s][18] != c[s][18]]
    zseen = sum(1 for s in steps if t[s][18] or c[s][18])
    if zdiff:
        print(f"boulders differ on {len(zdiff)} steps; first at step {zdiff[0]}: original "
              f"{t[zdiff[0]][18]} cart {c[zdiff[0]][18]}")
    elif zseen:
        print(f"boulders match every step ({zseen} steps with one)")
    # the dice house's bet (oPlayer1.bet, the cart's PBET; G2): shown only when there is one
    rdiff = [s for s in steps if t[s][17] != c[s][17]]
    rseen = sum(1 for s in steps if t[s][17] != "0" or c[s][17] != "0")
    if rdiff:
        print(f"bets differ on {len(rdiff)} steps; first at step {rdiff[0]}: original "
              f"{t[rdiff[0]][17]} cart {c[rdiff[0]][17]}")
    elif rseen:
        print(f"bets match every step ({rseen} steps with one)")
    qdiff = [s for s in steps if t[s][11] != c[s][11]]
    qseen = sum(1 for s in steps if t[s][11] and not t[s][11].startswith("/"))
    if qdiff:
        print(f"ropes differ on {len(qdiff)} steps; first at step {qdiff[0]}: original "
              f"{t[qdiff[0]][11]} cart {c[qdiff[0]][11]}")
    elif qseen:
        print(f"ropes match every step ({qseen} steps with one; the last {t[steps[-1]][11]})")
    odiff = [s for s in steps if t[s][13] != c[s][13]]
    if odiff:
        print(f"items differ on {len(odiff)} steps; first at step {odiff[0]}: original "
              f"{t[odiff[0]][13]} cart {c[odiff[0]][13]}")
    elif steps and t[steps[0]][13] != t[steps[-1]][13]:
        print(f"items match every step ({t[steps[-1]][13]})")
    def dm_noframe(f):                # (her animation frame left out: image_index's 0.8
        return ";".join(",".join(w.split(",")[:4] + [w.split(",")[4].split(".")[0]]
                                 + w.split(",")[5:]) if not w.startswith("h") else w
                        for w in f.split(";")) if f else f
    def dm_hp128(f):                  # (her hp is a signed byte on the cart, stopped at
        def one(w):                   #   -128; the original's goes on down, -100 a blast
            if w.startswith("h"):     #   step: only hp > 0 counts, so read it as -128)
                return w
            p = w.split(",")
            if len(p) > 6 and float(p[6]) < -128:
                p[6] = "-128"
            return ",".join(p)
        return ";".join(one(w) for w in f.split(";")) if f else f
    hp128 = [s for s in steps if t[s][14] != dm_hp128(t[s][14])]
    for s in hp128:
        t[s] = t[s][:14] + (dm_hp128(t[s][14]),) + t[s][15:]
    ddiff = [s for s in steps if dm_noframe(t[s][14]) != dm_noframe(c[s][14])]
    dfr = [s for s in steps if t[s][14] != c[s][14] and s not in ddiff]
    if ddiff:
        print(f"the damsel differs on {len(ddiff)} steps; first at step {ddiff[0]}: original "
              f"{t[ddiff[0]][14]} cart {c[ddiff[0]][14]}")
    elif steps and t[steps[0]][14]:
        print(f"the damsel matches every step ({t[steps[-1]][14]})")
    if hp128:
        print(f"  her hp under -128 on {len(hp128)} steps of the original, read as -128 (the "
              f"cart's signed byte; first at step {hp128[0]})")
    if dfr:                           #   steps are exact tenths on the cart, doubles there)
        print(f"  her animation frame alone differs on {len(dfr)} steps (the original's "
              f"doubles; first at step {dfr[0]}: original {t[dfr[0]][14]} cart {c[dfr[0]][14]})")
    stats(rd, c, steps)
    tdiff = [s for s in steps if t[s][12] != c[s][12]]
    if tdiff:
        print(f"treasure differs on {len(tdiff)} steps; first at step {tdiff[0]}: original "
              f"{t[tdiff[0]][12]} cart {c[tdiff[0]][12]}")
    elif steps and t[steps[0]][12] != t[steps[-1]][12]:
        print(f"treasure matches every step ({t[steps[0]][12].count(';') + 1 if t[steps[0]][12] else 0}"
              f" -> {t[steps[-1]][12].count(';') + 1 if t[steps[-1]][12] else 0} pieces)")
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
