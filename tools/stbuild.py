#!/usr/bin/env python3
"""Build the scroll test cart (docs/SCROLLTEST.md).

    python -I tools/stbuild.py [--level 1] [--seed 79191] [-o build/scrolltest.a78] [--preview]

One Mines level made by the original generator (tools/levelgen.py), full detail:
- each distinct 16 x 16 cell -> one 8 x 16 double-wide 160A character, palette 0 (terrain:
  two browns and gold) or palette 1 (ladders, webs, blocks: the stone colours), whichever
  draws it closer, with a bias to palette 0 so rows split into fewer runs;
- each sprite object -> 160A frames in MARIA's fixed half (block $C000, then $E000), six
  palettes (2-7) shared by kind;
- the character map, the characters and the HUD's hex digits are copied into MARIA's RAM at
  reset (map $6000, characters $4000) from bank 0 of the CPU's half.

Cart: BankSet $E002 (2 x 128K, bank RAM, POKEY at $0800), as Triangulum.
"""
import argparse
import hashlib
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
TOOLKIT = Path(os.environ.get("ST_TOOLKIT") or ROOT.parent / "a7800-toolkit" / "tools")
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(TOOLKIT))
import asm  # noqa: E402
import budget  # noqa: E402
import cellcolours  # noqa: E402
import levelgen  # noqa: E402
import palette  # noqa: E402

CART_TYPE = 0xE002
BANK = 0x4000
DUMP = ROOT / "build" / "gmk"
MAP_MARIA = 0x6000          # MARIA's RAM: the character map
CHR_PAGE = 0x40             # MARIA's RAM: the characters, pages $40-$4F
SPR_BLOCKS = [0xC0, 0xE0]   # MARIA's fixed half: 16-line sprite blocks (holes $B0, $D0, $F0)

NTSC = np.array([palette.mame7800(c) for c in range(256)], dtype=float)


def nearest7800(rgb, avoid=()):
    d = ((NTSC - np.array(rgb, dtype=float)) ** 2).sum(axis=1)
    for a in avoid:
        d[a] = 1e18
    return int(d.argmin())


def halve(img):
    """16-wide RGBA -> 8-wide: each pair's opaque pixels averaged; transparent if both are."""
    a = np.asarray(img.convert("RGBA"), dtype=float)
    h, w, _ = a.shape
    w2 = (w + 1) // 2
    out = np.zeros((h, w2, 4))
    for x in range(w2):
        px = [a[:, 2 * x]] + ([a[:, 2 * x + 1]] if 2 * x + 1 < w else [])
        rgb = np.zeros((h, 3))
        n = np.zeros(h)
        for p in px:
            op = p[:, 3] > 0
            rgb[op] += p[op, :3]
            n[op] += 1
        ok = n > 0
        out[ok, x, :3] = rgb[ok] / n[ok, None]
        out[ok, x, 3] = 255
    return out


def kmeans(pixels, k, iters=20, seed=1):
    pixels = np.asarray(pixels, dtype=float)
    if len(pixels) == 0:
        return np.zeros((k, 3))
    rng = np.random.default_rng(seed)
    cent = pixels[rng.choice(len(pixels), size=min(k, len(pixels)), replace=False)]
    while len(cent) < k:
        cent = np.vstack([cent, cent[-1]])
    for _ in range(iters):
        d = ((pixels[:, None, :] - cent[None]) ** 2).sum(axis=2)
        lab = d.argmin(axis=1)
        for j in range(k):
            if (lab == j).any():
                cent[j] = pixels[lab == j].mean(axis=0)
    return cent


def quantize(px8, pal_rgb, bg_rgb):
    """8-wide RGBA array -> indices 0..3 (0 transparent: the background) and squared error."""
    h, w, _ = px8.shape
    cols = np.vstack([np.array(bg_rgb, dtype=float)[None], np.asarray(pal_rgb, dtype=float)])
    idx = np.zeros((h, w), dtype=int)
    err = 0.0
    for y in range(h):
        for x in range(w):
            if px8[y, x, 3] == 0:
                continue
            d = ((cols - px8[y, x, :3]) ** 2).sum(axis=1)
            j = int(d.argmin())
            idx[y, x] = j
            err += d[j]
    return idx, err


def pack160a(idx_row):
    """Indices for one row (multiple of 4 wide) -> 160A bytes, leftmost pixel in bits 7-6."""
    out = []
    for b in range(0, len(idx_row), 4):
        v = 0
        for k in range(4):
            v = (v << 2) | int(idx_row[b + k])
        out.append(v)
    return out


STONE = ("Ladder", "Web", "Spike", "Block", "Exit", "Entrance", "Altar", "Arrow",
         "Tiki", "Sign", "Push", "Smooth", "Ice")

DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
          "101101111001001", "111100111001111", "111100111101111", "111001001010010",
          "111101111101111", "111101111001111", "010101111101101", "110101110101110",
          "111100100100111", "110101101101110", "111100110100111", "111100110100100"]


def noise_table():
    """en_grav's x.4 points: the original adds 0.2 or 0.6 in doubles from an integer
    start S (-6..10), capped at 10; where |yVel| is x.4, moveTo's round(1/frac) is 3 if
    the sum sits below x.4, 2 if above (or exact: halves to even). A bit for each 3, at
    [(S + 6) * 8 + (step 0.6) * 4 + neg * 2 + (x >= 8)], bit x & 7."""
    import math
    out = [0] * (17 * 8)
    for si, s in enumerate(range(-6, 11)):
        for sel, d in ((0, 0.2), (1, 0.6)):
            v = float(s)
            for _ in range(200):
                v = v + d
                if v > 10:
                    v = 10.0
                a = abs(v)
                t = round(a * 10)
                if t % 10 == 4 and round(1 / (a - math.floor(a))) == 3:
                    w = t // 10
                    out[si * 8 + sel * 4 + (v < 0) * 2 + (w >= 8)] |= 1 << (w & 7)
                if v == 10:
                    break
    return out


def build(level, seed, out, preview=False, bias=0.85, nodma=False, p0=(), game=False,
          start=None, verify=False, prof=False):
    R = levelgen.generate(str(DUMP), level, seed)
    cells, sprites, kinds, (W, H) = budget.analyse(R)
    cache = {}

    # ---- colours: the cave's background, then the two terrain palettes ----
    bgimg = np.asarray(Image.open(DUMP / "backgrounds" / "bgCave.png").convert("RGB"), float)
    bg_c = nearest7800(bgimg.reshape(-1, 3).mean(axis=0))
    bg_rgb = NTSC[bg_c]
    stacks = sorted(set(cells.values()))
    cell8 = {}
    for st in stacks:
        img = Image.new("RGBA", (16, 16))
        for k in st:
            img.alpha_composite(cellcolours.load(DUMP, cache, k))
        cell8[st] = halve(img)

    def opaque_far(arr):
        p = arr[arr[:, :, 3] > 0][:, :3]
        if len(p) == 0:
            return p
        return p[((p - bg_rgb) ** 2).sum(axis=1) > 30 ** 2]

    stone = [opaque_far(cell8[st]) for st in stacks if any(s in "".join(st) for s in STONE)]
    # palette 0: two browns from the plain bricks, and the gold of the veins
    brick = np.vstack([opaque_far(halve(cellcolours.load(DUMP, cache, k)))
                       for k in ("sBrick#0@0,0", "sBrick2#0@0,0")])
    browns = [nearest7800(c, avoid=[bg_c]) for c in kmeans(brick, 2)]
    gpx = opaque_far(halve(cellcolours.load(DUMP, cache, "sBrickGold#0@0,0")))
    yellow = gpx[:, 0] + gpx[:, 1] - 2 * gpx[:, 2]          # red + green over blue
    gold = nearest7800(gpx[yellow >= np.percentile(yellow, 80)].mean(axis=0),
                       avoid=[bg_c] + browns)
    pal0 = browns + [gold]
    pal1 = [nearest7800(c, avoid=[bg_c]) for c in kmeans(np.vstack(stone), 3)] if stone else pal0
    # order each palette dark to light (colour 3 the brightest: the HUD's digits use it)
    pal0.sort(key=lambda c: NTSC[c].sum())
    pal1.sort(key=lambda c: NTSC[c].sum())

    # ---- characters ----
    chars = {}          # stack -> (char index, palette, 16 x 8 indices)
    nxt = 1
    for st in stacks:
        i0, e0 = quantize(cell8[st], NTSC[pal0], bg_rgb)
        i1, e1 = quantize(cell8[st], NTSC[pal1], bg_rgb)
        if e0 <= e1 / bias or any(k in "".join(st) for k in p0):
            chars[st] = (2 * nxt, 0, i0)
        else:
            chars[st] = (2 * nxt, 1, i1)
        nxt += 1
    dig_base = 2 * nxt
    ntotal = nxt + 16
    assert ntotal <= 128, f"{ntotal} characters: more than one set holds"
    nbytes = 2 * ntotal                       # bytes used in each of the 16 pages
    pages = [[0] * nbytes for _ in range(16)]  # page k holds glyph row 15-k
    for st, (ci, _p, idx) in chars.items():
        for row in range(16):
            pages[15 - row][ci:ci + 2] = pack160a(idx[row])
    for d, bits in enumerate(DIGITS):
        ci = dig_base + 2 * d
        for row in range(16):
            r5 = (row - 3) // 2 if 3 <= row < 13 else -1
            idx = [0] * 8
            if r5 >= 0:
                for x in range(3):
                    if bits[r5 * 3 + x] == "1":
                        idx[2 + x] = 3
            pages[15 - row][ci:ci + 2] = pack160a(idx)

    # ---- the map and the palette runs ----
    grid = [[0] * W for _ in range(H)]
    gpal = [[None] * W for _ in range(H)]
    for (cx, cy), st in cells.items():
        ci, p, _ = chars[st]
        grid[cy][cx] = ci
        gpal[cy][cx] = p
    runs = []
    for y in range(H):
        rl = []
        cur = None
        for x in range(W):
            p = gpal[y][x]
            if p is None:
                p = cur if cur is not None else 0
            if p != cur:
                rl.append((x, p))
                cur = p
        runs.append(rl)
    run_counts = [len(r) for r in runs]

    # ---- sprites ----
    kinds_px = {}
    objs = [dict(name="oPlayer1", spr="sStandLeft", frame=0, x=0, y=0, w=16, h=16,
                 flip=False, player=True)] + sprites
    frames = {}
    for o in objs:
        key = (o["spr"], o["frame"] % max(1, R.spr[R.res[o["spr"]]]["frames"]))
        if key not in frames:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            frames[key] = halve(img)
        o["key"] = key
        kinds_px.setdefault(key[0], []).append(opaque_far(frames[key]))
    # the game's player: PFR 0 stand, 1 duck, 2-7 run, 8 jump, 9 fall, 10 look up,
    # 11 hang, 12-17 climb; 18-35 the same facing right (mirrored). All in the stand
    # frame's palette.
    PLAYER = [("sStandLeft", 0), ("sDuckLeft", 0)] + [("sRunLeft", k) for k in range(6)] \
        + [("sJumpLeft", 0), ("sFallLeft", 0), ("sLookLeft", 0), ("sHangLeft", 0)] \
        + [("sClimbUp", k) for k in range(6)] \
        + [("sStunL", 0), ("sDieL", 0), ("sDieLBounce", 0), ("sDieLFall", 0), ("sDieLL", 0),
           ("sDieLR", 0)]
    player_keys = []
    if game:
        for flip in (False, True):
            for name, k in PLAYER:
                key = (name, k, "R") if flip else (name, k)
                if key not in frames:
                    img = Image.open(DUMP / "sprites" / f"{name}_{k}.png").convert("RGBA")
                    if flip:
                        img = img.transpose(Image.FLIP_LEFT_RIGHT)
                    frames[key] = halve(img)
                kinds_px.setdefault("sStandLeft", []).append(opaque_far(frames[key]))
                player_keys.append(key)

    def kind_of(key):
        return "sStandLeft" if game and key in player_keys else key[0]
    # a 3-colour set per sprite, then merged into six palettes (2-7)
    kind_names = sorted(kinds_px)
    kpix = {k: np.vstack(v) if sum(len(a) for a in v) else np.zeros((1, 3))
            for k, v in kinds_px.items()}
    groups = [[k] for k in kind_names]

    def group_err(g):
        px = np.vstack([kpix[k] for k in g])
        c = kmeans(px, 3)
        d = ((px[:, None, :] - c[None]) ** 2).sum(axis=2).min(axis=1)
        return d.sum()

    errs = {tuple(g): group_err(g) for g in groups}
    while len(groups) > 6:
        best = None
        for a in range(len(groups)):
            for b in range(a + 1, len(groups)):
                m = groups[a] + groups[b]
                e = group_err(m) - errs[tuple(groups[a])] - errs[tuple(groups[b])]
                if best is None or e < best[0]:
                    best = (e, a, b, m)
        _, a, b, m = best
        errs[tuple(m)] = group_err(m)
        groups = [g for i, g in enumerate(groups) if i not in (a, b)] + [m]
    spr_pals = []
    kind_pal = {}
    for gi, g in enumerate(groups):
        c = kmeans(np.vstack([kpix[k] for k in g]), 3)
        pal = sorted((nearest7800(v, avoid=[bg_c]) for v in c), key=lambda q: NTSC[q].sum())
        spr_pals.append(pal)
        for k in g:
            kind_pal[k] = gi + 2
    while len(spr_pals) < 6:
        spr_pals.append([0x0F, 0x0F, 0x0F])

    # frames -> MARIA's fixed half, 16-line parts packed into the blocks
    maria = bytearray(8 * BANK)               # MARIA's half, bank 7 at offset 7*BANK
    col = {b: 0 for b in SPR_BLOCKS}
    placed = {}
    for key, px in frames.items():
        pal = kind_pal[kind_of(key)]
        idx, _ = quantize(px, NTSC[spr_pals[pal - 2]], bg_rgb)
        h, w = idx.shape
        wb = (w + 3) // 4
        wide = np.zeros((h, wb * 4), dtype=int)
        wide[:, :w] = idx
        parts = []
        for p0 in range(0, h, 16):
            blk = next(b for b in SPR_BLOCKS if col[b] + wb <= 256)
            c0 = col[blk]
            col[blk] += wb
            for r in range(16):
                if p0 + r >= h:
                    break
                bs = pack160a(wide[p0 + r])
                addr = ((blk + 15 - r) << 8) + c0
                off = 7 * BANK + addr - 0xC000
                maria[off:off + wb] = bytes(bs)
            parts.append((blk, c0))
        placed[key] = (pal, wb, parts)

    table = []   # (ox, oy, glo, pw, page) per 16-line part; the player first
    pblocks = []  # the game's push blocks: in RAM, not the static table
    ENEMY_TYPES = {"oSnake": 1, "oBat": 2, "oSpiderHang": 3}   # ported (src/enemies.asm ET_*)
    enemy_frame = {}                          # object name -> its frame's (glo, pw, page)
    for o in objs:
        pal, wb, parts = placed[o["key"]]
        if game and o.get("name") in ENEMY_TYPES:
            enemy_frame[o["name"]] = (parts[0][1], (pal << 5) | ((32 - wb) & 31), parts[0][0])
            continue
        if game and o.get("name") == "oPushBlock":
            pblocks.append((int(o["x"]), int(o["y"]), parts[0][1],
                            (pal << 5) | ((32 - wb) & 31), parts[0][0]))
            continue
        pw = (pal << 5) | ((32 - wb) & 31)
        for pi, (blk, c0) in enumerate(parts):
            if o.get("player"):
                table.append(("player", 0, c0, pw, blk))
                break
            table.append((int(math.floor(o["x"] / 2)), int(o["y"]) + 16 * pi, c0, pw, blk))
    player = table[0]
    table = sorted(table[1:], key=lambda t: t[1])   # by y: the cart walks a slice
    assert len(table) <= 255
    # the slice that can be in view from camera row r (the view's first tile row): a
    # part is placed when D = y - 16r + 16 is 1..207 (zones 0-12)
    import bisect
    ys = [t[1] for t in table]
    ystart = [bisect.bisect_left(ys, 16 * r - 15) for r in range(24)]
    yend = [bisect.bisect_left(ys, 16 * r + 192) for r in range(24)]

    # ---- start: the entrance ----
    ent = [i for i in R.inst.values() if R.objs[i.object_index]["name"] == "oEntrance"]
    ex, ey = (ent[0].x, ent[0].y) if ent else (16, 16)
    cx0 = max(0, min(176, int(ex // 2) - 76))
    cy0 = max(0, min(368, int(ey) - 80))

    # ---- bank 0 (CPU): what reset copies to MARIA's RAM ----
    bank0 = bytearray()
    for k in range(16):
        bank0 += bytes(pages[k])
    map_src = 0x8000 + len(bank0)
    for y in range(H):
        bank0 += bytes(grid[y])
    lm_src = 0x8000 + len(bank0)
    if game:
        # the logic map: bit 0 solid (oSolid: bricks, blocks, push blocks, traps, altars),
        # bit 1 ladder (oLadder), bit 2 a ladder's top (oPlatform). One byte a cell.
        lmap = [[0] * W for _ in range(H)]
        for i in R.inst.values():
            if i.x % 16 or i.y % 16:
                continue
            cx, cy = int(i.x) // 16, int(i.y) // 16
            if not (0 <= cx < W and 0 <= cy < H):
                continue
            anc = R.anc[i.object_index]
            if R.res["oSolid"] in anc and R.res["oMoveableSolid"] not in anc:
                lmap[cy][cx] |= 1                       # (push blocks move: RAM)
            if R.res["oLadder"] in anc:
                lmap[cy][cx] |= 2
            if R.res["oPlatform"] in anc:
                lmap[cy][cx] |= 4
        for y in range(H):
            bank0 += bytes(lmap[y])
        bank0 += bytes(6 * 256 - W * H)   # reset copies six pages
    assert len(bank0) <= BANK

    # ---- the fixed bank's tables ----
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))

    run_bytes = []
    run_ptr = []
    for y in range(H):
        run_ptr.append(len(run_bytes))
        for x, p in runs[y]:
            run_bytes += [x, p << 5]
        run_bytes += [W, 0]
    eq = [
        f"NCHB       = ${nbytes:02X}",
        f"CHRSRC     = $8000",
        f"MAPSRC     = ${map_src:04X}",
        f"MAPLEN     = ${W * H:04X}",
        f"DIGBASE    = ${dig_base:02X}",
        f"NOBJ       = ${len(table):02X}",
        f"CX0        = ${cx0:02X}",
        f"CY0L       = ${cy0 & 0xFF:02X}",
        f"CY0H       = ${cy0 >> 8:02X}",
        f"BGCOL      = ${bg_c:02X}",
        f"CTRLON     = ${0x60 if nodma else 0x50:02X}",
        f"VERIFY     = ${1 if verify else 0:02X}",
        f"LMSRC      = ${lm_src:04X}",
        f"PL_GLO     = ${player[2]:02X}",
        f"PL_PW      = ${player[3]:02X}",
        f"PL_PG      = ${player[4]:02X}",
    ]
    tab("PALS", pal0 + [0] + pal1 + [0] + sum(([p[0], p[1], p[2], 0] for p in spr_pals), []))
    tab("ROWLO", [(MAP_MARIA + y * W) & 0xFF for y in range(H)])
    tab("ROWHI", [(MAP_MARIA + y * W) >> 8 for y in range(H)])
    L.append("RUNPTRS:")  # filled in after the code is placed (needs RUNS' address)
    tab("OXL", [t[0] & 0xFF for t in table])
    tab("OXH", [(t[0] >> 8) & 0xFF for t in table])
    tab("OYL", [t[1] & 0xFF for t in table])
    tab("OYH", [(t[1] >> 8) & 0xFF for t in table])
    tab("OGLO", [t[2] for t in table])
    tab("OPW", [t[3] for t in table])
    tab("OPG", [t[4] for t in table])
    if game:
        px0, py0 = int(ex) + 8, int(ey) + 8          # scrInitLevel: the entrance + 8
        if start:                                     # a test's own start
            px0, py0 = start
        eq.append(f"PX0        = ${px0:04X}")
        eq.append(f"PY0        = ${py0:04X}")
        tab("LMROWLO", [(0x4000 + y * W) & 0xFF for y in range(H)])
        tab("LMROWHI", [(0x4000 + y * W) >> 8 for y in range(H)])
        # moveTo's round(1 / frac) for an 8.8 fraction f/256 (GM8's round: to even);
        # 0 stands for 256 (f = 1)
        # The original's speeds come from decimal constants (gravity in 0.1 steps, a
        # jump of -4, friction 0.6/0.8), so each 8.8 fraction stands for the simplest
        # decimal in its range [f - 0.5, f + 0.5) / 256: 102 (0.398) is 0.4, whose
        # round(2.5) is 2, not round(2.51) = 3.
        from fractions import Fraction

        def simplest(f):
            lo, hi = Fraction(2 * f - 1, 512), Fraction(2 * f + 1, 512)
            for d in (10, 100, 1000):
                k = -(-lo.numerator * d // lo.denominator)      # ceil(lo * d)
                if Fraction(k, d) < hi:
                    return Fraction(k, d)
            return Fraction(f, 256)
        rinv = [0]
        for f in range(1, 256):
            r = round(1 / float(simplest(f)))
            rinv.append(0 if r >= 256 else r)
        tab("RINV", rinv)
        jg = [round(jt / 10 * 256) for jt in range(11)]   # gravityIntensity by jumpTime
        tab("JGRAVL", [v & 0xFF for v in jg])
        tab("JGRAVH", [v >> 8 for v in jg])
        # the player's sprites' boxes from the origin (SP_* in src/player.asm), for
        # instance_place: x left, right, y top, bottom (inclusive)
        spnames = ["sStandLeft", "sWhoaLeft", "sRunLeft", "sLookRunL", "sDuckLeft",
                   "sCrawlLeft", "sLookLeft", "sJumpLeft", "sFallLeft", "sHangLeft",
                   "sPushLeft", "sClimbUp", "sDuckToHangL", "sStunL", "sDieL",
                   "sDieLBounce", "sDieLFall", "sDieLL", "sDieLR"]
        sinfo = R.idx["sprite_info"]
        boxes = []
        for n in spnames:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            boxes.append((l - ox, r - ox, tp - oy, b - oy))
        assert len(pblocks) <= 16
        eq.append(f"NPB        = ${len(pblocks):02X}")
        if pblocks:
            eq.append(f"PB_GLO     = ${pblocks[0][2]:02X}")
            eq.append(f"PB_PW      = ${pblocks[0][3]:02X}")
            eq.append(f"PB_PG      = ${pblocks[0][4]:02X}")
        else:
            eq += ["PB_GLO     = $00", "PB_PW      = $00", "PB_PG      = $C0"]
        tab("PB0XL", [b[0] & 0xFF for b in pblocks] or [0])
        tab("PB0XH", [b[0] >> 8 for b in pblocks] or [0])
        tab("PB0YL", [b[1] & 0xFF for b in pblocks] or [0])
        tab("PB0YH", [b[1] >> 8 for b in pblocks] or [0])
        # the enemies: every oEnemy in creation order (the test harness's slots); the
        # ones not ported yet are $FF (drawn from the static table)
        import gmrun as _g
        ens = [i for i in sorted(R.inst.values(), key=lambda i: i.id)
               if R.res["oEnemy"] in R.anc[i.object_index]]
        assert len(ens) <= 32
        et, exs, eys, evx, ef, er, eg = [], [], [], [], [], [], []
        for k, i in enumerate(ens):
            name = R.objs[i.object_index]["name"]
            et.append(ENEMY_TYPES.get(name, 0xFF))
            exs.append(int(i.x))
            eys.append(int(i.y))
            evx.append(int(round(getattr(i, "xVel", 0) * 256)) & 0xFFFF)
            ef.append(int(getattr(i, "facing", 0)))
            er.append(_g.lfsr_seed(k))
            eg.append(enemy_frame.get(name, (0, 0, 0xC0)))
        eq.append(f"NEN0       = ${len(ens):02X}")
        for nm, vals in (("EN0T", et), ("EN0XL", [v & 0xFF for v in exs]),
                         ("EN0XH", [v >> 8 for v in exs]), ("EN0YL", [v & 0xFF for v in eys]),
                         ("EN0YH", [v >> 8 for v in eys]), ("EN0VXL", [v & 0xFF for v in evx]),
                         ("EN0VXH", [v >> 8 for v in evx]), ("EN0F", ef),
                         ("EN0RL", [v & 0xFF for v in er]), ("EN0RH", [v >> 8 for v in er]),
                         ("EN0GLO", [g[0] for g in eg]), ("EN0PW", [g[1] for g in eg]),
                         ("EN0PG", [g[2] for g in eg])):
            tab(nm, vals or [0])
        tab("TENFR", [round(k * 25.6) for k in range(10)])   # tenths' fractions (en_grav)
        tab("NOISE", noise_table())                           # en_grav's x.4 points
        tab("BIT8", [1 << k for k in range(8)])
        dn = [min(2, max(0, (i - 32) // 16 + 1)) for i in range(96)]
        tab("DN", dn)                                 # the enemy tests' NB column
        tab("DN3", [3 * v for v in dn])               #   and row (times 3)
        tab("SQL", [(v * v) & 0xFF for v in range(160)])  # squares (en_dist90, bat_delta)
        tab("SQH", [(v * v) >> 8 for v in range(160)])
        tab("PBL", [v[0] & 0xFF for v in boxes])
        tab("PBR", [v[1] & 0xFF for v in boxes])
        tab("PBT", [v[2] & 0xFF for v in boxes])
        tab("PBB", [v[3] & 0xFF for v in boxes])
        # the enemies' sprites' boxes (en_collide; EBOXB in src/enemies.asm)
        eb = []
        for n in ["sSnakeWalkL", "sBatHang", "sBatLeft", "sSpiderHang", "sSpiderFlip", "sSpider"]:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            eb.append((l - ox, r - ox, tp - oy, b - oy))
        assert sinfo["sBatLeft"]["bbox_lrbt"] == sinfo["sBatRight"]["bbox_lrbt"]
        tab("EBX0", [v[0] & 0xFF for v in eb])
        tab("EBX1", [v[1] & 0xFF for v in eb])
        tab("EBY0", [v[2] & 0xFF for v in eb])
        tab("EBY1", [v[3] & 0xFF for v in eb])
        pf = [placed[k] for k in player_keys]
        tab("PFGLO", [q[2][0][1] for q in pf])
        tab("PFPW", [(q[0] << 5) | ((32 - q[1]) & 31) for q in pf])
        tab("PFPG", [q[2][0][0] for q in pf])
    tab("YSTART", ystart)
    tab("YEND", yend)
    tab("RUNS", run_bytes)

    src_name = "game.asm" if game else "scrolltest.asm"
    src = []
    for ln in (ROOT / "src" / src_name).read_text().splitlines():
        if ln.strip().startswith(";@INCLUDE"):
            src += (ROOT / "src" / ln.split()[1]).read_text().splitlines()
        else:
            src.append(ln)
    if not prof:                          # the profiling marks (;@PROF): --prof only
        src = [ln for ln in src if ";@PROF" not in ln]

    # the game's tables: a RAM image (the CPU's bank RAM at $5000), kept in bank 0 and
    # copied at reset; the fixed bank keeps code (and its few hand-written tables)
    TABRAM = 0x5000
    ram_eq = []
    if game:
        img, offs = bytearray(), {}
        for t in L:
            if t == "RUNPTRS:":
                offs["RUNLO"] = len(img)
                img += bytes(H)
                offs["RUNHI"] = len(img)
                img += bytes(H)
            elif t.endswith(":"):
                offs[t[:-1]] = len(img)
            else:
                img += bytes(int(v.strip()[1:], 16) for v in t.split(".byte", 1)[1].split(","))
        runs_ram = TABRAM + offs["RUNS"]
        for k, pp in enumerate(run_ptr):
            img[offs["RUNLO"] + k] = (runs_ram + pp) & 0xFF
            img[offs["RUNHI"] + k] = (runs_ram + pp) >> 8
        assert len(img) <= 0x1000, f"the RAM tables are {len(img)} bytes"
        assert W * H <= 0xB00, "the logic map reaches the slots at $4B00"
        tab_src = 0x8000 + len(bank0)
        bank0 += img
        assert len(bank0) <= BANK
        ram_eq = [f"{n:10s} = ${TABRAM + o:04X}" for n, o in offs.items()] + [
            f"TABSRC     = ${tab_src:04X}", f"TABPG      = ${(len(img) + 255) // 256:02X}",
            f"TABRAM     = ${TABRAM:04X}"]
        print(f"tables in RAM: {len(img)} bytes at ${TABRAM:04X} (from bank 0 at ${tab_src:04X})")

    def assemble(runlo, runhi):
        lines = []
        for ln in src:
            if ln.strip() == ";@EQUATES":
                lines += eq
            elif ln.strip() == ";@TABLES" and game:
                lines += ram_eq
            elif ln.strip() == ";@TABLES":
                for t in L:
                    if t == "RUNPTRS:":
                        lines += ["RUNLO:"] + [f"    .byte ${v:02X}" for v in runlo]
                        lines += ["RUNHI:"] + [f"    .byte ${v:02X}" for v in runhi]
                    else:
                        lines.append(t)
            else:
                lines.append(ln)
        a = asm.Assembler()
        code = bytes(a.assemble(lines))
        return a, code

    a, code = assemble([0] * H, [0] * H)
    runs_at = a.sym["RUNS"]
    a, code = assemble([(runs_at + p) & 0xFF for p in run_ptr],
                       [(runs_at + p) >> 8 for p in run_ptr])
    assert a.sym["RUNS"] == runs_at
    assert len(code) == BANK, f"fixed bank is {len(code)} bytes"
    end = a.sym["code_end"]
    assert end <= 0xFF80, f"code runs to ${end:04X}: $FF80-$FFF7 stay free"

    # ---- the area bank (1, the Mines; the game only): assembled at $8000 with the fixed
    # bank's symbols. It may not redefine any of them (a label of its own named like a
    # fixed-bank routine would quietly take its calls). ----
    area = b""
    if game:
        msrc = [ln for ln in (ROOT / "src" / "mines.asm").read_text().splitlines()
                if prof or ";@PROF" not in ln]
        am = asm.Assembler()
        am.sym.update(a.sym)
        area = bytes(am.assemble(msrc))
        shadow = [n for n, v in a.sym.items() if am.sym.get(n) != v]
        assert not shadow, f"mines.asm redefines fixed-bank names: {shadow[:8]}"
        assert len(area) <= BANK, f"the Mines' bank is {len(area)} bytes"
        assert a.sym["AREA_STEP"] == 0x8000 and area[0] == area[3] == area[6] == 0x4C
    # MARIA draws only from her fixed half and her RAM, and an object straddling zones
    # can read up to 15 pages below a block: her bytes in the window must be the same in
    # every bank, so switching banks mid-frame changes nothing she reads
    for k in range(1, 7):
        assert maria[k * BANK:(k + 1) * BANK] == maria[0:BANK], f"MARIA's bank {k} differs"

    cpu = bytearray(b"\xFF" * (8 * BANK))
    cpu[0:len(bank0)] = bank0
    cpu[7 * BANK:8 * BANK] = code
    cpu[BANK:BANK + len(area)] = area

    def write(path, cpu_half):
        body = bytes(cpu_half) + bytes(maria)
        h = bytearray(128)
        h[0] = 3
        h[1:17] = b"ATARI7800".ljust(16, b"\0")
        h[17:49] = b"Spelunky 7800 scroll test".ljust(32, b"\0")
        h[49:53] = len(body).to_bytes(4, "big")
        h[53:55] = CART_TYPE.to_bytes(2, "big")
        h[55] = 1
        h[57] = 0
        h[100:128] = b"ACTUAL CART DATA STARTS HERE"
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        Path(path).write_bytes(bytes(h) + body)
        return hashlib.sha256(bytes(h) + body).hexdigest()

    sha = write(out, cpu)
    import sign7800
    signed = sign7800.signed(bytes(cpu))
    sout = str(out).replace(".a78", "-signed.a78")
    write(sout, signed)
    sym_path = Path(out).with_suffix(".sym")
    sym_path.write_text("\n".join(f"{k} ${v:04X}" for k, v in sorted(a.sym.items(), key=lambda kv: kv[1])))

    print(f"level {level} seed {seed}: {len(stacks)} cells + 16 digits = {ntotal} characters "
          f"({sum(1 for v in chars.values() if v[1] == 1)} in palette 1)")
    print(f"palette runs a row: max {max(run_counts)}, mean {sum(run_counts) / H:.2f}")
    print(f"sprite objects {len(table)} parts, {len(frames)} frames, "
          f"columns used {col}")
    print(f"BACKGRND ${bg_c:02X}  P0 {[f'${c:02X}' for c in pal0]}  P1 {[f'${c:02X}' for c in pal1]}")
    print(f"sprite palettes {[[f'${c:02X}' for c in p] for p in spr_pals]}")
    print(f"groups {groups}")
    print(f"code $C000-${end - 1:04X} ({end - 0xC000} bytes); bank 0 {len(bank0)} bytes"
          + (f"; bank 1 (the Mines) {len(area)} bytes" if game else ""))
    print(f"wrote {out} (sha256 {sha[:16]}) and {sout}")

    if preview:
        prev = Image.new("RGB", (W * 8 * 2, H * 16), tuple(int(v) for v in bg_rgb))
        allpal = {0: pal0, 1: pal1}
        for (cx, cy), st in cells.items():
            ci, p, idx = chars[st]
            for yy in range(16):
                for xx in range(8):
                    if idx[yy, xx]:
                        c = tuple(int(v) for v in NTSC[allpal[p][idx[yy, xx] - 1]])
                        prev.putpixel((cx * 16 + xx * 2, cy * 16 + yy), c)
                        prev.putpixel((cx * 16 + xx * 2 + 1, cy * 16 + yy), c)
        # in the cart's order (sorted by y; MARIA draws a later header on top)
        for o in sorted(objs[1:], key=lambda o: int(o["y"])):
            pal, wb, parts = placed[o["key"]]
            idx, _ = quantize(frames[o["key"]], NTSC[spr_pals[pal - 2]], bg_rgb)
            for yy in range(idx.shape[0]):
                for xx in range(idx.shape[1]):
                    if idx[yy, xx]:
                        c = tuple(int(v) for v in NTSC[spr_pals[pal - 2][idx[yy, xx] - 1]])
                        X = (int(o["x"] // 2) + xx) * 2
                        Y = int(o["y"]) + yy
                        if 0 <= X < prev.size[0] - 1 and 0 <= Y < prev.size[1]:
                            prev.putpixel((X, Y), c)
                            prev.putpixel((X + 1, Y), c)
        pp = Path(out).with_name(Path(out).stem + "-preview.png")
        prev.save(pp)
        print("preview", pp)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=int, default=79191)   # budget.py's (1, 10): the busiest zone
    ap.add_argument("-o", "--out", default=str(ROOT / "build" / "scrolltest.a78"))
    ap.add_argument("--preview", action="store_true")
    ap.add_argument("--bias", type=float, default=0.85,
                    help="a cell takes palette 1 only if its error there is under bias x palette 0's")
    ap.add_argument("--nodma", action="store_true",
                    help="MARIA's DMA left off: the idle count is then the builder's own cost")
    ap.add_argument("--p0", default="sLadder",
                    help="sprite names (comma-separated) whose cells always take palette 0")
    ap.add_argument("--start", default="", help="x,y: the player starts here (tests)")
    ap.add_argument("--prof", action="store_true",
                    help="keep the profiling marks (;@PROF: the player's phases)")
    ap.add_argument("--verify", action="store_true",
                    help="the game rebuilds each zone's runs after the incremental update and "
                         "counts differences ($1F98)")
    ap.add_argument("--game", action="store_true",
                    help="the game (src/game.asm) instead of the scroll test")
    a = ap.parse_args()
    out = a.out
    if a.game and out == str(ROOT / "build" / "scrolltest.a78"):
        out = str(ROOT / "build" / "game.a78")
    start = tuple(int(v) for v in a.start.split(",")) if a.start else None
    build(a.level, a.seed, out, a.preview, a.bias, a.nodma,
          tuple(k for k in a.p0.split(",") if k), a.game, start, a.verify, a.prof)


if __name__ == "__main__":
    main()
