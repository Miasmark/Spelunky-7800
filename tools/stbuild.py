#!/usr/bin/env python3
"""Build the scroll test cart (docs/SCROLLTEST.md).

    python -I tools/stbuild.py [--level 1] [--seed 79191] [-o build/scrolltest.a78] [--preview]

One Mines level made by the original generator (tools/levelgen.py), cut down to what the
cart's generator keeps and built into the level's tables by the cart builder's model
(tools/levelbuild.py) from the area's fixed art (tools/area.py):
- each distinct 16 x 16 cell -> one 8 x 16 double-wide 160A character, composed from the
  area's layers in palette 0 (terrain: two browns and gold) or palette 1 (the stone
  colours); the HUD's hex digits are characters 1-16;
- the area's sprite frames in MARIA's fixed half (block $C000, then $E000), six palettes
  (2-7) shared by kind;
- the character map and the characters are copied into MARIA's RAM at reset (map $6000,
  characters $4000) from bank 0 of the CPU's half.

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
import levelgen  # noqa: E402
import palette  # noqa: E402

CART_TYPE = 0xE002
BALLJ = 30                          # bank 5's jumps at $8000: the generator's, src/ball.asm's nine
BANK = 0x4000
DUMP = ROOT / "build" / "gmk"
MAP_MARIA = 0x50D6          # MARIA's RAM: the character map, row r at $50D6 + 256 r
                            #   (the area's sprite block at $6000, columns 0-213)
CHR_PAGE = 0x40             # MARIA's RAM: the characters, pages $40-$4F
SPR_BLOCKS = [0xC0, 0xE0]   # MARIA's fixed half: 16-line sprite blocks (holes $B0, $D0, $F0)

NTSC = np.array([palette.mame7800(c) for c in range(256)], dtype=float)


DARK_RADII = [16, 32] + list(range(36, 100, 4))


def dark_step(d):
    """The dimming's step for the nearest light's distance d (0-160): 0-4."""
    return sum(d >= t for t in (20, 60, 100, 132))


def dark_radius(d):
    """The player's circle there, 96 - 64 * min(d / 160, 0.9), to a multiple of 4."""
    return 4 * round((96 - 64 * min(d / 160, .9)) / 4)


def dark_pals(pals, bg, n):
    """The palettes (BACKGRND's place, three colours; eight) dimmed: n 0 as lit, 1-5 on a
    dark level (the back black; n - 1 brightness steps down, never under 2, hue kept)."""
    out = []
    for k, p in enumerate(pals):
        out.append((bg if n == 0 else 0) if k == 0 else 0)
        out += [c if n == 0 else (c & 0xF0) | max(min(c & 15, 2), (c & 15) - (n - 1)) for c in p]
    return out


def dark_tables(pal0, pal1, spr_pals, bg):
    """src/dark.asm's tables: the palettes, the player's circle and the step by the nearest
    light's distance / 4, half a circle's width by the height / 2, the grid's rows."""
    import math
    import levelbuild
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))
    pals = [list(pal0), list(pal1)] + [list(p[:3]) for p in spr_pals]
    assert len(pals) == 8
    tab("DPAL", sum((dark_pals(pals, bg, n) for n in range(6)), []))
    tab("DPOF", [32 * n for n in range(6)])
    tab("DRAD", [dark_radius(4 * k + 2 if k < 40 else 160) for k in range(41)])
    tab("DSTEP", [1 + dark_step(4 * k) for k in range(41)])
    rad = [r for r in DARK_RADII]
    ofs, at = {}, 0
    for r in rad:
        ofs[r] = at
        at += r // 2 + 1
    for nm, fn in (("DHLO", "<"), ("DHHI", ">")):
        L.append(f"{nm}:")
        L.append("    .byte " + ",".join(f"{fn}DHALF+{ofs.get(4 * k, 0)}" for k in range(25)))
    tab("DHALF", sum(([math.isqrt(r * r - y * y) for y in range(0, r + 1, 2)] for r in rad), []))
    tab("DGRL", [(0x6000 + levelbuild.GW * y) & 0xFF for y in range(levelbuild.H)])
    tab("DGRH", [(0x6000 + levelbuild.GW * y) >> 8 for y in range(levelbuild.H)])
    return L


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


def solid_inside(px8, idx, pal_rgb):
    """idx (quantize's) with the visible pixels that came out as the background but don't
    touch the sprite's outside (transparent pixels reached from its border) given their
    nearest palette colour instead: a dark pixel inside the body no longer shows what's
    behind it (a ladder through the climbing player: the user, 2026-12-03). Its outline,
    on the outside, stays the background."""
    h, w = idx.shape
    op = px8[:, :, 3] > 0
    ext = np.zeros((h + 2, w + 2), bool)
    ext[0, 0] = True
    st = [(0, 0)]
    while st:
        y, x = st.pop()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            yy, xx = y + dy, x + dx
            if 0 <= yy < h + 2 and 0 <= xx < w + 2 and not ext[yy, xx]:
                if not (1 <= yy <= h and 1 <= xx <= w) or not op[yy - 1, xx - 1]:
                    ext[yy, xx] = True
                    st.append((yy, xx))
    out = idx.copy()
    cols = np.asarray(pal_rgb, dtype=float)
    for y in range(h):
        for x in range(w):
            if op[y, x] and idx[y, x] == 0 and not any(
                    ext[y + 1 + dy, x + 1 + dx] for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y, x] = 1 + int(((cols - px8[y, x, :3]) ** 2).sum(1).argmin())
    return out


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
    out = [0] * (18 * 8)
    # row 17: an arrow's run (0.2 its first step, its create event's myGrav; then 0.6)
    runs = [(si, sel, float(s), d) for si, s in enumerate(range(-6, 11))
            for sel, d in ((0, 0.2), (1, 0.6))] + [(17, 1, 0.0 + 0.2, 0.6)]
    for si, sel, v, d in runs:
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


def noise_table3():
    """The same for steps of 0.3 (the giant spider's gravity): [(S + 6) * 4 + neg * 2 +
    (x >= 8)], bit x & 7."""
    import math
    out = [0] * (17 * 4)
    for si, s in enumerate(range(-6, 11)):
        v = float(s)
        for _ in range(200):
            v = v + 0.3
            if v > 10:
                v = 10.0
            a = abs(v)
            t = round(a * 10)
            if t % 10 == 4 and round(1 / (a - math.floor(a))) == 3:
                w = t // 10
                out[si * 4 + (v < 0) * 2 + (w >= 8)] |= 1 << (w & 7)
            if v == 10:
                break
    return out


def build(level, seed, out, preview=False, bias=0.85, nodma=False, p0=(), game=False,
          start=None, verify=False, prof=False, fixed=False, genseed=None, measure=False,
          genlevel=1, gendark=False):
    """The game (game=True) boots into a level its own generator makes (banks 5 and 6),
    seeded from POKEY at the button's press, or from genseed (a test: no wait); with
    fixed=True it starts in the original's level (level, seed), preloaded, as the
    comparisons need. The scroll test is always preloaded."""
    lvgen = game and not fixed
    import area
    import levelbuild
    R = levelgen.generate(str(DUMP), level, seed)
    G = levelbuild.from_twin(R)
    A = area.Area(bias, p0, measure or not game)
    T, S = A.terrain, A.sprites
    LV = levelbuild.level(G, A)
    W, H = levelbuild.W, levelbuild.H
    bg_c = T.bg
    pal0, pal1 = T.pals
    spr_pals = S.pals
    pages = LV.pages
    nbytes = 2 * LV.nchars                       # bytes used in each of the 16 pages
    dig_base = 2
    grid = LV.map
    runs = LV.runs
    run_counts = [len(r) for r in runs]
    player = ("player", 0) + S.header(S.player_keys[0])
    table = LV.table
    import bisect
    # the slice that can be in view from camera row r (the view's first tile row): a
    # part is placed when D = y - 16r + 16 is 1..207 (zones 0-12)
    ys = [t[1] for t in table]
    ystart = [bisect.bisect_left(ys, 16 * r - 15) for r in range(24)]
    yend = [bisect.bisect_left(ys, 16 * r + 192) for r in range(24)]
    maria = bytearray(8 * BANK)               # MARIA's half, bank 7 at offset 7*BANK
    maria[7 * BANK:] = S.maria
    for k in range(7):                        # the window block's image, in every bank
        maria[k * BANK:(k + 1) * BANK] = S.win
    if game:                                  # the transition room's art, in pages every zone
        import roomart                        #   of play has as holes (G3-9d)
        for k in range(7):                    # (the HUD's small icons, in every bank)
            for o, v in area.hud_small().items():
                maria[k * BANK + o] = v
        ROOM = roomart.build(ROOT / "build" / "gmk", NTSC)
        assert not any(maria[7 * BANK + 0x3000:]) and not any(S.win[0x3000:])
        for k in range(7):
            maria[k * BANK + 0x3000:(k + 1) * BANK] = ROOM[0].image(0xB0)
        maria[7 * BANK + 0x3000:] = ROOM[0].image(0xF0)
    px0, py0, cx0, cy0 = LV.start

    # ---- bank 0 (CPU): what reset copies to MARIA's RAM ----
    bank0 = bytearray()
    lvgen = game and not fixed
    for k in range(16):
        bank0 += bytes(pages[k]) + (bytes(256 - len(pages[k])) if game else b"")
    map_src = 0x8000 + len(bank0)
    for y in range(H):
        bank0 += bytes(grid[y])
    if game:
        bank0 += bytes(6 * 256 - W * H)   # the map: six pages, zero-padded
    lm_src = 0x8000 + len(bank0)
    if game:
        # the logic map: bit 0 solid (oSolid: bricks, blocks, push blocks, traps, altars),
        # bit 1 ladder (oLadder), bit 2 a ladder's top (oPlatform). One byte a cell.
        lmap = LV.lmap
        for y in range(H):
            bank0 += bytes(lmap[y])
        bank0 += bytes(6 * 256 - W * H)   # reset copies six pages
    assert len(bank0) <= BANK
    if lvgen:                                 # the game: every level generated, so no
        bank0 = bytearray()                   #   preloaded one (its names stay, unused)

    # ---- the fixed bank's tables ----
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))

    run_bytes = []
    run_ptr = []
    lruns = levelbuild.level_runs(LV) if game else None
    for y in range(H):
        run_ptr.append(len(run_bytes))
        if game:                      # (empty stretches: runs of their own, src/game.asm)
            for x, c in lruns[y]:
                run_bytes += [x, c]
        else:
            for x, p in runs[y]:
                run_bytes += [x, p << 5]
        run_bytes += [W, 0]
    eq = [
        f"NCHB       = ${nbytes:02X}",
        "CHRSRC     = $%04X" % (0x8000 + BALLJ),     # (after src/ball.asm's jumps)
        "GSKPUN     = $%02X" % int(os.environ.get("SPL_KPUN") or 0),   # (tests: kaliPunish)
        "PREB       = $05",                 # a test cart's preloaded level: bank 5 (O8)
        "PSTSRC     = $9C00",               #   its play state after the image
        *([] if fixed else [f"MAPSRC     = ${map_src:04X}", "MAPPG      = $00"]),
        f"MAPLEN     = ${W * H:04X}",
        f"MAPCOLS    = ${W:02X}",
        f"MAPROWS    = ${H:02X}",
        f"DIGBASE    = ${dig_base:02X}",
        f"NOBJ       = ${len(table):02X}",
        f"CX0        = ${cx0:02X}",
        f"CY0L       = ${cy0 & 0xFF:02X}",
        f"CY0H       = ${cy0 >> 8:02X}",
        f"BGCOL      = ${bg_c:02X}",
        f"CTRLON     = ${0x60 if nodma else 0x50:02X}",
        f"VERIFY     = ${1 if verify else 0:02X}",
        *([] if fixed else [f"LMSRC      = ${lm_src:04X}", "LMPG       = $00"]),
        f"LVGEN      = ${1 if lvgen else 0:02X}",
        f"GSFIX      = ${1 if genseed is not None else 0:02X}",
        f"GSLV       = ${genlevel:02X}",           # a new game's level (tests: --genlevel)
        f"GSND       = ${0 if gendark else 1:02X}",  # its noDarkLevel (tests: --gendark)
        # a new game's crime (tests: SPL_CRIME: a thief level, "m" first a murderer)
        "GSCRIME    = $%02X" % ((0x80 if os.environ.get("SPL_CRIME", "").startswith("m") else 0)
                             | int(os.environ.get("SPL_CRIME", "").lstrip("m") or 0)),
        "GSARR      = %d" % int(os.environ.get("SPL_ARROWS", "0")),  # its arrows (tests)
        "GSROPE     = %d" % int(os.environ.get("SPL_ROPES", "4")),   # its ropes (tests: SPL_ROPES)
        # a new game's money (tests: SPL_MONEY, decimal; BCD, low byte first)
        *["GSM%d       = $%s" % (k, ("%06d" % int(os.environ.get("SPL_MONEY", "0")))[4 - 2 * k:6 - 2 * k])
          for k in range(3)],
        f"GSTART     = ${1 if (start and game and not fixed) else 0:02X}",  # a test's start
        # a new game's carried item (tests: SPL_CARRY, the kind + 1: 14 the shotgun)
        "GSCARRY    = $%02X" % __import__("g1kinds").carry(os.environ.get("SPL_CARRY", ""))[0],
        # a new game's equipment (tests: SPL_EQUIP: names or 4 hex digits)
        "GSEQ0      = $%02X" % __import__("g1kinds").equip(os.environ.get("SPL_EQUIP", ""))[0][0],
        "GSEQ1      = $%02X" % (__import__("g1kinds").equip(os.environ.get("SPL_EQUIP", ""))[0][1]
                                # (a preloaded level: the twin's generator set madeUdjatEye
                                #   if it made a key; the cart's generator doesn't run)
                                | (0x10 if fixed and getattr(R.G, "madeUdjatEye", 0) else 0)),
        # a new game's favour and kaliGift (tests: SPL_FAVOR=favor,kaliGift; G3-5)
        "GSFAVL     = $%02X" % (int((os.environ.get("SPL_FAVOR") or "0,0").split(",")[0]) & 255),
        "GSFAVH     = $%02X" % ((int((os.environ.get("SPL_FAVOR") or "0,0").split(",")[0]) >> 8) & 255),
        "GSKG       = $%02X" % int((os.environ.get("SPL_FAVOR") or "0,0").split(",")[1]),
        # a level's starting time in steps (tests: SPL_LTIME; the twin's xtime = 30 n; G3-8)
        "GSLTL      = $%02X" % (int(os.environ.get("SPL_LTIME") or 0) & 255),
        "GSLTH      = $%02X" % (int(os.environ.get("SPL_LTIME") or 0) >> 8),
        # the level stream's seed (tests: SPL_LRSEED, hex; the original's $ACE1 else)
        "GLRL       = $%02X" % (int(os.environ.get("SPL_LRSEED", "ACE1"), 16) & 255),
        "GLRH       = $%02X" % (int(os.environ.get("SPL_LRSEED", "ACE1"), 16) >> 8),
        # a real game (generated levels, no test seed): each level's stream from the
        #   generator's state after the level instead (decision D12; tests keep GLRL/GLRH)
        "GLRV       = $%02X" % (1 if (lvgen and genseed is None
                                      and "SPL_LRSEED" not in os.environ) else 0),
        f"SKCTL      = $080F",
        f"RANDOM     = $080A",
        f"PL_GLO     = ${player[2]:02X}",
        f"PL_PW      = ${player[3]:02X}",
        f"PL_PG      = ${player[4]:02X}",
    ]
    SH = []                                   # the shell's tables (bank 2, game only)

    def stab(name, vals):
        if not game:
            return tab(name, vals)
        SH.append(f"{name}:")
        for i in range(0, len(vals), 16):
            SH.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))
    stab("PALS", pal0 + [0] + pal1 + [0] + sum(([p[0], p[1], p[2], 0] for p in spr_pals), []))
    # a message's colours (320A: colour 2) and the sprite palettes 6, 7 put back after
    eq.append(f"MSGWH      = ${nearest7800((255, 255, 255)):02X}")
    eq.append(f"MSGYE      = ${nearest7800((255, 255, 0)):02X}")
    if game:                                  # the transition room's DLIs' colours
        import icons320
        for names, vals in (("W T L P", icons320.KILL_PAL), ("G E S R", icons320.LOOT_PAL),
                            ("FT FK FR FY", icons320.FOLK_PAL), ("B1 B2 B3", roomart.WALL[1:]),
                            ("GR", [roomart.GREY]), ("BL", [roomart.TUNNEL_BLUE])):
            eq += [f"TNC_{n} = ${v:02X}" for n, v in zip(names.split(), vals)]
    eq += [f"SPP{p}C{c + 1}     = ${spr_pals[p - 2][c]:02X}" for p, c in
           ((5, 0), (5, 1), (5, 2), (6, 0), (6, 2))]     # (the HUD's: a dark level's DLIs)
    eq.append(f"SPP6C2     = ${spr_pals[4][1]:02X}")
    eq.append(f"SPP7C2     = ${spr_pals[5][1]:02X}")
    if game:
        # the HUD's headers (zone 0 of each set, written once a level): one a group, at the
        # original's x (half: 160 pixels), in its icon's palette; --measure: one of 20
        HUDMAP = 0x1890
        if A.hud.measure:
            hh = [HUDMAP & 0xFF, 0x60, HUDMAP >> 8, 0x2C, 0]
        else:
            hh = []
            for off, w, x, grp in area.HUD_HDR:
                hh += [(HUDMAP + off) & 0xFF, 0x60, (HUDMAP + off) >> 8,
                       (A.hud.pal[grp] << 5) | ((32 - w) & 31), x // 2]
            assert len(hh) == 20                  # (src/bank0.asm's hud_eq: the icons' after)
        eq.append(f"HUDHN      = ${len(hh):02X}")
        eq.append(f"HUDBP      = ${(A.hud.pal[1] << 5) | 29:02X}")
        eq.append(f"HUDDP      = ${(A.hud.pal[1] << 5) | 30:02X}")
        eq.append(f"HUDSP      = ${(getattr(A.hud, 'sticky_pal', 0) << 5) | 31:02X}")
        eq += [f"HEP{k}{' ' * (8 - len(str(k)))}= ${(p << 5) | 30:02X}" for k, (_, p, _) in enumerate(area.HUD_SMALL)]
        hs = area.hud_small_art()
        assert len(hs[0]) <= 64
        eq += [f"HSBLD      = {hs[1]}", f"HSARR      = {hs[2]}", f"HSN        = {len(hs[0])}"]
        stab("HUDHDR", hh)
        # the treasures' kinds (levelbuild.TREASURES; src/treasure.asm): value (BCD, the
        # Mines: levelType 0 adds nothing), box from the origin, origin, a 20-step wait
        # (kinds 0-4 the level's, 5-9 made in play; in bank 2 with src/things.asm): also
        # the slot type (20 small, 21 big, 22 the gold bars) and the sprite's header
        tv = {"oGoldBar": 500, "oGoldBars": 1000, "oRubyBig": 1600, "oSapphireBig": 1200,
              "oEmeraldBig": 800, "oGoldChunk": 100, "oGoldNugget": 500, "oEmerald": 200,
              "oSapphire": 400, "oRuby": 400}
        twait = {"oRubyBig", "oSapphireBig", "oEmeraldBig", "oEmerald", "oSapphire", "oRuby"}
        made = dict((k[0], k) for k, _ in area.TR_MADE_KEYS)
        sinfo = R.idx["sprite_info"]
        tk = []
        for n in levelbuild.TREASURES + levelbuild.TREASURES_MADE:
            key = A.sprites.thing_key[n] if n in A.sprites.thing_key else made["s" + n[1:]]
            spr = key[0]
            (ox, oy), (l, r, b, t) = sinfo[spr]["origin"], sinfo[spr]["bbox_lrbt"]
            bcd = int(str(tv[n]), 16)
            ty = 23 if n == "oGoldBar" else {2: 20, 4: 21, 8: 22}[ox]
            h = A.sprites.header(key)
            tk.append((bcd & 0xFF, bcd >> 8, l - ox, r - ox, t - oy, b - oy, ox, oy,
                       int(n in twait), ty, h[0], h[1], h[2]))
        for k, nm in enumerate(("TKVL", "TKVH", "TKX0", "TKX1", "TKY0", "TKY1", "TKOX",
                                "TKOY", "TKW", "TKT", "TKGLO", "TKPW", "TKPG")):
            stab(nm, [v[k] for v in tk])
        # the whips (src/player.asm pl_whips; enemies.asm en_whip): kind 0 sWhipRight at
        # x + 16, 1 sWhipLeft at x - 16, 2 sWhipPreR at x - 16, 3 sWhipPreL at x + 16
        wb = []
        #   (the machete's: 4 sSlashRight, 5 sSlashLeft, 6 sMachetePreR, 7 sMachetePreL)
        #   (the mattock's: 8 sMattockHitR, 9 sMattockHitL, 10 sMattockPreR, 11 sMattockPreL)
        for (spr, fr), off in zip(A.sprites.whip_keys + [("sSlashRight", 0), ("sSlashLeft", 0),
                                  ("sMachetePreR", 0), ("sMachetePreL", 0), ("sMattockHitR", 0),
                                  ("sMattockHitL", 0), ("sMattockPreR", 0), ("sMattockPreL", 0)],
                                  (16, -16, -16, 16) * 3):
            (ox, oy), (l, r, b, t) = sinfo[spr]["origin"], sinfo[spr]["bbox_lrbt"]
            wb.append((off + l - ox, off + r - ox, t - oy, b - oy, off))
        #   (in the fixed bank with their x's from the player's, WOFF)
        whrom = []
        for k, nm in enumerate(("WBX0", "WBX1", "WBY0", "WBY1", "WOFF")):
            whrom += [f"{nm}:", "    .byte " + ",".join(f"${v[k] & 0xFF:02X}" for v in wb)]
        # the bomb's two frames (sBombArmed): their headers (src/mines.asm)
        bh = [A.sprites.header(("sBombArmed", k)) for k in range(2)]
        tab("BMGLO", [v[0] for v in bh])
        tab("BMPW", [v[1] for v in bh])
        tab("BMPG", [v[2] for v in bh])
        # the thrown rope's frame (sRopeEnd): its header (pl_rope)
        rh = A.sprites.header(("sRopeEnd", 0))
        tab("REGLO", [rh[0]])
        tab("REPW", [rh[1]])
        tab("REPG", [rh[2]])
        eq.append(f"HUDLEN     = ${len(hh) if A.hud.measure else 65:02X}")   # (with ten icons and the bombs' number)
        eq.append(f"HUDDBG     = ${1 if A.hud.measure else 0:02X}")
        timg = title(maria)                   # (O13: one page in bank 6 at $AF00)
        assert len(timg) <= 256
        OB_TTL = bytes(timg) + bytes(256 - len(timg))
        eq.append(f"TITLELEN   = ${len(timg):02X}")
    # the character map's rows: columns 214-255 of pages $50.. (MAP_MARIA)
    tab("ROWLO", [(MAP_MARIA + 256 * y) & 0xFF for y in range(H)])
    tab("ROWHI", [(MAP_MARIA + 256 * y) >> 8 for y in range(H)])
    L.append("RUNPTRS:")  # filled in after the code is placed (needs RUNS' address)
    tab("OXL", [t[0] & 0xFF for t in table])
    tab("OXH", [(t[0] >> 8) & 0xFF | (t[5] if game else 0) for t in table])   # (hidden in a brick)
    tab("OYL", [t[1] & 0xFF for t in table])
    tab("OYH", [(t[1] >> 8) & 0xFF for t in table])
    tab("OGLO", [t[2] for t in table])
    tab("OPW", [t[3] for t in table])
    tab("OPG", [t[4] for t in table])
    if game:
        if start:                                     # a test's own start
            px0, py0 = start
        eq.append(f"PX0        = ${px0:04X}")
        eq.append(f"PY0        = ${py0:04X}")
        assert W == 42                                # (nb_fill steps from row to row)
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
                   # (SP_ATTACK, 19, follows the five death sprites below)
                   "sDieLBounce", "sDieLFall", "sDieLL", "sDieLR", "sAttackLeft",
                   "sClimbUp2"]               # (SP_CLIMBR, 20: a rope)
        sinfo = R.idx["sprite_info"]
        # PNFR in src/player.asm: the frames of each (GM8's wrap of image_index)
        assert [sinfo[n]["frames"] for n in spnames] == [
            1, 7, 6, 6, 1, 10, 1, 1, 1, 1, 7, 6, 9, 5, 1, 1, 1, 1, 1, 11, 12], "PNFR"
        boxes = []
        for n in spnames:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            boxes.append((l - ox, r - ox, tp - oy, b - oy))
        pblocks = LV.pblocks
        eq.append(f"NPB        = ${len(pblocks):02X}")
        pbh = S.header(S.thing_key["oPushBlock"])
        eq.append(f"PB_GLO     = ${pbh[0]:02X}")
        eq.append(f"PB_PW      = ${pbh[1]:02X}")
        eq.append(f"PB_PG      = ${pbh[2]:02X}")
        tab("PB0XL", [b[0] & 0xFF for b in pblocks] or [0])
        tab("PB0XH", [b[0] >> 8 for b in pblocks] or [0])
        tab("PB0YL", [b[1] & 0xFF for b in pblocks] or [0])
        tab("PB0YH", [b[1] >> 8 for b in pblocks] or [0])
        # the enemies: every oEnemy in creation order; the ones not ported yet are $FF
        # (drawn from the still sprites' table)
        ens = LV.enemies
        eq.append(f"NEN0       = ${len(ens):02X}")
        for nm, vals in (("EN0T", [e["t"] for e in ens]),
                         ("EN0XL", [e["x"] & 0xFF for e in ens]),
                         ("EN0XH", [e["x"] >> 8 for e in ens]),
                         ("EN0YL", [e["y"] & 0xFF for e in ens]),
                         ("EN0YH", [e["y"] >> 8 for e in ens]),
                         ("EN0VXL", [e["vx"] & 0xFF for e in ens]),
                         ("EN0VXH", [e["vx"] >> 8 for e in ens]),
                         ("EN0F", [e["f"] for e in ens]),
                         ("EN0RL", [e["r"] & 0xFF for e in ens]),
                         ("EN0RH", [e["r"] >> 8 for e in ens]),
                         ("EN0GLO", [e["frame"][0] for e in ens]),
                         ("EN0PW", [e["frame"][1] for e in ens]),
                         ("EN0PG", [e["frame"][2] for e in ens])):
            tab(nm, vals or [0])
        tab("TENFR", [round(k * 25.6) for k in range(10)])   # tenths' fractions (en_grav)
        tab("NOISE", noise_table())                           # en_grav's x.4 points
        tab("NOISE3", noise_table3())                         #   (steps of 0.3)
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
        eb.append((0, 15, 0, 15))             # 6: an enemy not ported (16 x 16 from x, y)
        for n in ["sCavemanLeft", "sCavemanRunLeft", "sCavemanStunL", "sCavemanBounceL",
                  "sCavemanFallL", "sCavemanDieLL", "sCavemanDieLR", "sCavemanDeadL",
                  "sCavemanHeldL", "sCavemanDHeldL"]:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            eb.append((l - ox, r - ox, tp - oy, b - oy))   # 7-16: the caveman's
        for n in ["sGiantSpiderHang", "sGiantSpiderFlip", "sGiantSpider", "sGiantSpiderJump",
                  "sGiantSpiderCrawl", "sGiantSpiderSquirt"]:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            eb.append((l - ox, r - ox, tp - oy, b - oy))   # 17-22: the giant spider's
        (ox, oy), (l, r, b, tp) = sinfo["sScarab"]["origin"], sinfo["sScarab"]["bbox_lrbt"]
        eb.append((l - ox, r - ox, tp - oy, b - oy))       # 23: the scarab's
        for n, _ in area.SHOP_SPRITES:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            eb.append((l - ox, r - ox, tp - oy, b - oy))   # 24-34: the shopkeeper's
        assert len(eb) == 35, len(eb)
        for n in ["sSkeletonLeft", "sSkeletonWalkLeft"]:
            (ox, oy), (l, r, b, tp) = sinfo[n]["origin"], sinfo[n]["bbox_lrbt"]
            eb.append((l - ox, r - ox, tp - oy, b - oy))   # 35, 36: the skeleton's
        assert all(0 <= c < 128 for v in eb for c in v), eb    # exe_bx, ecl_box add them unsigned
        tab("EBX0", [v[0] & 0xFF for v in eb])
        tab("EBX1", [v[1] & 0xFF for v in eb])
        tab("EBY0", [v[2] & 0xFF for v in eb])
        tab("EBY1", [v[3] & 0xFF for v in eb])
        pf = [S.placed[k] for k in S.player_keys]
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
    # the profiling marks (;@PROF): --prof only; SPL_PROFBANKED=1 keeps the fixed bank's
    # out (they no longer fit there: about 185 bytes against its free room)
    if not prof or os.environ.get("SPL_PROFBANKED"):
        src = [ln for ln in src if ";@PROF" not in ln]
    # the verify build's code (;@VERIFY) and --measure's HUD (;@MEASURE): only in those
    # builds (O10 in docs/PLAN.md)
    if not verify:
        src = [ln for ln in src if ";@VERIFY" not in ln]
    if not (measure or not game):
        src = [ln for ln in src if ";@MEASURE" not in ln]

    # the game's tables: a RAM image (the CPU's bank RAM at $5000), kept in bank 0 and
    # copied at reset; the fixed bank keeps code (and its few hand-written tables)
    TABRAM = 0x5000
    ram_eq = []
    if game:
        tabs, cur = {}, None
        for t in L:
            if t == "RUNPTRS:":
                tabs["RUNLO"] = bytearray(H)
                tabs["RUNHI"] = bytearray(H)
                cur = None
            elif t.endswith(":"):
                cur = t[:-1]
                tabs[cur] = bytearray()
            else:
                tabs[cur] += bytes(int(v.strip()[1:], 16)
                                   for v in t.split(".byte", 1)[1].split(","))
        # the level's block (levelbuild: what the builder writes), then the constants;
        # this build's own copies of the level's tables must be the block's
        img = bytearray(levelbuild.block(LV, (px0, py0)))
        offs, lvl_len = levelbuild.layout()
        size = dict(levelbuild.LEVEL_LAYOUT)
        for name in size:
            if name in tabs and name not in ("RUNLO", "RUNHI"):
                v = tabs[name]
                assert v == img[offs[name]:offs[name] + len(v)], f"{name} differs"
                assert not any(img[offs[name] + len(v):offs[name] + size[name]]), name
            tabs.pop(name, None)
        assert TABRAM == levelbuild.TABRAM
        for name, v in tabs.items():          # the constants after it
            offs[name] = len(img)
            img += v
        # (their last 8 bytes are kept for variables that outlive a level: SHTOG $5FFF)
        assert len(img) <= 0x1000 - 8, f"the RAM tables are {len(img)} bytes"
        assert W * H <= 0xB00, "the logic map reaches the slots at $4B00"
        tab_src = 0x8000 + len(bank0)
        if game:                              # O13: the constants only, packed (lz) in
            import pack                       #   bank 6 (the builder writes the level's block)
            OB_TPK = pack.pack_lz(bytes(img[lvl_len:]))
            assert lvl_len <= 0xA00
            OB_SPK = pack.pack_lz(bytes(A.sprites.ram))   # R1: the RAM sprite block, packed
            OB_LBK = pack.pack_lz(bytes(img[:lvl_len])) if fixed else b""   # a test cart's level
            # bank 6's data, down from its top: the sprite block, the title's page, the
            # constants, the level-complete room's icons (R4)
            import json
            import icons320 as _ic                      # (the transition's icons: G3-9c)
            IKT = _ic.tables(
                ROOT / "build" / "gmk" / "sprites",
                json.load(open(ROOT / "build" / "gmk" / "index.json"))["sprite_info"], NTSC)
            OB_IKK = pack.pack_lz(bytes(IKT[5]))
            # the level-complete room's tables, after its icons in RAM (R5: bank 5, RM5)
            ikw, ikh, ikx, iky, iko, ikb = IKT
            _, rl, rd, rf, rat, rh = ROOM
            RMEQ, rmb = [f"RMTAB      = ${0x6800 + len(ikb):04X}"], bytearray()
            for nm, v in (("IKW", ikw), ("IKH", ikh), ("IKX", ikx), ("IKY", iky),
                          ("IKOL", [o & 0xFF for o in iko]), ("IKOH", [o >> 8 for o in iko]),
                          ("TNLSI", rl), ("TNDLLI", rd), ("TNFLO", [c for c, pg in rf]),
                          ("TNFHI", [pg for c, pg in rf]), ("TNHB", list(rh) + [0] * 64)):
                RMEQ.append(f"{nm} = ${0x6800 + len(ikb) + len(rmb):04X}")
                rmb += bytes(x & 0xFF for x in v)
            tms, TME = roomart.talk(0x6800 + len(ikb) + len(rmb))   # (the tunnel man's: G7)
            rmb += tms
            RMEQ += [f"{n} = ${v:04X}" for n, v in TME.items()]
            assert 0x6800 + len(ikb) + len(rmb) <= 0x7400   # (the level's, over by then)
            OB_RMK = pack.pack_lz(bytes(rmb))
            # the ghost's frames, in RAM in play (R5): 15 at $65B8, the others at $7200
            GHR = [0x65B8 + 72 * i if i < 15 else 0x7200 + 72 * (i - 15)
                   for i in range(len(A.sprites.gh_data))]
            assert GHR[14] + 72 <= 0x69F0 and GHR[-1] + 72 <= 0x7320 and len(GHR) > 15   # (the ropes' tables after each)
            assert W * H <= 0x5B8, "the generator's grid reaches the ghost's frames"
            gha = pack.pack_lz(b"".join(bytes(d) for d in A.sprites.gh_data[:15]))
            OB_GHK = gha + pack.pack_lz(b"".join(bytes(d) for d in A.sprites.gh_data[15:]))
            assert len(gha) & 0xFF, "sh_ghost: the second block at a page's start"
            assert len(OB_GHK) <= 0x600
            eq += [f"GHR0       = ${GHR[0]:04X}", f"GHR1       = ${GHR[15]:04X}",
                   f"RM5PG      = ${(len(OB_RMK) + 255) // 256:02X}", RMEQ[0]]
            OB_D6, top6 = [], 0xC000
            for nm, dt, pg in (("SPR6", OB_SPK, "SPRPG"), ("TTL6", OB_TTL, None),
                               ("TAB6", OB_TPK, "TABPKPG"), ("IK6", OB_IKK, "IKNPG"),
                               ("GH6", OB_GHK, "GH6PG")):
                top6 -= len(dt)
                OB_D6.append((top6, dt))
                eq.append(f"{nm:10s} = ${top6:04X}")
                if pg:
                    eq.append(f"{pg:10s} = ${(len(dt) + 255) // 256:02X}")
                    assert len(dt) <= 0x800, f"{nm}: {len(dt)} bytes, 8 pages at most"
            OB_TAB6 = top6
            eq += ["CHRPG      = $00", "LBSRC      = $8000", "LBPG       = $00"] if not fixed else []
            if fixed:                         # a test cart's characters and level block, packed
                chk = pack.pack_lz(bytes(bank0[:0x1000]))       # in the image's first 16 pages
                assert len(chk) <= 0x800 and len(OB_LBK) <= 0x800, (len(chk), len(OB_LBK))
                lmk = pack.pack_lz(bytes(bank0[0x1600:0x1C00]))   # the logic map, packed too
                mpk = pack.pack_lz(bytes(bank0[0x1000:0x1600]))   # and the characters' map
                assert len(mpk) <= 0x800
                ball_top = 0x9C00             # (src/ball.asm's code below the play state)
                front = bytes(BALLJ) + chk + OB_LBK + OB_RMK + mpk + lmk
                ball_low = 0x8000 + len(front)
                assert ball_low <= ball_top
                bank0[:0x1C00] = front.ljust(0x1C00, b"\xFF")
                eq += [f"MAPSRC     = ${ball_low - len(lmk) - len(mpk):04X}",
                       f"MAPPG      = ${(len(mpk) + 255) // 256:02X}",
                       f"LMSRC      = ${ball_low - len(lmk):04X}",
                       f"LMPG       = ${(len(lmk) + 255) // 256:02X}"]
                eq += [f"CHRPG      = ${(len(chk) + 255) // 256:02X}",
                       f"LBSRC      = ${0x8000 + BALLJ + len(chk):04X}",
                       f"LBPG       = ${(len(OB_LBK) + 255) // 256:02X}",
                       f"RM5        = ${0x8000 + BALLJ + len(chk) + len(OB_LBK):04X}"]
            else:                             # (the generator's bank: at its top)
                eq.append(f"RM5        = ${0xC000 - len(OB_RMK):04X}")
                ball_top = 0xC000 - len(OB_RMK)
            eq.append(f"TABDST     = ${TABRAM + lvl_len:04X}")
            print(f"bank 6's data: the sprite block {len(OB_SPK)} of {len(A.sprites.ram)}, the "
                  f"level block {len(OB_LBK)} of {lvl_len if fixed else 0}")
            print(f"the RAM tables' constants packed: {len(img) - lvl_len} -> {len(OB_TPK)} "
                  f"bytes (lz, bank 6 at ${OB_TAB6:04X})")
        else:
            bank0 += img
        assert len(bank0) <= BANK
        assert TABRAM + len(img) <= 0x5FC9, (    # (the records, NWB .. WBLS, HUEQ, player.asm's CANTJ, then the dark levels')
            f"the RAM tables run to ${TABRAM + len(img):04X}, over the records at $5FC9")
        ram_eq = [f"{n:10s} = ${TABRAM + o:04X}" for n, o in offs.items()] + [
            f"TABSRC     = ${tab_src:04X}", f"TABPG      = ${(len(img) + 255) // 256:02X}",
            f"TABRAM     = ${TABRAM:04X}", f"LVLEN      = ${lvl_len:04X}"]
        print(f"tables in RAM: {len(img)} bytes at ${TABRAM:04X} (the level's block "
              f"{lvl_len}, the constants {len(img) - lvl_len}; from bank 0 at ${tab_src:04X})")

    if lvgen:
        import gencmp
        gen, gsym = gencmp.assemble_gen()
        geq = gencmp.equates(ROOT / "src" / "gen.asm")
        lbc, lsym = levelbuild.assemble_builder(A, geq)
        assert lsym["LVLEN"] == lvl_len and lsym["RUNS"] == TABRAM + offs["RUNS"]
        eq += [ln for ln in geq if ln.split("=")[0].strip() in
               ("XS0", "XS1", "XS2", "XS3", "GLEVEL", "GNODARK")]
        gs = genseed or 0
        eq += [f"GSEED{k}     = ${(gs >> (8 * k)) & 0xFF:02X}" for k in range(4)]
        print(f"bank 5 (the generator) {len(gen)} bytes; bank 6 (the builder) {len(lbc)} bytes")
    else:
        eq += [f"GSEED{k}     = $00" for k in range(4)] + [
            "XS0        = $7E40", "XS1        = $7E41", "XS2        = $7E42",
            "XS3        = $7E43", "GLEVEL     = $7E44", "GNODARK    = $7E45"]

    def assemble(runlo, runhi):
        lines = []
        for ln in src:
            if ln.strip() == ";@EQUATES":
                lines += eq
            elif ln.strip() == ";@TABLES" and game:
                lines += ram_eq + whrom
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

    # ---- the area's second code bank (4, at $9000, after the RAM sprite block's image):
    # the fixed bank's symbols, its own tables; it may not redefine a fixed name ----
    area2 = b""
    if game:
        m2src = (mines_equates(A) + (ROOT / "src" / "mines2.asm").read_text().splitlines()
                 + mines2_tables(A, R))
        if not prof:
            m2src = [ln for ln in m2src if ";@PROF" not in ln]
        am2 = asm.Assembler()
        am2.sym.update(a.sym)
        area2 = bytes(am2.assemble(m2src))
        shadow = [n for n, v in a.sym.items() if am2.sym.get(n) != v]
        assert not shadow, f"mines2.asm redefines fixed-bank names: {shadow[:8]}"
        assert len(area2) <= BANK, f"the Mines' second bank is {len(area2)} bytes"
        assert area2[0] == area2[3] == 0x4C

    # ---- the area bank (1, the Mines; the game only): assembled at $8000 with the fixed
    # bank's symbols. It may not redefine any of them (a label of its own named like a
    # fixed-bank routine would quietly take its calls). ----
    area = b""
    if game:
        msrc = [ln for ln in (ROOT / "src" / "mines.asm").read_text().splitlines()
                if prof or ";@PROF" not in ln]
        msrc = mines_equates(A) + msrc + mines_tables(A, R)
        am = asm.Assembler()
        am.sym.update(a.sym)
        area = bytes(am.assemble(msrc))
        shadow = [n for n, v in a.sym.items() if am.sym.get(n) != v]
        assert not shadow, f"mines.asm redefines fixed-bank names: {shadow[:8]}"
        assert len(area) <= BANK, f"the Mines' bank is {len(area)} bytes"
        assert a.sym["AREA_STEP"] == 0x8000 and area[0] == area[3] == area[6] == 0x4C
    # MARIA draws from her fixed half, her RAM and the window blocks ($80, $A0), and an
    # object straddling zones can read up to 15 pages below a block: her bytes in the
    # window must be the same in every bank, so switching banks mid-frame changes nothing
    # she reads; the gaps' headers ($9000-$9FFF) and the holes read zeros ($B000-$BFFF is a
    # hole too in every zone of play: the transition room's art is there); block $80 only
    # in columns 0-213 (a straddle below it reads MARIA RAM, zero only there)
    for k in range(1, 7):
        assert maria[k * BANK:(k + 1) * BANK] == maria[0:BANK], f"MARIA's bank {k} differs"
    import area as _arh                       # (page $90: the HUD's small icons)
    hsc = 4 * len(_arh.hud_small_art()[0])
    assert not any(any(maria[pg * 256 + hsc:pg * 256 + 256]) for pg in range(0x10, 0x20)) and (game or not any(maria[0x3000:BANK])) \
        and not any(any(maria[pg * 256 + 214:pg * 256 + 256]) for pg in range(16)), \
        "the window has bytes outside blocks $80 (columns 0-213) and $A0"

    # ---- the shell (bank 2; the game only): assembled at $8000 with the fixed bank's
    # symbols, none redefined ----
    shell = b""
    if game:
        sa = asm.Assembler()
        sa.sym.update(a.sym)
        import pack                           # (the area's sprite image: raw in bank 6, O13)
        assert len(A.sprites.ram) == 4096
        # the items' tables (src/items.asm): by kind (0 rock, 1 skull, 2 jar, 3 bomb, 4
        # arrow): origin, sprite box from x, y, slot type, held y, header; the GO codes
        import levelbuild as _lb
        sinfo2 = R.idx["sprite_info"]
        # (sprite, slot type, held y, ducking, heavy, flags: bit 0 its own step (the jar's,
        # the skull's: sunk into the floor), bit 1 its place in a solid moves it; object)
        ik = [("sRock", 24, 2, 4, 0, 2, "oRock"), ("sSkull", 25, 0, 4, 0, 1, "oSkull"),
              ("sJar", 26, 0, 4, 0, 3, "oJar"), ("sBombArmed", 16, 2, 4, 0, 0, None),
              ("sArrowRight", 19, 2, 4, 0, 0, None), ("sCrate", 27, -4, -2, 1, 2, "oCrate"),
              ("sChest", 28, -4, -2, 1, 2, "oChest"),
              ("sLockedChest", 29, -4, -2, 1, 2, "oLockedChest"),
              ("sKeyRight", 30, 2, 4, 0, 2, "oKey"), ("sBombBag", 31, 2, 4, 0, 2, "oBombBag"),
              ("sRopePile", 32, 2, 4, 0, 2, "oRopePile"), ("sBombBox", 33, -4, -2, 1, 2, "oBombBox"),
              # (the damsel: flags bit 2, always a slot from the level's start, src/damsel.asm)
              ("sDamselLeft", 34, 0, 2, 1, 4, "oDamsel"),
              # (the shotgun: a shopkeeper's dropped; the shops' still ones are later)
              ("sShotgunRight", 37, 2, 4, 0, 2, None)]
        # flags: bit 3 a weapon (scrUseItem's branches), bit 4 not re-made at the exit
        # (scrHoldItem's list lacks it): G1 (tools/g1kinds.py)
        import g1kinds
        fl_extra = {3: 16, 9: 16, 10: 16, 11: 16, 13: 8}       # the bomb, bag, pile, box; the gun
        ik = [(s, t, a, b, c, f | fl_extra.get(k, 0), o) for k, (s, t, a, b, c, f, o) in enumerate(ik)]
        for o, t, l_, ts, oyy, w, eqf in g1kinds.KINDS[g1kinds.NEW_FIRST:]:
            hv_ = int(o in ("oJetpack", "oDice", "oFlareCrate", "oBall"))               # (oItem: heavy held lower)
            spr = g1kinds.sprite_of(o)
            hy_, hd_ = (-4, -2) if hv_ else (2, 4)
            if o == "oDice":                  # (oDice's own step: y - 2, ducking y; G2-5)
                hy_, hd_ = -2, 0
            if o in ("oGoldIdol", "oLampItem", "oLampRedItem"):   # (oItem's heavy "Gold Idol",
                #                               "Lamp": y, ducking y + 2)
                hv_, hy_, hd_ = 1, 0, 2
            ik.append((spr, t, hy_, hd_, hv_, 8 if w else 0 if o in ("oFlare", "oMattockHead") else 16,
                       o if o in A.sprites.thing_key else
                       {"oLampItem": "oLamp", "oLampRedItem": "oLampRed"}.get(o)))   # (the same art)
        assert len(ik) == 40 and ik[39][0] == "sBall" and ik[35][0] == "sFlare"
        f0_, f1_ = (A.sprites.header(("sFlare", k)) for k in (0, 1))
        assert f1_ == (f0_[0] + 1, f0_[1], f0_[2]), (f0_, f1_)     # (en_draw's end_glo)
        rows = []
        for spr, ty, hy, hd, hv, fl, obj in ik:
            (ox, oy), (l, r, b, t) = sinfo2[spr]["origin"], sinfo2[spr]["bbox_lrbt"]
            h = (A.sprites.header(A.sprites.thing_key[obj]) if obj else
                 A.sprites.header((spr, 0)) if (spr, 0) in A.sprites.placed else (0, 0, 0))
            rows.append((ox, oy, l - ox, r - ox, t - oy, b - oy, ty, hy, hd, hv, fl,
                         h[0], h[1], h[2]))
        for k, nm in enumerate(("IKOX", "IKOY", "IKX0", "IKX1", "IKY0", "IKY1", "IKT", "IKHY",
                                "IKHD", "IKHV", "IKFL", "IKGLO", "IKPW", "IKPG")):
            stab(nm, [v[k] for v in rows])
        # the level's things each kind is (none: $FF; a thing with var 1 is a shop's goods,
        # for sale while the shop deals: src/items.asm im_conv)
        # (by thing code: IGOK = its kind + 1, 0 none; where two kinds share a code the
        # higher wins, as the search from IKN-1 down did; O7 in docs/PLAN.md)
        igo = ([_lb.THING_CODE[n] for n in ("oRock", "oSkull", "oJar")] + [255, 255]
               + [_lb.THING_CODE[n] for n in ("oCrate", "oChest", "oLockedChest", "oKey")]
               + [_lb.THING_CODE[n] for n in ("oBombBag", "oRopePile", "oBombBox")]
               + [_lb.THING_CODE["oDamsel"], _lb.THING_CODE["oShotgun"]]
               + [_lb.THING_CODE.get(k[0], 255) for k in g1kinds.KINDS[g1kinds.NEW_FIRST:]])
        # a slot type's kind (16-63; $FF none): im_kind, im_sload
        tyk = [255] * 49
        for k, row_ in enumerate(ik):
            tyk[row_[1] - 16] = k
        stab("TYK", tyk)
        igok = [0] * len(_lb.THINGS)
        for k, c in enumerate(igo):
            if c != 255:
                igok[c] = k + 1
        stab("IGOK", igok)
        # the kissing parlour's frames (shop_art): KZN a page from column KZC0
        import area as _arm
        S6 = A.sprites
        SH.append(f"KZC0 = {S6.kz_c0}")
        SH.append(f"KZN = {_arm.KZ_END - S6.kz_c0}")
        stab("KZART", [b for row in S6.kz_rows for b in row])
        # the level's own art (A1: lv_art), column by column, packed
        lcv, lgs = S6.lv_bases()
        SH.append(f"LVA_CV = {lcv}")
        SH.append(f"LVA_GS = {lgs}")
        for nm, kd in (("LVA_B", "boulder"), ("LVA_S", "skel")):
            SH.append(f"{nm}N = {len(S6.lv_cols[kd])}")
            SH.append(f"{nm}C = {_arm.LV_AT[kd]}")
            stab(nm, pack.pack_lz(b"".join(S6.lv_cols[kd])))
        # held items' looks by facing (im_hold; each object's step while held): the
        #   kinds (GNK), then each one's left header and right header (GNHB, 6 bytes)
        gnl = [("oKey", "sKeyLeft", "sKeyRight"), ("oShotgun", "sShotgunLeft", "sShotgunRight"),
               ("oMattock", "sMattockLeft", "sMattockRight"),
               ("oWebCannon", "sWebCannonL", "sWebCannonR"),
               ("oPistol", "sPistolLeft", "sPistolRight"),
               ("oMachete", "sMacheteLeft", "sMacheteRight"), ("oBow", "sBowLeft", "sBowRight")]
        _kn = [k[0] for k in g1kinds.KINDS]
        stab("GNK", [_kn.index(o) for o, _l, _r in gnl])
        stab("GNHB", sum((list(A.sprites.header((_l, 0))) + list(A.sprites.header((_r, 0)))
                          for _o, _l, _r in gnl), []))
        SH.append(f"GNKN       = {len(gnl) - 1}")
        SH.append(f"IGOKN      = {len(_lb.THINGS)}")
        SH.append(f"KI_BOW     = {_kn.index('oBow')}")
        oh = A.sprites.header(("sChestOpen", 0))             # an open chest's look
        stab("CHOPEN", list(oh))
        # a crate's roll (oPlayer1 line 885): rand(1,N) == 1 in turn: s <= 65535 // N
        crn = [500, 200, 100, 100, 100, 90, 90, 80, 80, 80, 60, 60, 60, 60, 40, 40, 20, 10, 2]
        stab("CRTL", [(65535 // n) & 0xFF for n in crn])
        stab("CRTH", [(65535 // n) >> 8 for n in crn])
        # the dice house's new prize (scrGenerateItem's high-end set: G2-9, im_prize):
        # rand(1,N) == 1 in turn, else a bomb box
        hin = [40, 25, 20, 10, 10, 8, 8, 8, 8, 8, 8, 8]
        stab("HIL", [(65535 // n) & 0xFF for n in hin])
        stab("HIH", [(65535 // n) >> 8 for n in hin])
        import g1kinds as _g1k
        stab("HIK", [_g1k.BY_OBJECT[o] for o in (
            "oJetpack", "oCapePickup", "oShotgun", "oGloves", "oTeleporter", "oMattock",
            "oPaste", "oSpringShoes", "oSpikeShoes", "oCompass", "oPistol", "oMachete")])
        assert _g1k.BY_OBJECT["oBombBox"] == 11
        import g1kinds                        # each roll's kind (oPlayer1 lines 889-907)
        stab("CRTK", [g1kinds.BY_OBJECT[o] for o in (
            "oJetpack", "oCapePickup", "oShotgun", "oMattock", "oTeleporter", "oGloves",
            "oSpectacles", "oWebCannon", "oPistol", "oMitt", "oPaste", "oSpringShoes",
            "oSpikeShoes", "oMachete", "oBombBox", "oBow", "oCompass", "oParaPickup",
            "oRopePile")])
        shell = bytes(sa.assemble(mines_equates(A)
                                  + (ROOT / "src" / "shell.asm").read_text().splitlines()
                                  + (ROOT / "src" / "things.asm").read_text().splitlines()
                                  + (ROOT / "src" / "items.asm").read_text().splitlines()
                                  + (ROOT / "src" / "sound.asm").read_text().splitlines()
                                  + (ROOT / "src" / "music.asm").read_text().splitlines()
                                  + (ROOT / "src" / "sfx.asm").read_text().splitlines()
                                  + (ROOT / "src" / "drums.asm").read_text().splitlines()
                                  + pack.UNPACKER["lz"].splitlines() + SH))
        shadow = [n for n, v in a.sym.items() if sa.sym.get(n) != v]
        assert not shadow, f"shell.asm redefines fixed-bank names: {shadow[:8]}"
        assert len(shell) <= BANK and shell[0] == 0x4C
    # ---- the damsel and the shopkeeper (bank 3 from $8000; a test cart's preloaded level is in bank 5):
    # the fixed bank's symbols, none redefined; her looks by sprite and frame, each facing
    # (area.DAMSEL_KEYS' order), and "HELP!"'s ----
    dmc = b""
    if game:
        import area as _ar
        S_ = A.sprites
        nf = [c for _, c in _ar.DAMSEL_SPRITES]
        hdr = [S_.header(k) for k, _ in _ar.DAMSEL_KEYS]
        hl = S_.header(("sYellHelp", 0))
        DQ = [f"DMNL       = {sum(nf)}", f"SKNL       = {len(_ar.SHOP_FRAMES)}"]
        DT = []

        def dtab(name, vals):
            DT.append(f"{name}:")
            for i in range(0, len(vals), 16):
                DT.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))
        nfk = nf + [10]                     # (DS_KISS: her kiss, its look bank 4's)
        dtab("DMNF", nfk)
        # sk_got (scrStealItem) by type 31-55: the action, the message, the flag's mask
        import g1kinds
        mnum = {m[0]: k for k, m in enumerate(MESSAGES)}
        act, msg, fm = [], [], []
        by_type = {k[1]: k for k in g1kinds.KINDS}
        got = {"oBombBag": "GOTBAG", "oRopePile": "GOTPILE", "oBombBox": "GOTBOX",
               "oShotgun": "GOTGUN"}
        got.update({o: n for n, o, a, b in [('GOTMAT', 'oMattock', 'YOU GOT A MATTOCK!', 'IT SEEMS A BIT RUSTY.'), ('GOTJET', 'oJetpack', 'YOU GOT A JETPACK!', ''), ('GOTCAPE', 'oCapePickup', 'YOU GOT A CAPE!', ''), ('GOTTELE', 'oTeleporter', 'YOU GOT A TELEPORTER!', ''), ('GOTGLOVE', 'oGloves', 'YOU GOT CLIMBING GLOVES!', ''), ('GOTSPECS', 'oSpectacles', 'YOU GOT SPECTACLES!', 'YOUR EYESIGHT SEEMS IMPROVED...'), ('GOTWEB', 'oWebCannon', 'YOU GOT A WEB CANNON!', ''), ('GOTPISTOL', 'oPistol', 'YOU GOT A PISTOL!', ''), ('GOTMITT', 'oMitt', "YOU GOT A PITCHER'S MITT!", ''), ('GOTPASTE', 'oPaste', 'YOU GOT STICKY BOMBS!', ''), ('GOTSPRING', 'oSpringShoes', 'YOU GOT SPRING SHOES!', 'YOU FEEL BOUNCY.'), ('GOTSPIKE', 'oSpikeShoes', 'YOU GOT SPIKE SHOES!', ''), ('GOTMACH', 'oMachete', 'YOU GOT A MACHETE!', ''), ('GOTBOW', 'oBow', 'YOU GOT THE BOW AND ARROWS!', ''), ('GOTCOMP', 'oCompass', 'YOU GOT A COMPASS!', ''), ('GOTPARA', 'oParaPickup', 'YOU GOT A PARACHUTE!', 'IT WILL DEPLOY AUTOMATICALLY.'), ('GOTEYE', 'oUdjatEye', 'YOU GOT THE UDJAT EYE!', 'YOU FEEL AWAKENED.')]})
        for t in range(31, 56):
            k = by_type.get(t)
            o = k[0] if k else None
            eqf = k[6] if k else None
            if o in (None, "oDamsel", "oKapala"):
                ac = 0
            elif o == "oBombBag":
                ac = 1
            elif o == "oRopePile":
                ac = 2
            elif o == "oBombBox":
                ac = 3
            elif k[5]:
                ac = 4
            elif o == "oCapePickup":
                ac = 7
            elif o == "oJetpack":
                ac = 8
            else:
                ac = 5 + g1kinds.EQUIP[eqf][0]
            act.append(ac)
            msg.append(mnum[got[o]] if ac else 0)
            fm.append(1 << g1kinds.EQUIP[eqf][1] if eqf else 0)
        dtab("SKACT", act)
        bh = [A.sprites.header(k) for k, _ in _ar.BOW_KEYS]     # the bow drawn, its arrow
        assert len({(h[1], h[2]) for h in bh}) == 1, bh
        dtab("BWGLO", [h[0] for h in bh])
        ah = [A.sprites.header(("sArrowRot", k)) for k in (4, 0)]
        dtab("BWAR", [h[0] for h in ah])
        DQ += [f"BWPW = ${bh[0][1] & 0xFF:02X}", f"BWPG = ${bh[0][2] & 0xFF:02X}",
               f"BWAPW = ${ah[0][1] & 0xFF:02X}", f"BWAPG = ${ah[0][2] & 0xFF:02X}"]
        # the goods (G1-9): SKGN by type 31-55 (the goods number, $FF none); each goods' base
        # (BCD; its low byte always $00) and its tenth (the rise per level past 2), BCD
        gnum = {o: k for k, (o, c, a, b) in enumerate(GOODS)}
        sgn = []
        for t in range(31, 56):
            k = by_type.get(t)
            sgn.append(gnum.get(k[0], 0xFF) if k else 0xFF)
        assert sorted(v for v in sgn if v != 0xFF) == list(range(len(GOODS))), sgn

        def bcd(v):
            return int(str(v), 16)
        for o, c, _n1, _n3 in GOODS:          # (not `a`: the fixed bank's assembler)
            assert c % 100 == 0 and c < 100000 and c // 10 < 10000, (o, c)
        dtab("SKGN", sgn)
        dtab("SKCB1", [bcd(c // 100 % 100) for o, c, a, b in GOODS])
        dtab("SKCB2", [bcd(c // 10000) for o, c, a, b in GOODS])
        dtab("SKCI0", [bcd(c // 10 % 100) for o, c, a, b in GOODS])
        dtab("SKCI1", [bcd(c // 1000 % 100) for o, c, a, b in GOODS])
        dtab("SKMSG", msg)
        dtab("SKFM", fm)
        dtab("DMNF10", [10 * c for c in nfk])
        dtab("DMBASE", [sum(nf[:k]) for k in range(len(nf))])
        # GLO by frame; PW and PG by (sprite, facing): every frame of a sprite and facing
        # shares them (O6 in docs/PLAN.md; if the art ever makes them differ, the build
        # stops here: go back to DMPW/DMPG by frame)
        dtab("DMGLO", [h[0] for h in hdr])
        DQ.append(f"DMNS       = {len(nf)}")
        spw, spg = [], []
        for fc in range(2):
            for si in range(len(nf)):
                ix = [fc * sum(nf) + sum(nf[:si]) + j for j in range(nf[si])]
                assert len({hdr[i][1] for i in ix}) == 1 and len({hdr[i][2] for i in ix}) == 1, \
                    f"the damsel's sprite {si} facing {fc}: PW/PG differ by frame"
                spw.append(hdr[ix[0]][1])
                spg.append(hdr[ix[0]][2])
        dtab("DMSPW", spw)
        dtab("DMSPG", spg)
        for k, nm in enumerate(("HLGLO", "HLPW", "HLPG")):
            dtab(nm, [hl[k]])
        # the shopkeeper's (src/shopkeeper.asm): frames by sprite, the first of each,
        # and every frame as drawn, facing left then right
        sn = [len(fm) for _, fm in _ar.SHOP_SPRITES]
        dtab("SKNF", sn)
        dtab("SKFB", [sum(sn[:k]) for k in range(len(sn))])
        shd = ([S_.header(k) for k in _ar.SHOP_FRAMES]
               + [S_.header((n, f, "R")) for n, f in _ar.SHOP_FRAMES])
        dtab("SKGLO", [h[0] for h in shd])            # (PW, PG by sprite and facing, as hers)
        DQ.append(f"SKNS       = {len(sn)}")
        spw, spg = [], []
        for fc in range(2):
            for si in range(len(sn)):
                ix = [fc * len(_ar.SHOP_FRAMES) + sum(sn[:si]) + j for j in range(sn[si])]
                assert len({shd[i][1] for i in ix}) == 1 and len({shd[i][2] for i in ix}) == 1, \
                    f"the shopkeeper's sprite {si} facing {fc}: PW/PG differ by frame"
                spw.append(shd[ix[0]][1])
                spg.append(shd[ix[0]][2])
        dtab("SKSPW", spw)
        dtab("SKSPG", spg)
        # his bullet's look; his gun's, facing left then right (the right one is the
        # still shotgun's frame)
        dtab("BLH", list(S_.header(("sBullet", 0))))
        dtab("GNH", list(S_.header(("sShotgunLeft", 0))) + list(S_.header(("sShotgunRight", 0))))
        # FOLLOW's speed at a whole distance d = 12 .. 31, after the friction, as the
        # original's doubles make it (d * 1.5 / 16 - 0.1): the 8.8 value nearest it whose
        # fraction RINV turns into the same round(1 / frac) (GM8's round: to even)
        from fractions import Fraction as _F
        import math as _m

        def _simplest(f):
            lo, hi = _F(2 * f - 1, 512), _F(2 * f + 1, 512)
            for dd in (10, 100, 1000):
                k = -(-lo.numerator * dd // lo.denominator)
                if _F(k, dd) < hi:
                    return _F(k, dd)
            return _F(f, 256)
        _rinv = [0] + [(lambda r: 0 if r >= 256 else r)(round(1 / float(_simplest(f))))
                       for f in range(1, 256)]
        fv = []
        for d in range(12, 32):
            v = d * 1.5 / 16 - 0.1
            w = _m.floor(v)
            fr = v - w
            n = round(1 / fr) if fr else 0
            n = 0 if n >= 256 else n
            cands = [b for b in range(1, 256) if _rinv[b] == n] or [round(fr * 256)]
            b = min(cands, key=lambda b: abs(b / 256 - fr))
            fv.append(w * 256 + b)
        dtab("SKFVL", [v & 0xFF for v in fv])
        dtab("SKFVH", [v >> 8 for v in fv])
        # the shop block (O9): the messages, msh_sign's grid rows (bank 4 keeps its own
        # copy), the kissing parlour's frames for MARIA's $40 block, page by page from
        # column KZC0 (KZN a page), her kiss's looks (left then right; the heart's frames
        # are the particles', DZ_HEART)
        DT += message_tables()
        dtab("MGRL", [(0x6000 + levelbuild.GW * y) & 0xFF for y in range(levelbuild.H)])
        dtab("MGRH", [(0x6000 + levelbuild.GW * y) >> 8 for y in range(levelbuild.H)])
        kh = [S_.header(k) for k in _ar.KISS_KEYS]
        dtab("KZGLO", [v[0] for v in kh])
        dtab("KZPW", [v[1] for v in kh])
        dtab("KZPG", [v[2] for v in kh])
        DT.append(f"DCC0 = {S_.dc_c0}")          # (the dice house's frames: area.DICE_KEYS)
        # the goods' sparkle (G4-6): a run's palette and
        # width by its count, the page
        DT.append(f"SPC0 = {S_.spk_c0}")
        dtab("SPPW", [0] + [S_.header(("sparkle", n))[1] for n in range(1, 5)])
        DT.append(f"SPPG = {S_.header(('sparkle', 1))[2]}")
        cmh = [S_.header(k) for k in _ar.COMPASS_KEYS]     # (the compass's arrows: cp_draw)
        dtab("CMGLO", [v[0] for v in cmh])
        dtab("CMPW", [v[1] for v in cmh])
        DT.append(f"CMPG = {cmh[0][2]}")
        ah = S_.header(("sRedArrowDown", 0))      # (the bet's arrow: dc_draw)
        DT += [f"DCAGLO = {ah[0]}", f"DCAPW = {ah[1]}", f"DCAPG = {ah[2]}"]
        da = asm.Assembler()
        da.sym.update(a.sym)
        dmc = bytes(da.assemble(mines_equates(A) + DQ
                                + (ROOT / "src" / "damsel.asm").read_text().splitlines()
                                + (ROOT / "src" / "shopkeeper.asm").read_text().splitlines()
                                + DT))
        shadow = [n for n, v in a.sym.items() if da.sym.get(n) != v]
        assert not shadow, f"damsel.asm redefines fixed-bank names: {shadow[:8]}"
        # the common bank (src/bank0.asm, O11): bank 0 from $8000, the fixed bank's symbols,
        # its own lines filtered as the fixed bank's are (;@PROF, ;@VERIFY, ;@MEASURE)
        b0src = (ROOT / "src" / "bank0.asm").read_text().splitlines()
        if not prof or os.environ.get("SPL_PROFBANKED"):
            b0src = [ln for ln in b0src if ";@PROF" not in ln]
        if not verify:
            b0src = [ln for ln in b0src if ";@VERIFY" not in ln]
        if not (measure or not game):
            b0src = [ln for ln in b0src if ";@MEASURE" not in ln]
        # the boulder (G3: src/boulder.asm, after bank0.asm): the generator's names, its
        # frames' and the tiki hole's headers (two parts each: bl_draw, bl_hole)
        import area as _ar0
        b0t = []

        def b0tab(name, vals):
            b0t.append(f"{name}:")
            b0t.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals))
        bh0 = [A.sprites.header(k, 0) for k in _ar0.BOULDER_KEYS]
        bh1 = [A.sprites.header(k, 1) for k in _ar0.BOULDER_KEYS]
        b0tab("BLG0", [v[0] for v in bh0])
        b0tab("BLG1", [v[0] for v in bh1])
        b0tab("BLPW", [v[1] for v in bh0])
        b0tab("BLP0", [v[2] for v in bh0])
        b0tab("BLP1", [v[2] for v in bh1])
        # Kali (G3-5: src/kali.asm): the kinds it makes, the first gift's eight (n = 1-8:
        # the kind, its flag's register and bit), the messages' ids
        import g1kinds as _g1k
        bk = _g1k.BY_OBJECT
        for o in ("oKapala", "oJetpack", "oBombBox"):
            b0t.append(f"IK_{o[1:].upper()} = {bk[o]}")
        gifts = [("oCapePickup", "hasCape"), ("oGloves", "hasGloves"),
                 ("oSpectacles", "hasSpectacles"), ("oMitt", "hasMitt"),
                 ("oSpringShoes", "hasSpringShoes"), ("oSpikeShoes", "hasSpikeShoes"),
                 ("oPaste", "hasStickyBombs"), ("oCompass", "hasCompass")]
        b0tab("KGKIND", [bk[o] for o, f in gifts])
        b0tab("KGREG", [_g1k.EQUIP[f][0] for o, f in gifts])
        b0tab("KGBIT", [1 << _g1k.EQUIP[f][1] for o, f in gifts])
        assert _g1k.EQUIP["hasJetpack"][0] == 0
        b0t.append(f"KG_JETBIT = ${1 << _g1k.EQUIP['hasJetpack'][1]:02X}")
        jph = [A.sprites.header(k) for k in (("sJetpackLeft", 0),   # (the jetpack worn: G5-3)
               A.sprites.thing_key["oJetpack"], ("sJetpackBack", 0))]
        b0tab("JPGLO", [v[0] for v in jph])
        b0tab("JPPW", [v[1] for v in jph])
        b0tab("JPPG", [v[2] for v in jph])
        cph = [A.sprites.header(k) for k in _ar0.CAPE_KEYS]     # (the cape worn: G5-4)
        b0tab("CPGLO", [v[0] for v in cph])
        b0tab("CPPW", [v[1] for v in cph])
        b0tab("CPPG", [v[2] for v in cph])
        xth = [A.sprites.header(("sPExit", f)) for f in _ar0.PEXIT_AS]  # (leaving: G6-1)
        assert len({v[1:] for v in xth}) == 1, xth
        b0tab("XTGLO", [v[0] for v in xth])
        sbh = A.sprites.header(("sSpikesBlood", 0))
        b0t += [f"XT_PW = ${xth[0][1]:02X}", f"XT_PG = ${xth[0][2]:02X}", f"SB_GLO = ${sbh[0]:02X}",
                f"SB_PW = ${sbh[1]:02X}", f"SB_PG = ${sbh[2]:02X}"]
        wbh = [A.sprites.header(k) for k in _ar0.WEBBALL_KEYS]  # (the web ball: G6-3)
        assert len({v[2] for v in wbh}) == 1 and len({v[1] for v in wbh}) == 1, wbh
        b0tab("WBGLO", [v[0] for v in wbh])
        b0tab("WBPW", [(p << 5) | (wbh[0][1] & 31) for p in _ar0.WEB_SHADES])
        b0t.append(f"WB_PG = ${wbh[0][2]:02X}")
        prh = [A.sprites.header(k) for k in _ar0.PARA_KEYS]     # (the parachute: G5-5)
        b0tab("PRGLO", [v[0] for v in prh])
        b0tab("PRPW", [v[1] for v in prh])
        b0tab("PRPG", [v[2] for v in prh])
        # the whips and the machete drawn (src/equip.asm wh_draw): kinds 0-3, the back
        # swing right, left, then the slash's three pictures right, left: x and y from the
        # player's, the header
        wdh = [(off - 8, -8, A.sprites.header(k)) for k, off in
               zip(A.sprites.whip_keys, (16, -16, -16, 16))]
        #   then the mattock's hit's three right, left, and its back swing right, left
        for k, off in (("sMachR", -16), ("sMachL", 16), ("sSlashR1", 16), ("sSlashR2", 16),
                       ("sSlashR3", 16), ("sSlashL1", -16), ("sSlashL2", -16), ("sSlashL3", -16),
                       ("sMatHR0", 16), ("sMatHR1", 16), ("sMatHR2", 16), ("sMatHL0", -16),
                       ("sMatHL1", -16), ("sMatHL2", -16), ("sMatPR", -16), ("sMatPL", 16)):
            spr, _f, x0, y0, _w = _ar0.SLASH_CUT[k]
            ox, oy = R.idx["sprite_info"][spr]["origin"]
            wdh.append((off + x0 - ox, y0 - oy, A.sprites.header((k, 0))))
        b0tab("WDX", [v[0] for v in wdh])
        b0tab("WDY", [v[1] for v in wdh])
        for n, nm in enumerate(("WGLO", "WPW", "WPG")):
            b0tab(nm, [v[2][n] for v in wdh])
        krh = [A.sprites.header(k) for k, _ in _ar0.SKEL_KEYS]   # (the skeleton's: G3-7)
        b0tab("KRGLO", [v[0] for v in krh])
        b0tab("KRPW", [v[1] for v in krh])
        b0tab("KRPG", [v[2] for v in krh])
        ksh = A.sprites.header(A.sprites.thing_key["oSpiderHang"])   # (the head's spiders)
        b0t += [f"KSGLO = ${ksh[0] & 0xFF:02X}", f"KSPW = ${ksh[1] & 0xFF:02X}",
                f"KSPG = ${ksh[2] & 0xFF:02X}"]
        b0t += [ln for ln in message_tables() if ln.startswith(("M_K", "M_CHILL", "M_GO1"))]
        gs = A.sprites                                  # (the ghost, streamed: G3-8)
        for n, d in enumerate(gs.gh_data):
            assert len(d) == 72, n
        for nm, sh in (("GHFL", 0), ("GHFH", 8)):   # (its frames in RAM, by GHOST_KEYS)
            b0tab(nm, [(GHR[i] >> sh) & 0xFF for i in gs.gh_index])
        b0t += [f"GHC0 = ${gs.gh_c0:02X}", f"GHPW = ${(gs.gh_pal << 5) | 29:02X}",
                f"GHPG = ${_ar0.RAM_BLOCK:02X}"]
        ikw, ikh, ikx, iky, iko, ikb = IKT
        import icons320 as _ic
        assert a.sym["KC_BATS"] == 13 and a.sym["KC_DAMSELSKILLED"] == 20 and len(ikw) == 21
        b0t += RMEQ[1:]                           # (IKW .. TNHB, in RAM: R5)
        b0tab("TNPAL", roomart.WALL + _ic.LOOT_PAL)
        _, rl, rd, rf, rat, rh = ROOM             # (the room: G3-9d)
        b0t.append(f"TNDLLN = {len(rd)}")
        b0t += [f"{n} = ${v:04X}" for n, v in rat.items()]
        dl0, lt = rat["TNDLT"], rat["TNLT"] - 10       # (the talk's rows: src/tunnelman.asm)
        assert lt >> 8 == (lt + 65) >> 8
        b0tab("TMRD", [dl0 + 3 * k + 1 for k in range(3)])
        b0tab("TMRO", [22 * k for k in range(3)])
        b0tab("TMRL", [(lt + 22 * k) & 255 for k in range(3)])
        b0tab("TMBH", [rd[dl0 + 3 * k + 1] for k in range(2)])
        b0tab("TMBL", [rd[dl0 + 3 * k + 2] for k in range(2)])
        b0tab("TMSL", [TME[f"TMS_A{k}"] & 255 for k in (3, 4, 5)])
        b0tab("TMSH", [TME[f"TMS_A{k}"] >> 8 for k in (3, 4, 5)])
        assert len(ikb) <= 0x800                  # (unpacked to the CPU's $6800: tn_run)
        import math as _m
        kt = [(_m.cos(_m.atan(r / 256)), _m.sin(_m.atan(r / 256))) for r in range(256)]
        assert [a.sym[n] - a.sym["RMON0"] for n in SCORE_REC] == list(SCORE_REC.values())
        for nm, v in score_tables()[0].items():   # (the score screen's pages)
            b0tab(nm, v)
        b0t += score_tables()[1]
        ktc = [min(255, round(c * 256)) for c, s in kt] + [181]   # (every eighth, then the
        kts = [round(s * 256) for c, s in kt] + [181]             #   steps between: 0 or 1)
        assert all(0 <= ktc[k] - ktc[k + 1] <= 1 and 0 <= kts[k + 1] - kts[k] <= 1
                   for k in range(255))
        b0tab("KTCB", ktc[:256:8])
        b0tab("KTSB", kts[:256:8])
        b0tab("KTCM", [sum((ktc[k + j] - ktc[k + j + 1]) << j for j in range(7))
                       for k in range(0, 256, 8)])
        b0tab("KTSM", [sum((kts[k + j + 1] - kts[k + j]) << j for j in range(7))
                       for k in range(0, 256, 8)])
        if game and (ROOT / "src" / "boulder.asm").exists():
            b0src = (b0src + mines_equates(A) + (ROOT / "src" / "boulder.asm").read_text().splitlines()
                     + (ROOT / "src" / "kali.asm").read_text().splitlines()
                     + (ROOT / "src" / "skeleton.asm").read_text().splitlines()
                     + (ROOT / "src" / "ghost.asm").read_text().splitlines()
                     + (ROOT / "src" / "equip.asm").read_text().splitlines()
                     + (ROOT / "src" / "webball.asm").read_text().splitlines()
                     + (ROOT / "src" / "transition.asm").read_text().splitlines()
                     + (ROOT / "src" / "tunnelman.asm").read_text().splitlines()
                     + (ROOT / "src" / "scores.asm").read_text().splitlines()
                     + (ROOT / "src" / "save.asm").read_text().splitlines() + b0t)
        b0a = asm.Assembler()
        b0a.sym.update(a.sym)
        b0c = bytes(b0a.assemble(b0src))
        shadow = [n for n, v in a.sym.items() if b0a.sym.get(n) != v]
        assert not shadow, f"bank0.asm redefines fixed-bank names: {shadow[:8]}"
        assert len(b0c) <= BANK and b0c[0] == 0x4C
        assert len(dmc) <= BANK and dmc[0] == 0x4C
    cpu = bytearray(b"\xFF" * (8 * BANK))
    if game:                                  # the common bank's code (O11): bank 0
        cpu[0:len(b0c)] = b0c
    if game and not lvgen:                    # a test cart: its preloaded level in bank 5
        assert len(bank0) == 0x1C00, len(bank0)   #   (no generator there), image at $8000
        cpu[5 * BANK:5 * BANK + len(bank0)] = bank0
    else:
        assert not (game and bank0), "a game build's bank 0 is the common bank's code"
        cpu[0:len(bank0)] = bank0
    cpu[2 * BANK:2 * BANK + len(shell)] = shell
    if game:                                  # the area's second code bank (its sprite
        cpu[4 * BANK:4 * BANK + len(area2)] = area2   # image is packed in bank 2)
    if game and not lvgen:                    # a preloaded level's play state: bank 5
        gimg, oimg, dimg = levelbuild.runtime_image(G, LV, A)   #   at $9C00 (PSTSRC)
        st = gimg + oimg + dimg
        assert len(st) == 0x2400, len(st)
        cpu[5 * BANK + 0x1C00:6 * BANK] = st
    if lvgen:
        assert len(gen) + len(OB_RMK) <= BANK, (len(gen), len(OB_RMK))
        cpu[5 * BANK:5 * BANK + len(gen)] = gen
        cpu[6 * BANK - len(OB_RMK):6 * BANK] = OB_RMK
        ball_low = 0x8000 + len(gen)
    if game:
        # Kali's ball and chain (src/ball.asm), below the level-complete room's tables (a
        # test cart's: in its image's first 16 pages), its jumps after the first at $8000
        cg, cw, cp = A.sprites.header(("sChain", 0))
        ieq = [ln for ln in (ROOT / "src" / "items.asm").read_text().splitlines()
               if ln.split("=")[0].strip() in ("IMQXL", "IMQK")]
        bsrc = ieq + [f"KBGLO = ${cg & 0xFF:02X}", f"KBPW = ${cw & 0xFF:02X}", f"KBPG = ${cp & 0xFF:02X}"]

        # the level-complete room's: its names in bank 0, its pictures (tools/roomart.py)
        rneed = {"TMH", "TNPT", "TNPX"}
        req = [ln for f in ("transition.asm", "tunnelman.asm")
               for ln in (ROOT / "src" / f).read_text().splitlines() if ln.split("=")[0].strip() in rneed]
        assert len(req) == len(rneed), req
        rc, rw, rl5, rtp = roomart.ball_images(ROOT / "build" / "gmk")
        bsrc += req + [f"TNLBL = ${ROOM[4]['TNLBL']:04X}", f"KRC0 = {roomart.BALL_C0}", f"KRN = {sum(rw)}"]
        bdat = [f"{n}:\n    .byte " + ",".join(map(str, v)) for n, v in
                (("KRCL", rc), ("KRPW", [32 - w for w in rw]), ("KRTP", rtp))]
        bdat += ["KRLN:"] + ["    .byte " + ",".join(map(str, rl5[k:k + 16])) for k in range(0, len(rl5), 16)]
        bdat = "\n".join(bdat).split("\n")

        def ball(org):
            ba = asm.Assembler()
            ba.sym.update(a.sym)
            code = bytes(ba.assemble(bsrc + [f"    .org ${org:04X}"]
                                     + (ROOT / "src" / "ball.asm").read_text().splitlines() + bdat))
            shadow = [n for n, v in a.sym.items() if ba.sym.get(n) != v]
            assert not shadow, f"ball.asm redefines fixed-bank names: {shadow[:8]}"
            return code, ba.sym
        ball_at = ball_top - len(ball(0x8000)[0])
        bcode, bsym = ball(ball_at)
        assert ball_low <= ball_at, f"bank 5: src/ball.asm {ball_low - ball_at} bytes over"
        at5 = 5 * BANK - 0x8000
        cpu[at5 + ball_at:at5 + ball_top] = bcode
        ents = ("kb_start", "kb_step", "kb_player", "kb_pun", "kb_draw", "kb_tele", "kb_rst", "kb_rs", "ka_step")
        assert BALLJ == 3 + 3 * len(ents)
        cpu[at5 + 0x8003:at5 + 0x8000 + BALLJ] = b"".join(
            bytes((0x4C, bsym[n] & 0xFF, bsym[n] >> 8)) for n in ents)
        print(f"bank 5: src/ball.asm {len(bcode)} bytes; {ball_at - ball_low} free before it")
    if game:                                  # the builder: the loads, and cells in play
        import gencmp
        lbc, _ = levelbuild.assemble_builder(A, gencmp.equates(ROOT / "src" / "gen.asm"))
        cpu[6 * BANK:6 * BANK + len(lbc)] = lbc
        # the dark levels' code (W2: src/dark.asm) from $9DF0, with the fixed bank's names
        # and a few of the area's banks'
        assert set(A.hud.pal) <= {5, 6} or measure, A.hud.pal   # (the digits: dim in the dark)
        assert len(lbc) <= 0x1DF0, f"the builder reaches the dark levels' code: {len(lbc)}"
        dkq = [f"{n} = ${am2.sym[n]:04X}" for n in
               ("GNOFF", "GOFF", "GO_FLARECRATE", "GK_ARROWL",
                "TTC", "TTR", "GDARK")]
        dkq += [ln for ln in gencmp.equates(ROOT / "src" / "gen.asm")
                if ln.split("=")[0].strip() in ("GO_LAMP", "GO_LAMPRED")]
        dkq += [f"{n} = ${b0a.sym[n]:04X}" for n in ("GHXL", "GHXH", "GHYL", "GHYH")]
        dka = asm.Assembler()
        dka.sym.update(a.sym)
        dkc = bytes(dka.assemble(dkq + (ROOT / "src" / "dark.asm").read_text().splitlines()
                                 + dark_tables(pal0, pal1, spr_pals, bg_c)))
        shadow = [n for n, v in a.sym.items() if dka.sym.get(n) != v]
        assert not shadow, f"dark.asm redefines fixed-bank names: {shadow[:8]}"
        assert 0x9DF0 + len(dkc) <= OB_TAB6, f"dark.asm is {len(dkc)} bytes"
        cpu[6 * BANK + 0x1DF0:6 * BANK + 0x1DF0 + len(dkc)] = dkc
        print(f"bank 6: the dark levels' $9DF0-${0x9DF0 + len(dkc) - 1:04X}")
        assert 0x8000 + len(lbc) <= OB_TAB6, "the builder reaches bank 6's data"
        assert pack.unpack_lz(OB_SPK) == bytes(A.sprites.ram), "the sprite block changed"
        for a6, dt in OB_D6:                  # O13, R1: its data, against its top
            cpu[6 * BANK + a6 - 0x8000:6 * BANK + a6 - 0x8000 + len(dt)] = dt
        print(f"bank 6: the builder to ${0x8000 + len(lbc) - 1:04X}, data ${OB_TAB6:04X}-$BFFF; "
              f"{OB_TAB6 - 0x9DF0 - len(dkc)} free after the dark levels' code")
    if game:
        cpu[3 * BANK:3 * BANK + len(dmc)] = dmc   # bank 3 from $8000 (O8)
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
        if game and lvgen and genseed is None:    # the real game saves its records
            h[56] = 10                            #   (src/save.asm): port 2 a SaveKey or an
            h[58] = 3                             #   AtariVox; saves to the HSC, a SaveKey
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
    sym_lines = [f"{k} ${v:04X}" for k, v in sorted(a.sym.items(), key=lambda kv: kv[1])]
    if game:                                  # bank 2's own names, "b2." before them
        sym_lines += [f"b2.{k} ${v:04X}" for k, v in sorted(sa.sym.items(), key=lambda kv: kv[1])
                      if k not in a.sym]
        for pre, bs in (("b5", bsym), ("b1", am.sym), ("b4", am2.sym), ("b3", da.sym), ("b0", b0a.sym)):
            sym_lines += [f"{pre}.{k} ${v:04X}" for k, v in sorted(bs.items(), key=lambda kv: kv[1])
                          if k not in a.sym]
    sym_path.write_text("\n".join(sym_lines))

    print(f"level {level} seed {seed}: {LV.nchars - 17} looks + 16 digits = {LV.nchars} characters")
    print(f"palette runs a row: max {max(run_counts)}, mean {sum(run_counts) / H:.2f}")
    print(f"sprite objects {len(table)} parts, {len(S.frames)} frames, columns used {S.col}")
    print(f"BACKGRND ${bg_c:02X}  P0 {[f'${c:02X}' for c in pal0]}  P1 {[f'${c:02X}' for c in pal1]}")
    print(f"sprite palettes {[[f'${c:02X}' for c in p] for p in spr_pals]}")
    print(f"groups {S.groups}")
    if S.red_group is not None:
        print(f"red in palette {S.red_group + 2}; the cost a pixel, by palette: "
              + ", ".join(f"P{p} {c:.0f}" for p, c in S.red_costs))
    print(f"code $C000-${end - 1:04X} ({end - 0xC000} bytes); "
          + (f"bank 5 (the test level) {len(bank0)} bytes" if game and not lvgen
             else "(the levels generated)" if game else f"bank 0 {len(bank0)} bytes")
          + (f"; bank 1 (the Mines) {len(area)} bytes; bank 4 (the Mines' second) "
             f"{len(area2)} bytes; bank 2 (the shell) {len(shell)} bytes; bank 3 (the damsel and "
             f"the shopkeeper, from $8000) {len(dmc)} bytes; bank 0 (the common bank) "
             f"{len(b0c)} bytes"
             if game else ""))
    print(f"wrote {out} (sha256 {sha[:16]}) and {sout}")

    if preview:
        prev = Image.new("RGB", (W * 8 * 2, H * 16), tuple(int(v) for v in NTSC[bg_c]))
        allpal = {0: pal0, 1: pal1}
        for cy in range(H):
            for cx in range(W):
                ci = grid[cy][cx]
                if not ci:
                    continue
                p = next(q for x0, q in reversed(runs[cy]) if x0 <= cx)
                for yy in range(16):
                    row = pages[15 - yy][ci:ci + 2]
                    for xx in range(8):
                        v = (row[xx // 4] >> (6 - 2 * (xx % 4))) & 3
                        if v:
                            c = tuple(int(u) for u in NTSC[allpal[p][v - 1]])
                            prev.putpixel((cx * 16 + xx * 2, cy * 16 + yy), c)
                            prev.putpixel((cx * 16 + xx * 2 + 1, cy * 16 + yy), c)
        # the still sprites in the cart's order (by y; a later header draws on top)
        for x, y, glo, pw, pg in table:
            pal, wb = pw >> 5, 32 - (pw & 31)
            for r in range(16):
                for b in range(wb):
                    at = ((pg + 15 - r) << 8) + glo + b
                    if at < 0x8000:               # (MARIA's RAM block: not in the image)
                        continue
                    v8 = maria[(7 * BANK + at - 0xC000) if at >= 0xC000 else (at - 0x8000)]
                    for xx in range(4):
                        v = (v8 >> (6 - 2 * xx)) & 3
                        X, Y = 2 * (x + 4 * b + xx), y + r
                        if v and 0 <= X < prev.size[0] - 1 and 0 <= Y < prev.size[1]:
                            c = tuple(int(u) for u in NTSC[spr_pals[pal - 2][v - 1]])
                            prev.putpixel((X, Y), c)
                            prev.putpixel((X + 1, Y), c)
        pp = Path(out).with_name(Path(out).stem + "-preview.png")
        prev.save(pp)
        print("preview", pp)


# The title (src/game.asm, `title`): row (of 24 eight-line rows), palette, text
TITLE_LINES = [(3, 1, "SPELUNKY 7800"),
               (6, 0, "AN UNOFFICIAL MOD OF"),
               (7, 0, "SPELUNKY CLASSIC"),
               (10, 0, "SPELUNKY (C) 2008, 2009"),
               (11, 0, "DEREK YU AND MOSSMOUTH, LLC"),
               (13, 0, "USED UNDER THE SPELUNKY"),
               (14, 0, "USER LICENSE V1.1B."),
               (15, 0, "NOT FOR SALE."),
               (20, 1, "PRESS THE BUTTON"),
               (22, 0, "SELECT: HIGH SCORES")]
SCORE_REC = {"RMON0": 0, "RKIL0": 3, "RSAV": 5, "RPLY0": 7, "RDTH0": 9, "RWIN0": 11}
# The score screen's words (src/scores.asm), 32 characters each in MARIA's fixed half from $D900:
# the extended stats' by their number (src/game.asm's SX_* / 2; the kills', 34-40, have the
# deaths' names), the records', then the others: white, then gold, then NEW
SCORE_WORDS = [
    "CRATES OPENED:", "CHESTS OPENED:", "IDOLS GRABBED:", "IDOLS CONVERTED:",
    "DAMSELS GRABBED:", "KISSES BOUGHT:", "DAMSELS BOUGHT:", "DAMSELS SAVED:",
    "DAMSELS KILLED:", "ITEMS BOUGHT:", "ITEMS STOLEN:",
    "DICE GAMES PLAYED:", "DICE GAMES WON:", "DICE GAMES LOST:",
    "LEVEL 1", "LEVEL 2", "LEVEL 3", "LEVEL 4", "LEVEL 5 ON",
    "BAT", "SNAKE", "SPIDER", "G. SPIDER", "CAVEMAN", "SKELETON", "SHOPKEEPER", "GHOST",
    "ROCK", "EXPLOSION", "CRUSHED", "LONG FALL", "SPIKES", "BOULDER", "ARROW TRAP",
    "MONEY:", "KILLS:", "SAVES:", "PLAYS:", "DEATHS:", "WINS:",
    "SELECT: EXTENDED STATS", "RESET: CLEAR SCORES", "SELECT: SCORES", "???",
    "TOP DEFILERS", "STATISTICS", "PRESS THE BUTTON", "THIS WILL CLEAR EVERYTHING!",
    "EXTENDED STATS", "ENEMY DEATHS", "ENEMY KILLS", "MISC DEATHS", "LEVEL DEATHS", "NEW"]
# The three pages: (word, row (2-21), x (320A pixels), how many: the next words on the next rows,
# the records' on every other). KILLS: the enemies' names with the kills' numbers
_W = SCORE_WORDS.index
KILLS = 128
SCORE_PAGES = [
    [(_W("TOP DEFILERS"), 2, 112, 1), (_W("MONEY:"), 4, 104, 3), (_W("STATISTICS"), 10, 120, 1),
     (_W("PLAYS:"), 12, 104, 3), (_W("PRESS THE BUTTON"), 18, 96, 1),
     (_W("SELECT: EXTENDED STATS"), 19, 72, 1), (_W("RESET: CLEAR SCORES"), 21, 84, 1),
     (_W("THIS WILL CLEAR EVERYTHING!"), 20, 52, 1)],              # (shown on row 21 at a RESET)
    [(_W("EXTENDED STATS"), 2, 104, 1), (0, 4, 80, 2), (2, 7, 80, 2), (4, 10, 80, 5),
     (9, 16, 80, 2), (11, 19, 80, 3)],
    [(_W("ENEMY DEATHS"), 2, 32, 1), (_W("ENEMY KILLS"), 2, 168, 1), (19, 3, 32, 8),
     (KILLS + 19, 3, 168, 7), (_W("MISC DEATHS"), 12, 32, 1), (_W("LEVEL DEATHS"), 12, 168, 1),
     (27, 13, 32, 7), (14, 13, 168, 5), (_W("SELECT: SCORES"), 21, 104, 1)]]
SCORE_COL = [8, 20, 12]          # (the pages' numbers' column)


def score_words(maria):
    assert len(SCORE_WORDS) <= 56 and _W("MONEY:") == 34 and _W("NEW") == len(SCORE_WORDS) - 1
    for k, w in enumerate(SCORE_WORDS):
        at = 7 * BANK + 0x1900 + 32 * k
        assert len(w) <= 32 and not any(maria[at:at + 32])
        maria[at:at + len(w)] = bytes(ord(c) - 32 for c in w)


def score_tables():
    """The pages' runs (SCRN: word, row, x / 2, how many; $FF), where each starts (SCST), its
    numbers' column in x units (SCPC), the records' places (SCRO); the words' numbers."""
    rn, st = [], []
    for p in SCORE_PAGES:
        st.append(len(rn))
        for w, row, x, n in p:
            step = 2 if 34 <= w < 40 else 1
            assert 2 <= row and row + step * (n - 1) <= 21 and x % 2 == 0
            rn += [w, row - 2, x // 2, n]
        rn.append(0xFF)
    return ({"SCRN": rn, "SCST": st, "SCPC": [4 * c for c in SCORE_COL],
             "SCRO": list(SCORE_REC.values())},
            [f"SCW_REC = 34", f"SCW_WHT = 40", f"SCW_Q = {_W('???')}",
             f"SCW_GLD = {_W('TOP DEFILERS')}", f"SCW_NEW = {_W('NEW')}"])

TITLE_DLL = 0x1800            # the title's list, in the game's list RAM
TITLE_BLANK = 0x1880
TITLE_DL = 0x1890


def title(maria):
    """The original's small font (sFontSmall, ' ' to 'Z') into MARIA's fixed half as
    320A characters (CHARBASE $D0: glyph row r on page $D7 - r), the lines' codes at
    $D800, and the title's display list image (DLL at $1800, an empty list, a list a
    line) for the CPU to copy."""
    for code in range(59):
        img = Image.open(DUMP / "sprites" / f"sFontSmall_{code}.png").convert("RGBA")
        for r in range(8):
            v = 0
            for x in range(8):
                p = img.getpixel((x, r))
                v = (v << 1) | (1 if p[3] and sum(p[:3]) > 384 else 0)
            maria[7 * BANK + (0xD7 - r - 0xC0) * 256 + code] = v
    at = 0xD800
    dls = {}
    for row, pal, text in TITLE_LINES:
        assert len(text) <= 31 and all(32 <= ord(c) <= 90 for c in text), text
        codes = [ord(c) - 32 for c in text]
        maria[7 * BANK + at - 0xC000:7 * BANK + at - 0xC000 + len(codes)] = bytes(codes)
        dls[row] = (at, pal, len(codes))
        at += len(codes)
    assert at <= 0xD900
    score_words(maria)
    img = bytearray(TITLE_DL + 7 * len(TITLE_LINES) - TITLE_DLL)
    dll = [(0x0F, TITLE_BLANK), (0x08, TITLE_BLANK)]          # 25 blank lines
    dl = TITLE_DL
    for row in range(24):                                      # 24 rows of 8
        if row in dls:
            a, pal, n = dls[row]
            o = dl - TITLE_DLL
            img[o:o + 7] = bytes([a & 0xFF, 0x60, a >> 8, (pal << 5) | ((32 - n) & 31),
                                  (160 - 4 * n) // 2, 0, 0])
            dll.append((0x07, dl))
            dl += 7
        else:
            dll.append((0x07, TITLE_BLANK))
    dll += [(0x0F, TITLE_BLANK), (0x09, TITLE_BLANK)]         # 26 blank lines
    assert 25 + 24 * 8 + 26 == 243 and 3 * len(dll) <= TITLE_BLANK - TITLE_DLL
    for k, (f, a) in enumerate(dll):
        img[3 * k:3 * k + 3] = bytes([f, a >> 8, a & 0xFF])
    return list(img)


def mines_equates(A):
    """The generator's names the Mines' bank uses (the explosion), the level's size, the
    web's layer."""
    import gencmp
    import levelbuild
    want = ("GO_WEB", "GK_BRICK", "GK_PUSH", "GK_SPIKES", "GV_GOLD", "GV_GOLDBIG", "GOFF",
            "GNOFF", "GSOL", "GNSOL", "GNSOLH", "GK_ARROWL", "GK_ARROWR", "GO_ROCK", "GO_JAR",
            "GO_SKULL", "GO_CRATE", "GO_CHEST", "GO_LOCKEDCHEST", "GO_KEY", "GO_FLARECRATE",
            "GO_SHOPKEEPER", "GO_BOMBBAG", "GO_ROPEPILE", "GO_BOMBBOX", "GO_SHOTGUN", "GO_DICE",
            "GO_TIKI", "GK_SMOOTH", "GK_SACL", "GK_SACR", "GO_KALI", "GO_FAKEBONES",
            "GO_LAMP", "GO_LAMPRED", "GK_ICE", "GO_GIANTSPIDER")
    eq = [ln for ln in gencmp.equates(ROOT / "src" / "gen.asm") if ln.split("=")[0].strip() in want]
    assert len(eq) == len(want)
    vis = [k for k in A.terrain.keys if k not in A.terrain.empty]
    web = vis.index("sWeb#0@0,0") + 1 if "sWeb#0@0,0" in vis else 0
    return eq + [f"LW         = {levelbuild.W}", f"LH         = {levelbuild.H}",
                 f"WEBLY      = {web}",
                 "IK_LAMP    = 36",        # (oLampItem's kind, tools/g1kinds.py; the red one's 37)
                 "IK_MTHEAD  = 38",        # (oMattockHead's)
                 # the explosion's tables and lists (banks 1, 2, 4: src/mines.asm,
                 # mines2.asm, things.asm, items.asm): GSOL's chunks by row pair and
                 # column; the blast's cells for the loose checks; the things near it
                 "XGW        = 43", "XRML       = $7340", "XRMH       = $735C",
                 "XCML       = $7378", "XCMH       = $73A3", "XMKL       = $73CE",
                 "XMKH       = $73CF", "XCOL       = $73D0", "XCOH       = $73D1",
                 "XMT        = $73D2", "XMC        = $73D3", "XBL        = $73D4",
                 "XBH        = $73D5", "BRX0       = $73D6", "BRX1       = $73D7",
                 "BRY0       = $73D8", "BRY1       = $73D9", "XNLL       = $7F50",
                 "XNLH       = $7F60", "XNLI       = $7F70", "XNN        = $7FD0",
                 "XNI        = $7FD1", "XNX        = $7FD2", "WRP        = $7FD3",   # (WRP: 17 row pairs, to $7FE3)
                 # the builder's overlays (src/levelbuild.asm), kept through play
                 "NOV        = $7E00", "OVY        = $4600", "OVX        = $4700",
                 "OVL        = $4800"]


def cave_fric_table():
    """The caveman's friction in doubles: xVel steps 0.1 toward 0 from a start S tenths
    (-60..60, index S + 60), and is 0 below 0.5. A byte each: bit 0 set if the step that
    gives 0.5 gives just under it (zeroed); bit k set if at k.4 (k 1-7) round(1 / frac)
    is 3 (moveTo every 3 steps, not 2)."""
    import math
    out = []
    for s in range(-60, 61):
        b, v = 0, s / 10
        for _ in range(200):
            if v > 0:
                v -= 0.1
            elif v < 0:
                v += 0.1
            a = abs(v)
            t = round(a * 10)
            if t == 5 and a < 0.5:
                b |= 1
            if a < 0.5:
                break
            if t % 10 == 4 and 1 <= t // 10 <= 7 and round(1 / (a - math.floor(a))) == 3:
                b |= 1 << (t // 10)
        out.append(b)
    return out


def mines2_tables(A, R):
    """The second Mines bank's tables: the giant spider's frames (two parts each), its
    sprites' first frames and lengths in tenths."""
    import area
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))
    import levelbuild
    # the generator's grid's rows (tt_build's push blocks; bank 1 has its own copy)
    tab("MGRL", [(0x6000 + levelbuild.GW * y) & 0xFF for y in range(levelbuild.H)])
    tab("MGRH", [(0x6000 + levelbuild.GW * y) >> 8 for y in range(levelbuild.H)])
    L += [ln for ln in message_tables() if ln.startswith("M_")]   # (the ids: lv_feel's)
    # the arrow's frame 0 (O12: bank 4's copy of ar_new, a trap's arrow made in a blast)
    ah0 = A.sprites.header(("sArrowRot", 0))
    tab("ARGLO", [ah0[0]])
    L.append(f"ARPW0 = ${ah0[1] & 0xFF:02X}")
    L.append(f"ARPG0 = ${ah0[2] & 0xFF:02X}")
    h0 = [A.sprites.header(k, 0) for k in area.GSP_KEYS]
    h1 = [A.sprites.header(k, 1) for k in area.GSP_KEYS]
    tab("GSG0", [v[0] for v in h0])
    tab("GSG1", [v[0] for v in h1])
    tab("GSPW", [v[1] for v in h0])
    tab("GSP0", [v[2] for v in h0])
    tab("GSP1", [v[2] for v in h1])
    tab("GSFB", [0, 5, 9, 10, 5])            # Flip, sGiantSpider, Jump, Crawl, Squirt
    tab("GSNT", [90, 40, 10, 40, 80])        # their frames, in tenths
    # the ropes' parts (rope_draw, in this bank): the top, one segment, two segments
    rh = [A.sprites.header((n, 0)) for n in ("sRopeTop", "sRope", "sRope2")]
    tab("RPGLO", [v[0] for v in rh])
    tab("RPPW", [v[1] for v in rh])
    tab("RPPG", [v[2] for v in rh])
    # the scarab (tools/scarab.py): its three frames; 4 cos(r) for r = 0..90 in 8.16;
    # the flee's cases with no + 1 (x's, y's: dx, dy)
    import scarab
    sh = [A.sprites.header(k) for k in [("sScarab", 0)] + area.SCARAB_KEYS]
    tab("SCGLO", [v[0] for v in sh])
    tab("SCPW", [v[1] for v in sh])
    tab("SCPG", [v[2] for v in sh])
    # the snake's, the bat's and the dropped spider's frames (an_look): snake 0-3 left,
    # 4-7 right; bat 8-10 left, 11-13 right; spider 14-22 flip, 23-26 walk; 27 the bat
    # hanging
    ah = [A.sprites.header(k) for k, _ in area.ANIM_KEYS] + [A.sprites.header(("sBatHang", 0))]
    tab("ANGLO", [v[0] for v in ah])
    tab("ANPW", [v[1] for v in ah])
    tab("ANPG", [v[2] for v in ah])
    # the particles' frames (dz_draw: DZBASE's order) and the map's size (dz_pt)
    import levelbuild
    zh = [A.sprites.header(k) for k in area.PART_KEYS + area.BONE_SHOWN + area.HEART_KEYS]
    zh += [(g, p << 5 | w, pg) for p in (0, 1)       # (brown, grey)
           for g, w, pg in map(A.sprites.header, area.RUBBLE_KEYS)]
    zh += [(g, p << 5 | w & 31, pg)                  # (the signs, gold and white; the coin twice)
           for nm in ("getitem", "getbomb", "getrope", "getcoin")
           for g, w, pg in [A.sprites.header((nm, 0))]
           for p in ((0, 0) if nm == "getcoin" else (0, 5))]
    tab("DZGLO", [v[0] for v in zh])
    tab("DZPW", [v[1] for v in zh])
    tab("DZPG", [v[2] for v in zh])
    L.append(f"DZMW = {levelbuild.W}")
    L.append(f"DZMH = {levelbuild.H}")
    tab("SCC0", [v & 0xFF for v in scarab.COS4])
    tab("SCC1", [(v >> 8) & 0xFF for v in scarab.COS4])
    tab("SCC2", [v >> 16 for v in scarab.COS4])
    down = scarab.flee_down()
    for ax, nm in ((0, "SCFX"), (1, "SCFY")):
        cs = [(dx, dy) for dx, dy, a in down if a == ax]
        tab(nm + "X", [dx for dx, dy in cs])
        tab(nm + "Y", [dy for dx, dy in cs])
        L.append(f"{nm}N = {len(cs)}")
    return L


# the messages (src/mines2.asm msg_show; the original's texts): glyph codes (char - 32),
# $F0 the shopkeeper's name, $F1 the shop's, $F2 the goods', $F3 the cost, $F4 a kiss's
# price, $F5 the damsel's, $F6 the dice house's bet, $F7 the dice's sum, $FE line 2,
# $FF the end; $FA blanks to 32 characters, $FB the final score. MESSAGES' order is the M_* numbers'.
MSG_NAMES = ["AHKMED", "TERRY", "SMITHY", "LEON", "ALI", "ELBERT", "KAO", "DUKE", "TONY",
             "GUERT", "PANCHO", "EARL", "IVAN", "OLLIE", "SPOONY", "BOB", "RUDY", "JIMBO",
             "TOR", "WILLY", "HAMISH", "LAZLO", "WANG", "HERBIE", "ANDY", "DONG", "LEMMY",
             "BARNEY", "LOU", "TARN", "SLASH", "BROM"]
MSG_SHOPS = ["SUPPLY SHOP", "BOMB SHOP", "ARMORY", "SPECIALTY SHOP", "CLOTHING SHOP",
             "DICE HOUSE", "KISSING PARLOR"]      # the sign's order (levelbuild.SIGN_SPR)
# the goods (G1-9): object, cost, name at levels 1-2 (its buyMessage), at 3 on (scrShopItemsGen
# 181-189: shopDesc, else "A " + string_upper(type)); the goods number is the index
GOODS = [("oBombBag", 2500, "A BAG OF 3 BOMBS", "A BAG OF 3 BOMBS"),
         ("oRopePile", 2500, "EXTRA ROPE", "A ROPE PILE"),
         ("oBombBox", 10000, "A BOX OF 12 BOMBS", "A BOX OF 12 BOMBS"),
         ("oShotgun", 15000, "A SHOTGUN", "A SHOTGUN"),
         ("oMattock", 8000, "A MATTOCK", "A MATTOCK"),
         ("oJetpack", 20000, "JETPACK", "A JETPACK"),
         ("oCapePickup", 12000, "A CAPE", "A CAPE"),
         ("oTeleporter", 10000, "A TELEPORTER", "A TELEPORTER"),
         ("oGloves", 8000, "CLIMBING GLOVES", "CLIMBING GLOVES"),
         ("oSpectacles", 8000, "SPECTACLES", "A SPECTACLES"),
         ("oWebCannon", 2000, "A WEB CANNON", "A WEB CANNON"),
         ("oPistol", 5000, "A PISTOL", "A PISTOL"),
         ("oMitt", 4000, "PITCHER'S MITT", "PITCHER'S MITT"),
         ("oPaste", 3000, "BOMB PASTE", "BOMB PASTE"),
         ("oSpringShoes", 5000, "SPRINGY SHOES", "SPRINGY SHOES"),
         ("oSpikeShoes", 4000, "SPIKE SHOES", "A SPIKE SHOES"),
         ("oMachete", 7000, "A MACHETE", "A MACHETE"),
         ("oBow", 1000, "BOW AND ARROWS", "BOW AND ARROWS"),
         ("oCompass", 3000, "A COMPASS", "A COMPASS"),
         ("oParaPickup", 2000, "A PARACHUTE", "A PARACHUTE")]
MSG_GOODS = [(a, b) for o, c, a, b in GOODS]
MESSAGES = [  # (name, timer, line 1, line 2)
    ("WELCOME", 200, ["WELCOME TO ", 0xF0, "'S ", 0xF1, "!"], []),
    ("BUY", 200, [0xF2, " FOR $", 0xF3, "."], ["PRESS UP + BUTTON 2 TO PURCHASE."]),
    ("THIEF", 80, ["COME BACK HERE, THIEF!"], []),
    ("VANDAL", 80, ["DIE, YOU VANDAL!"], []),
    ("TERROR", 80, ["TERRORIST!"], []),
    ("CRIMES", 80, ["YOU'LL PAY FOR YOUR CRIMES!"], []),
    ("POOR", 80, ["YOU HAVEN'T GOT ENOUGH MONEY!"], []),
    ("GOTBAG", 120, ["YOU GOT 3 MORE BOMBS!"], []),
    ("GOTPILE", 120, ["YOU GOT 3 MORE ROPES!"], []),
    ("GOTBOX", 120, ["YOU GOT 12 MORE BOMBS!"], []),
    ("GOTGUN", 120, ["YOU GOT A SHOTGUN!"], []),
    ("DARK", 200, ["I CAN'T SEE A THING!"], ["I'D BETTER USE THESE FLARES!"]),
    ("SNAKES", 200, ["I HEAR SNAKES... I HATE SNAKES!"], []),
    # the kissing parlour ($F4 a kiss's price, $F5 hers)
    ("KISSWEL", 200, ["WELCOME TO ", 0xF0, "'S ", 0xF1, "!"],
     ["$", 0xF4, " A KISS. PRESS UP + BUTTON 2."]),
    ("SWEET", 200, ["NOW AIN'T SHE SWEET!"], []),
    ("NEEDK", 200, ["YOU NEED $", 0xF4, "!"], ["GET OUTTA HERE, DEADBEAT!"]),
    ("NEEDD", 200, ["YOU NEED $", 0xF5, "!"], ["GET OUTTA HERE, DEADBEAT!"]),
    ("DMBUY", 200, ["I'LL LET YOU HAVE HER FOR $", 0xF5, "!"],
     ["PRESS UP + BUTTON 2 TO PURCHASE."]),
    ("LOVE", 120, ["YOU MUST BE IN LOVE!"], []),
    ("ONLYI", 80, ["HEY, ONLY I CAN DO THAT!"], []),
    # G1-8: scrStealItem's lines for G1's kinds (shopkeeper.asm sk_got: SKMSG by type)
    ("GOTMAT", 120, ["YOU GOT A MATTOCK!"], ["IT SEEMS A BIT RUSTY."]),
    ("GOTJET", 120, ["YOU GOT A JETPACK!"], []),
    ("GOTCAPE", 120, ["YOU GOT A CAPE!"], []),
    ("GOTTELE", 120, ["YOU GOT A TELEPORTER!"], []),
    ("GOTGLOVE", 120, ["YOU GOT CLIMBING GLOVES!"], []),
    ("GOTSPECS", 120, ["YOU GOT SPECTACLES!"], ["YOUR EYESIGHT SEEMS IMPROVED..."]),
    ("GOTWEB", 120, ["YOU GOT A WEB CANNON!"], []),
    ("GOTPISTOL", 120, ["YOU GOT A PISTOL!"], []),
    ("GOTMITT", 120, ["YOU GOT A PITCHER'S MITT!"], []),
    ("GOTPASTE", 120, ["YOU GOT STICKY BOMBS!"], []),
    ("GOTSPRING", 120, ["YOU GOT SPRING SHOES!"], ["YOU FEEL BOUNCY."]),
    ("GOTSPIKE", 120, ["YOU GOT SPIKE SHOES!"], []),
    ("GOTMACH", 120, ["YOU GOT A MACHETE!"], []),
    ("NOARR", 80, ["I'M OUT OF ARROWS!"], []),
    ("GOTBOW", 120, ["YOU GOT THE BOW AND ARROWS!"], []),
    ("GOTCOMP", 120, ["YOU GOT A COMPASS!"], []),
    ("GOTPARA", 120, ["YOU GOT A PARACHUTE!"], ["IT WILL DEPLOY AUTOMATICALLY."]),
    ("GOTEYE", 120, ["YOU GOT THE UDJAT EYE!"], ["YOU FEEL AWAKENED."]),
    # G2-7: the dice house ($F6 the bet: 1000 + 500 * level; oPlayer1 lines 1664-1692,
    # oShopkeeper line 192)
    ("DICEWEL", 200, ["WELCOME TO ", 0xF0, "'S ", 0xF1, "!"],
     ["PRESS UP + BUTTON 2 TO BET $", 0xF6, "."]),
    ("BET", 200, ["YOU BET $", 0xF6, "!"], ["NOW ROLL THE DICE!"]),
    ("ONEBET", 200, ["ONE BET AT A TIME!"], ["PLEASE ROLL THE DICE!"]),
    ("NEEDB", 200, ["YOU NEED $", 0xF6, " TO BET!"], []),
    # G2-8: the result ($F7 the dice's sum; oShopkeeper lines 230-272)
    ("SEVEN", 200, ["YOU ROLLED A SEVEN!"], ["YOU WIN A PRIZE!"]),
    ("DWIN", 200, ["YOU ROLLED A ", 0xF7, "!"], ["CONGRATULATIONS! YOU WIN!"]),
    ("DLOSE", 200, ["YOU ROLLED A ", 0xF7, "!"], ["I'M SORRY, BUT YOU LOSE!"]),
    # G3-2: the idol sold in a shop (oGoldIdol's step)
    ("IDSOLD", 100, ["PLEASURE DOING BUSINESS!"], []),
    # G3-5: Kali's sacrifice (oDamsel, oEnemy: $F8 YOUR or THE; $F9 scrGetFavorMsg's line)
    ("KACC", 200, ["KALI ACCEPTS ", 0xF8, " SACRIFICE!"], [0xF9]),
    ("KDEV", 200, ["KALI DEVOURS ", 0xF8, " SACRIFICE!"], [0xF9]),
    # G3-6: the altar defiled (oSacAltarLeft's destroy event)
    ("KDEF", 200, ["YOU DARE DEFILE MY ALTAR?"], ["I WILL PUNISH YOU!"]),
    # G3-8: the level's time past 4000 steps (oGame's step)
    ("CHILL", 200, ["A CHILL RUNS UP YOUR SPINE..."], ["LET'S GET OUT OF HERE!"]),
    # W6: the death (oGame's draw, drawStatus 1-3), in one place whatever is shown yet
    ("GO1", 0, ["GAME OVER", 0xFA], []),
    ("GO2", 0, ["GAME OVER   FINAL SCORE:", 0xFA], []),
    ("GO3", 0, ["GAME OVER   FINAL SCORE: $", 0xFB, 0xFA], ["PRESS THE BUTTON FOR HIGH SCORES."]),
]
MSG_KALIW = ["YOUR", "THE"]
MSG_KALI2 = ["SHE SEEMS VERY ANGRY WITH YOU!", "SHE SEEMS ANGRY WITH YOU.",   # (KMSG2's order:
             "SHE HAS FORGIVEN YOU!", "YOU FEEL INVIGORATED!",              #   src/kali.asm)
             "SHE SEEMS ECSTATIC WITH YOU!", "YOUR SATCHEL FEELS VERY FULL NOW!",
             "SHE SEEMS VERY HAPPY WITH YOU!", "SHE BESTOWS A GIFT UPON YOU!",
             "SHE SEEMS HAPPY WITH YOU.", "SHE SEEMS PLEASED WITH YOU."]


def message_tables():
    """The messages' streams and their pointers (bank 4)."""
    def enc(parts):
        out = []
        for p in parts:
            if isinstance(p, int):
                out.append(p)
            else:
                assert all(32 <= ord(c) <= 90 for c in p), p
                out += [ord(c) - 32 for c in p]
        return out
    L = []

    def blob(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))

    def strings(prefix, texts):
        for k, t in enumerate(texts):
            blob(f"{prefix}{k}", enc([t]) + [0xFF])
        L.append(f"{prefix}L:")
        L.append("    .byte " + ",".join(f"<{prefix}{k}" for k in range(len(texts))))
        L.append(f"{prefix}H:")
        L.append("    .byte " + ",".join(f">{prefix}{k}" for k in range(len(texts))))
    strings("MSGN", MSG_NAMES)
    strings("MSGS", MSG_SHOPS)
    strings("MSKW", MSG_KALIW)
    strings("MSKL", MSG_KALI2)
    gnames = list(dict.fromkeys(g for pair in MSG_GOODS for g in pair))   # (critique L17: shared)
    for k, t in enumerate(gnames):
        blob(f"MSGG{k}", enc([t]) + [0xFF])
    gidx = [gnames.index(g) for pair in MSG_GOODS for g in pair]  # goods k: 2k (level <= 2), 2k + 1
    L.append("MSGGL:")
    L.append("    .byte " + ",".join(f"<MSGG{k}" for k in gidx))
    L.append("MSGGH:")
    L.append("    .byte " + ",".join(f">MSGG{k}" for k in gidx))
    for k, (name, t, l1, l2) in enumerate(MESSAGES):
        blob(f"MSGM{k}", enc(l1) + [0xFE] + enc(l2) + [0xFF])
        L.append(f"M_{name} = {k}")
    L.append("MSGML:")
    L.append("    .byte " + ",".join(f"<MSGM{k}" for k in range(len(MESSAGES))))
    L.append("MSGMH:")
    L.append("    .byte " + ",".join(f">MSGM{k}" for k in range(len(MESSAGES))))
    blob("MSGMT", [t for _, t, _, _ in MESSAGES])
    return L


def mines_tables(A, R):
    """The Mines' bank's tables for the explosion: the grid's rows, each thing's part
    (TITEM: bit 0 a thing thrown, bit 1 one that breaks (jar, skull), bit 2 the damsel,
    bit 3 an item kind: a blast makes it a slot and throws it),
    box from its place (inclusive) and sprite origin; the explosion's frames."""
    import levelbuild
    anc = levelbuild.ancestry()
    sinfo = R.idx["sprite_info"]
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))

    def const(name, vals):
        """a table whose bytes are all one value: NAME0, an equate (bank 1 loads it as an
        immediate; O4 in docs/PLAN.md). If the placement ever makes them differ, the build
        stops here: put the table back (tab) and the ,Y loads in src/mines.asm."""
        assert len(set(v & 0xFF for v in vals)) == 1, f"{name}: no longer one value"
        L.append(f"{name}0 = ${vals[0] & 0xFF:02X}")
    # the skeleton's frames (G3-7: area.SKEL_KEYS' order; window block $80)
    import area as _arsk
    skh = [A.sprites.header(k) for k, _ in _arsk.SKEL_KEYS]
    tab("SKGLO", [v[0] for v in skh])
    tab("SKPW", [v[1] for v in skh])
    tab("SKPG", [v[2] for v in skh])
    # a jar's spider and snake: the level's hanging spider's and snake's looks
    js = [A.sprites.header(A.sprites.thing_key[n]) for n in ("oSpiderHang", "oSnake")]
    tab("JSGLO", [v[0] for v in js])
    tab("JSPW", [v[1] for v in js])
    const("JSPG", [v[2] for v in js])
    ti, b, o = [], [], []
    for code, n in enumerate(levelbuild.THINGS):
        if not n:
            ti.append(0)
            b.append((0, 0, 0, 0))
            o.append((0, 0))
            continue
        a = anc[n]
        v = 0
        if "oItem" in a:
            v |= 2 if n in ("oJar", "oSkull") else 1
        if n == "oDamsel":
            v |= 4
        if v & 1 and n in __import__("g1kinds").BY_OBJECT and n != "oDamsel":
            v |= 8                    # (bit 3: an item kind: a blast makes it a slot, throws it)
        ti.append(v)
        spr = A.sprites.thing_key[n][0]
        (ox, oy), (l, r, bt, t) = sinfo[spr]["origin"], sinfo[spr]["bbox_lrbt"]
        b.append((l - ox, r - ox, t - oy, bt - oy))
        o.append((ox, oy))
    tab("TITEM", ti)
    for k, nm in enumerate(("IBX0", "IBX1", "IBY0", "IBY1")):
        tab(nm, [v[k] for v in b])
    tab("IOX", [v[0] for v in o])
    tab("IOY", [v[1] for v in o])
    eh = [A.sprites.header(("sExplosion", f), p) for f in range(10) for p in range(3)]
    tab("EXGLO", [v[0] for v in eh])
    tab("EXPW", [v[1] for v in eh])
    const("EXPG", [v[2] for v in eh])
    # the caveman's frames: its sprites' first frame and count, then every frame (left,
    # then the mirrored ones, + 15)
    import area
    cvk, fb, nf = [], [], []
    for name, n in area.CAVE_SPRITES:
        fb.append(len(cvk))
        nf.append(n)
        cvk += [(name, f) for f in range(n)]
    assert len(cvk) == 17, "cv_anim's mirrored frames are + 17"
    cvk += [k + ("R",) for k in cvk]
    ch = [A.sprites.header(k) for k in cvk]
    tab("CVFB", fb)
    tab("CVNF", nf)
    tab("CVGLO", [v[0] for v in ch])
    const("CVPW", [v[1] for v in ch])
    const("CVPG", [v[2] for v in ch])
    cx = cave_fric_table()                 # ECXS -60..60: symmetric, so indexed by |ECXS|
    assert len(cx) == 121 and all(cx[60 + k] == cx[60 - k] for k in range(61)), "CXT"
    tab("CXT", cx[60:])
    # the arrow's eight directions (arrow_step: 0 right, 2 up, 4 left, 6 down)
    ah = [A.sprites.header(("sArrowRot", k)) for k in range(8)]
    tab("ARGLO", [v[0] for v in ah])
    const("ARPW", [v[1] for v in ah])
    const("ARPG", [v[2] for v in ah])
    return L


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
    ap.add_argument("--fixed", action="store_true",
                    help="the game in the original's level (--level, --seed), preloaded (the "
                         "comparisons), not one its own generator makes")
    ap.add_argument("--measure", action="store_true",
                    help="the HUD shows the spare cycles (hex) instead of the game's")
    ap.add_argument("--genseed", type=lambda v: int(v, 0), default=None,
                    help="the cart's generator's seed (a test: no wait for the button)")
    ap.add_argument("--genlevel", type=int, default=1,
                    help="with --genseed: the level the game starts at")
    ap.add_argument("--gendark", action="store_true",
                    help="with --genseed: a dark level allowed (noDarkLevel 0)")
    a = ap.parse_args()
    out = a.out
    if a.game and out == str(ROOT / "build" / "scrolltest.a78"):
        out = str(ROOT / "build" / "game.a78")
    start = tuple(int(v) for v in a.start.split(",")) if a.start else None
    build(a.level, a.seed, out, a.preview, a.bias, a.nodma,
          tuple(k for k in a.p0.split(",") if k), a.game, start, a.verify, a.prof,
          a.fixed or (bool(start) and a.genseed is None), a.genseed, a.measure,
          a.genlevel, a.gendark)


if __name__ == "__main__":
    main()
