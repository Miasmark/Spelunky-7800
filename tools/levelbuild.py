"""The level builder's model: from what the cart's level generator leaves in RAM (the grid,
its flags, the things, the extras) to what a level is drawn from.

  python -I tools/levelbuild.py --levels 1-4 --seeds 10     (the check below)

The generator's output (`Gen`) comes from either side:
- `from_ram(ram, sym)`: the cart's bank RAM ($6000-$7FFF) after src/gen.asm ran;
- `from_twin(R)`: the original's level (levelgen.generate) cut down to the same facts.

`cells(G)` turns it into each cell's stack of layers, far first, keyed as
budget.analyse keys them ("sBrick#0@0,0" a sprite's frame and the 16 x 16 part at
(0, 0); "bgCaveTop@16,0" a background's part). The rules, from the original's drawing:
- far first (the larger depth); at equal depth tiles before instances, tiles in the
  order they were added, instances in the order they were made;
- the room tiles come from the things and flags: the Kali body from the Kali head (64
  above the altar), the tiki and its arms from the tiki head and its var (the arms' two
  rolls), the dice sign from GFLG bit 7;
- a sprite is drawn at (x, y) less its origin.

The check (main) builds both sides from the original's level on the cart's random
numbers and compares every cell's stack with budget.analyse's.
"""
import argparse
import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))

ROOT = Path(__file__).resolve().parent.parent
DUMP = ROOT / "build" / "gmk"
GW = 43                       # the generator's grid: 42 columns and the border's 43rd
W, H = 42, 34                 # the Mines' room in cells (672 x 544)

# GGRID's kinds (GK_* in src/gen.asm)
KIND_OBJ = {1: "oBrick", 2: "oBlock", 3: "oPushBlock", 4: "oLadderOrange", 5: "oLadderTop",
            6: "oSpikes", 7: "oEntrance", 8: "oExit", 9: "oAltarLeft", 10: "oAltarRight",
            11: "oSacAltarLeft", 12: "oSacAltarRight", 13: "oSolid", 14: "oBrickSmooth",
            15: "oSign", 16: "oArrowTrapLeft", 17: "oArrowTrapRight"}
OBJ_KIND = {v: k for k, v in KIND_OBJ.items()}
BRICK_SPR = ["sBrick", "sBrick2", "sBrickGold", "sBrickGoldBig", "sCaveUp", "sCaveUp2",
             "sBrickDown"]
SIGN_SPR = ["sSignGeneral", "sSignBomb", "sSignWeapon", "sSignRare", "sSignClothing",
            "sSignCraps", "sSignKissing"]
# the things (GO_* in src/gen.asm), by code; rubble is never stored
THINGS = ["", "oSnake", "oChest", "oGoldIdol", "oGiantTikiHead", "oKaliHead", "oLamp",
          "oLampRed", "oShopkeeper", "oDice", "oDamsel", "oRubyBig", "oSapphireBig",
          "oEmeraldBig", "oMattock", "oJetpack", "oCapePickup", "oShotgun", "oTeleporter",
          "oGloves", "oSpectacles", "oWebCannon", "oPistol", "oMitt", "oPaste",
          "oSpringShoes", "oSpikeShoes", "oMachete", "oBombBox", "oBow", "oCompass",
          "oParaPickup", "oRopePile", "oBombBag", "oRock", "oJar", "oWeb", "oCrate",
          "oLockedChest", "oFakeBones", "oBones", "oSkull", "oGoldBar", "oGoldBars",
          "oGiantSpiderHang", "oBat", "oSpiderHang", "oScarab", "oCaveman", "oKey",
          "oFlareCrate"]
THING_CODE = {n: k for k, n in enumerate(THINGS) if n}
TERRAIN = set(OBJ_KIND) | {"oArrowTrapLeftLit", "oArrowTrapRightLit"}
# static things drawn into the cells when on the grid (budget.STATIC_ROOTS among them)
STATIC_THINGS = {"oWeb", "oKaliHead", "oGiantTikiHead"}


def objinfo():
    """object -> (sprite, depth), from the dump's object files."""
    out = {}
    for f in (DUMP / "objects").glob("*.txt"):
        t = f.read_text(errors="replace")
        s = re.search(r"^sprite (\S+)", t, re.M)
        d = re.search(r"\bdepth (-?\d+)", t)
        out[f.stem] = (s.group(1) if s else None, int(d.group(1)) if d else 0)
    return out


def ancestry():
    """object -> the set of it and its ancestors, from the dump's object files."""
    par = {}
    for f in (DUMP / "objects").glob("*.txt"):
        m = re.search(r"^parent (\S+)", f.read_text(errors="replace"), re.M)
        par[f.stem] = m.group(1) if m else None
    out = {}
    for n in par:
        a, k = set(), n
        while k and k not in a:
            a.add(k)
            k = par.get(k)
        out[n] = a
    return out


@dataclass
class Gen:
    """The generator's output: the grid (GW x H bytes, kind | sprite << 5), its flags
    (GFLG), the things in creation order (code, var, x, y in pixels) and the extras
    (bgExtras' half, column, row)."""
    grid: list
    flags: list
    things: list = field(default_factory=list)
    extras: list = field(default_factory=list)
    pushes: list = field(default_factory=list)   # the push blocks' cells, as made
    solids: list = field(default_factory=list)   # every solid's cell, as made (GSOL)
    snake: int = 0                               # snakePit (GSNAKE: the feelings)
    dark: int = 0                                # darkLevel (GDARK bit 0)

    def kind(self, cx, cy):
        return self.grid[cy * GW + cx]


def from_ram(ram, sym, base=0x6000):
    """The cart's bank RAM ($6000 on) after the generator."""
    def rd(a):
        return ram[a - base]
    grid = [rd(0x6000 + k) for k in range(GW * H)]
    flags = [rd(sym["GFLG"] + k) for k in range(GW * H)]
    things = []
    for k in range(rd(sym["GNOFF"])):
        e = [rd(sym["GOFF"] + 6 * k + j) for j in range(6)]
        if e[0] == 0:
            continue                                   # destroyed
        dx = e[4] - 256 if e[4] > 127 else e[4]
        dy = e[5] - 256 if e[5] > 127 else e[5]
        things.append((e[0], e[1], e[2] * 16 + dx, e[3] * 16 + dy))
    extras = [tuple(rd(sym["GEXT"] + 3 * k + j) for j in range(3)) for k in range(20)]
    pushes, solids = [], []
    for k in range(rd(sym["GNSOL"]) | rd(sym["GNSOLH"]) << 8):
        cx, cy = rd(sym["GSOL"] + 2 * k), rd(sym["GSOL"] + 2 * k + 1)
        if cx != 0xFF:
            solids.append((cx, cy))
        if cx != 0xFF and grid[cy * GW + cx] & 31 == OBJ_KIND["oPushBlock"]:
            pushes.append((cx, cy))
    return Gen(grid, flags, things, extras, pushes, solids, snake=rd(sym["GSNAKE"]),
               dark=rd(sym["GDARK"]) & 1)


def from_twin(R):
    """The original's level (a gmrun.Runtime after levelgen.generate) as the generator's
    output: what the cart keeps, and only that."""
    grid = [0] * (GW * H)
    flags = [0] * (GW * H)
    things = []
    pushes = []
    solids = []
    tiki = {}                                          # (tile x, y) -> arms' frames
    for t in R.tiles:
        bgn = R.idx["backgrounds"][t[0]]
        if bgn == "bgTikiArms":
            tiki[(int(t[5]), int(t[6]))] = int(t[1]) // 16
    for i in sorted(R.inst.values(), key=lambda o: o.id):
        name = R.objs[i.object_index]["name"]
        if name == "oShopkeeper" and getattr(i, "status", 0) == 4:
            continue                       # (the exit's, for a murderer or thief: the cart
                                           #   makes him at the level's start)
        spr = R.spr[i.sprite_index]["name"] if i.sprite_index >= 0 else ""
        if (R.res["oSolid"] in R.anc[i.object_index] and i.x % 16 == 0 and i.y % 16 == 0
                and 0 <= i.x < 16 * GW and 0 <= i.y < 16 * H):
            solids.append((int(i.x) // 16, int(i.y) // 16))
        if name in TERRAIN and i.x % 16 == 0 and i.y % 16 == 0:
            cx, cy = int(i.x) // 16, int(i.y) // 16
            if not (0 <= cx < GW and 0 <= cy < H) or grid[cy * GW + cx]:
                continue
            if name.endswith("Lit"):
                v = OBJ_KIND[name[:-3]] | 0x20
            else:
                v = OBJ_KIND[name]
            if name == "oBrick":
                v |= BRICK_SPR.index(spr) << 5
            elif name == "oSign":
                v |= SIGN_SPR.index(spr) << 5
            grid[cy * GW + cx] = v
            if name == "oPushBlock":
                pushes.append((cx, cy))
            flags[cy * GW + cx] = (int(bool(getattr(i, "invincible", 0)))
                                   | 2 * int(bool(getattr(i, "shopWall", 0))))
        elif name in THING_CODE and getattr(i, "held", 0):
            continue                       # (the carried item: oLevel's create makes it
                                           #   held; the cart's im_carry makes its own)
        elif name in THING_CODE:
            var = 0
            if name == "oKaliHead":
                var = int(spr[-1]) - 1
            elif name == "oGiantTikiHead":
                xp, yp = int(i.x) - 16, int(i.y) - 12
                var = tiki.get((xp + 32, yp + 32), 0) | tiki.get((xp - 16, yp + 32), 0) << 4
            elif name == "oDice":
                var = int(getattr(i, "value", 0))  # a die: its value (the generator's t_d
                                                   #   OVAR; G2-4)
            elif getattr(i, "inDiceHouse", 0):
                var = 2                            # the dice house's prize (the generator's
                                                   #   t_q; G2-9)
            elif (R.res["oItem"] in R.anc[i.object_index] and name != "oDamsel"
                  and getattr(i, "forSale", 0)):
                var = 1                            # a shop's goods (scrShopItemsGen; the
                                                   #   parlour's damsel: im_dmshop, by room)
            things.append((THING_CODE[name], var, int(i.x), int(i.y)))
    extras = []
    for t in R.tiles:
        bgn, l, tp, x, y = R.idx["backgrounds"][t[0]], int(t[1]), int(t[2]), int(t[5]), int(t[6])
        if bgn == "bgCaveTop":
            flags[(y // 16) * GW + x // 16] |= (1 + l // 16) << 5
        elif bgn == "bgExtras":
            extras.append((l // 32, x // 16, y // 16))
        elif bgn == "bgDiceSign":
            flags[(y // 16) * GW + x // 16] |= 0x80
        elif bgn == "bgWanted":
            flags[(y // 16) * GW + x // 16] |= 0xE0
    return Gen(grid, flags, things, extras, pushes, solids,
               snake=int(bool(getattr(R.G, "snakePit", 0))),
               dark=int(bool(getattr(R.G, "darkLevel", 0))))


def tiles(G):
    """The level's tiles as the original adds them: (background, left, top, w, h, x, y,
    depth), in the order of addition within each depth."""
    out = []
    for k in range(GW * H):
        f = G.flags[k]
        if f & 0x60 and f < 0xE0:
            out.append(("bgCaveTop", 16 * (((f >> 5) & 3) - 1), 0, 16, 16,
                        16 * (k % GW), 16 * (k // GW), 3))
    for code, var, x, y in G.things:
        n = THINGS[code]
        if n == "oKaliHead":                      # the head at (xpos + 16, ypos - 64)
            xp, yp = x - 16, y + 64
            out.append(("bgKaliBody", 0, 0, 64, 64, xp - 16, yp - 48, 10001))
        elif n == "oGiantTikiHead":               # the head at (xpos + 16, ypos + 12)
            xp, yp = x - 16, y - 12
            out.append(("bgTiki", 0, 0, 32, 64, xp, yp + 32, 10001))
            out.append(("bgTikiArms", 16 * (var & 15), 0, 16, 16, xp + 32, yp + 32, 10001))
            out.append(("bgTikiArms", 16 * (var >> 4), 16, 16, 16, xp - 16, yp + 32, 10001))
    for k in range(GW * H):
        if G.flags[k] >= 0xE0:
            out.append(("bgWanted", 0, 0, 32, 32, 16 * (k % GW), 16 * (k // GW), 9004))
        elif G.flags[k] & 0x80:
            out.append(("bgDiceSign", 0, 0, 48, 32, 16 * (k % GW), 16 * (k // GW), 9004))
    for v, cx, cy in G.extras:
        out.append(("bgExtras", 32 * v, 0, 32, 32, 16 * cx, 16 * cy, 10002))
    return out


def instances(G, info):
    """The static instances drawn into the cells: (sprite, frame, x, y, depth) with x, y
    the sprite's top-left, in creation order (the grid's, then the things'; no two of them
    share a depth in a cell)."""
    out = []
    for k in range(GW * H):
        v = G.grid[k]
        kind = v & 31
        if not kind or kind == OBJ_KIND["oPushBlock"]:   # push blocks move: sprites
            continue
        name = KIND_OBJ[kind]
        spr, depth = info[name]
        if name == "oBrick":
            spr = BRICK_SPR[v >> 5]
        elif name == "oSign":
            spr = SIGN_SPR[v >> 5]
        elif name == "oSolid":
            spr = "sIceBlock"                       # a shop's ice wall ("+")
        elif name in ("oArrowTrapLeft", "oArrowTrapRight") and v & 0x20:
            spr, depth = info[name + "Lit"]
        out.append((spr, 0, 16 * (k % GW), 16 * (k // GW), depth))
    for code, var, x, y in G.things:
        n = THINGS[code]
        if n not in STATIC_THINGS or x % 16 or y % 16:
            continue
        spr, depth = info[n]
        if n == "oKaliHead":
            spr = f"sKaliHead{var + 1}"
        out.append((spr, 0, x, y, depth))
    return out


def cells(G, info=None, sprinfo=None):
    """(cx, cy) -> the cell's layers, far first (budget.analyse's keys)."""
    import json
    info = info or objinfo()
    sprinfo = sprinfo or json.load(open(DUMP / "index.json"))["sprite_info"]
    layers = {}
    for bg, l, tp, w, h, x, y, d in tiles(G):
        for oy in range(0, h, 16):
            for ox in range(0, w, 16):
                layers.setdefault(((x + ox) // 16, (y + oy) // 16), []).append(
                    (d, f"{bg}@{l + ox},{tp + oy}"))
    for spr, fr, x, y, d in instances(G, info):
        ox0, oy0 = sprinfo[spr]["origin"]
        w, h = sprinfo[spr]["size"]
        for oy in range(0, h, 16):
            for ox in range(0, w, 16):
                layers.setdefault(((x - ox0 + ox) // 16, (y - oy0 + oy) // 16), []).append(
                    (d, f"{spr}#{fr}@{ox},{oy}"))
    out = {}
    for c, lst in layers.items():
        if 0 <= c[0] < W and 0 <= c[1] < H:
            lst.sort(key=lambda t: -t[0])
            out[c] = tuple(k for _, k in lst)
    return out


# The level's block at the start of the game's RAM tables (TABRAM): (name, bytes), each
# at its largest, so every address is the same in every level (100 levels had at most 60
# still sprite parts, 388 run bytes, 17 enemies, 16 push blocks).
TABRAM = 0x5000
OBJMAX, RUNMAX, ENMAX, PBMAX, ROWMAX, TRMAX = 96, 768, 32, 16, 56, 48
# the treasures the player collects (oTreasure's children made by the Mines' generator),
# by kind number
TREASURES = ["oGoldBar", "oGoldBars", "oRubyBig", "oSapphireBig", "oEmeraldBig"]
# the kinds made in play (src/things.asm's TK* tables follow TREASURES with these)
TREASURES_MADE = ["oGoldChunk", "oGoldNugget", "oEmerald", "oSapphire", "oRuby"]
TR_TABLES = ("TRXL", "TRXH", "TRYL", "TRYH", "TRK", "TRC")
EN_TABLES = ("EN0T", "EN0XL", "EN0XH", "EN0YL", "EN0YH", "EN0VXL", "EN0VXH", "EN0F", "EN0RL",
             "EN0RH", "EN0GLO", "EN0PW", "EN0PG")
OBJ_TABLES = ("OXL", "OXH", "OYL", "OYH", "OGLO", "OPW", "OPG")
LEVEL_LAYOUT = ([("LVPX0", 2), ("LVPY0", 2), ("LVNPB", 1), ("LVNEN", 1), ("LVNOBJ", 1),
                 ("YSTART", 24), ("YEND", 24), ("RUNLO", ROWMAX), ("RUNHI", ROWMAX)]
                + [(n, PBMAX) for n in ("PB0XL", "PB0XH", "PB0YL", "PB0YH")]
                + [(n, ENMAX) for n in EN_TABLES]
                + [(n, OBJMAX) for n in OBJ_TABLES]
                + [("LVNTR", 1)] + [(n, TRMAX) for n in TR_TABLES]
                + [("TRROW", ROWMAX + 1)]
                + [("RUNS", RUNMAX)])


def layout():
    """name -> offset in the level's block, and the block's length."""
    offs, n = {}, 0
    for name, size in LEVEL_LAYOUT:
        offs[name] = n
        n += size
    return offs, n


def block(LV, start=None):
    """The level's block (TABRAM on) as the builder leaves it: unused bytes zero."""
    import bisect
    offs, n = layout()
    size = dict(LEVEL_LAYOUT)
    b = bytearray(n)

    def put(name, vals):
        assert len(vals) <= size[name], f"{name}: {len(vals)} bytes, room for {size[name]}"
        b[offs[name]:offs[name] + len(vals)] = bytes(v & 0xFF for v in vals)
    px0, py0 = start or LV.start[:2]
    put("LVPX0", [px0, px0 >> 8])
    put("LVPY0", [py0, py0 >> 8])
    put("LVNPB", [len(LV.pblocks)])
    put("LVNEN", [len(LV.enemies)])
    put("LVNOBJ", [len(LV.table)])
    # the slice of the table in view from camera row r (the view's first tile row): a
    # part is placed when D = y - 16r + 16 is 1..207 (zones 0-12)
    ys = [t[1] for t in LV.table]
    put("YSTART", [bisect.bisect_left(ys, 16 * r - 15) for r in range(24)])
    put("YEND", [bisect.bisect_left(ys, 16 * r + 192) for r in range(24)])
    rb, rp = [], []
    for rr in level_runs(LV):
        rp.append(len(rb))
        for x, c in rr:
            rb += [x, c]
        rb += [W, 0]
    put("RUNS", rb)
    at = TABRAM + offs["RUNS"]
    put("RUNLO", [at + v for v in rp])
    put("RUNHI", [(at + v) >> 8 for v in rp])
    put("PB0XL", [x for x, y in LV.pblocks])
    put("PB0XH", [x >> 8 for x, y in LV.pblocks])
    put("PB0YL", [y for x, y in LV.pblocks])
    put("PB0YH", [y >> 8 for x, y in LV.pblocks])
    e = LV.enemies
    for name, vals in zip(EN_TABLES, (
            [v["t"] for v in e], [v["x"] for v in e], [v["x"] >> 8 for v in e],
            [v["y"] for v in e], [v["y"] >> 8 for v in e], [v["vx"] for v in e],
            [v["vx"] >> 8 for v in e], [v["f"] for v in e], [v["r"] for v in e],
            [v["r"] >> 8 for v in e], [v["frame"][0] for v in e], [v["frame"][1] for v in e],
            [v["frame"][2] for v in e])):
        put(name, vals)
    tr = LV.treasures
    put("LVNTR", [len(tr)])
    for name, vals in zip(TR_TABLES, ([v[0] for v in tr], [v[0] >> 8 for v in tr],
                                      [v[1] for v in tr], [v[1] >> 8 for v in tr],
                                      [v[2] for v in tr], [v[3] for v in tr])):
        put(name, vals)
    put("TRROW", [sum(1 for v in tr if v[1] < 16 * r) for r in range(H + 1)])
    t = LV.table
    for name, vals in zip(OBJ_TABLES, (
            [v[0] for v in t], [v[0] >> 8 | v[5] for v in t], [v[1] for v in t], [v[1] >> 8 for v in t],
            [v[2] for v in t], [v[3] for v in t], [v[4] for v in t])):
        put(name, vals)
    return bytes(b)


def image(LV):
    """What a level's load leaves in RAM: MARIA's characters ($4000-$4FFF) and map
    ($6000-$65FF), the CPU's logic map ($4000-$45FF)."""
    chars = b"".join(bytes(pg) + bytes(256 - len(pg)) for pg in LV.pages)
    mp = b"".join(bytes(r) for r in LV.map)
    lm = b"".join(bytes(r) for r in LV.lmap)
    return chars, mp + bytes(0x600 - len(mp)), lm + bytes(0x600 - len(lm))


# the enemies the game runs (ET_* in src/enemies.asm); the rest are drawn as still sprites
ENEMY_TYPES = {"oSnake": 1, "oBat": 2, "oSpiderHang": 3, "oCaveman": 5,
               "oGiantSpiderHang": 6, "oScarab": 8, "oShopkeeper": 9}
# each enemy's state when made (its create event): xVel, facing
ENEMY_START = {"oSnake": (2.5, 1), "oCaveman": (2.5, 1)}
DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
          "101101111001001", "111100111001111", "111100111101111", "111001001010010",
          "111101111101111", "111101111001111", "010101111101101", "110101110101110",
          "111100100100111", "110101101101110", "111100110100111", "111100110100100"]
NDIG = 16                     # the HUD's digits: characters 1-16 (indices 2-32)


@dataclass
class Level:
    """A level's tables, as the cart's builder makes them."""
    pages: list                # the characters: 16 pages (page k = glyph row 15 - k)
    nchars: int                # characters in use, the blank and the digits included
    map: list                  # H rows of W character indices
    runs: list                 # each row's palette runs: [(x, palette)]
    lmap: list                 # H rows of W logic bits: 1 solid, 2 ladder, 4 a ladder's top,
                               #   8 the exit
    table: list                # the still sprites' parts: (x, y, glo, pw, page, hidden in a
                               #   brick: OXH's bits), by y
    pblocks: list              # the push blocks: (x, y)
    enemies: list              # dicts: t, x, y, vx (8.8), f, r, frame (glo, pw, page)
    treasures: list            # (x, y, kind, rank): TREASURES' index, rank in the order
                               #   made; sorted by y (ties in that order)
    start: tuple               # (px0, py0, cx0, cy0)
    made: dict = None          # visible stack -> (character, palette)


def level(G, A, info=None, anc=None):
    """The generator's output and an area's art -> the level's tables."""
    import gmrun
    from stbuild import pack160a
    info = info or objinfo()
    anc = anc or ancestry()
    T, S = A.terrain, A.sprites
    cl = cells(G, info)
    # ---- the characters: the digits, then each new stack of visible layers as the
    # rows meet it (clear layers dropped; a cell left with none is empty) ----
    made = {}                                      # visible stack -> (number, palette)
    glyph = []                                     # the level's looks, in order
    gmap = [[0] * W for _ in range(H)]
    gpal = [[None] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            st = T.visible(cl.get((x, y), ()))
            if not st:
                continue
            if st not in made:
                p, idx = T.compose(st)
                made[st] = (1 + NDIG + len(glyph), p)
                glyph.append(idx)
            n, p = made[st]
            gmap[y][x] = 2 * n
            gpal[y][x] = p
    nchars = 1 + NDIG + len(glyph)
    # (bytes $A6-$D5 of each page hold the kissing parlour's frames: area.KZ_COLS)
    assert nchars <= 83, f"{nchars} characters: more than the set holds"
    pages = [[0] * (2 * nchars) for _ in range(16)]
    for k, pg in enumerate(hud_pages(A)):
        pages[k][2:2 + 2 * NDIG] = pg[2:2 + 2 * NDIG]
    for k, idx in enumerate(glyph):
        ci = 2 * (1 + NDIG + k)
        for row in range(16):
            pages[15 - row][ci:ci + 2] = pack160a(idx[row])
    # ---- the palette runs: a row's cells, empty ones taking the run they're in ----
    runs = []
    for y in range(H):
        rl, cur = [], None
        for x in range(W):
            p = gpal[y][x]
            if p is None:
                p = cur if cur is not None else 0
            if p != cur:
                rl.append((x, p))
                cur = p
        runs.append(rl)
    # ---- the logic map: what is on each cell (moving solids excepted) ----
    lmap = [[0] * W for _ in range(H)]

    def mark(name, cx, cy):
        if not (0 <= cx < W and 0 <= cy < H):
            return
        a = anc[name]
        if "oSolid" in a and "oMoveableSolid" not in a:
            lmap[cy][cx] |= 1
        if "oLadder" in a:
            lmap[cy][cx] |= 2
        if "oPlatform" in a:
            lmap[cy][cx] |= 4
        if "oExit" in a:
            lmap[cy][cx] |= 8
        if name == "oSpikes":
            lmap[cy][cx] |= 16
    for k in range(GW * H):
        v = G.grid[k] & 31
        if v:
            n = KIND_OBJ[v]
            if n.startswith("oArrowTrap") and G.grid[k] & 0x20:
                n += "Lit"
            mark(n, k % GW, k // GW)
    for code, var, x, y in G.things:
        if x % 16 == 0 and y % 16 == 0:
            mark(THINGS[code], x // 16, y // 16)
    # ---- the sprites: the still ones' table, the push blocks, the enemies' slots ----
    sprinfo = json.load(open(DUMP / "index.json"))["sprite_info"]
    table, enemies, treasures = [], [], []
    for code, var, x, y in G.things:
        n = THINGS[code]
        if n in TREASURES:
            treasures.append((x, y, TREASURES.index(n), len(treasures)))
        if n in STATIC_THINGS and x % 16 == 0 and y % 16 == 0:
            continue                                # drawn in the cells
        key = S.thing_key[n]
        if "oEnemy" in anc[n]:
            vx, f = ENEMY_START.get(n, (0, 0))
            enemies.append(dict(t=ENEMY_TYPES.get(n, 0xFF), x=x, y=y,
                                vx=int(round(vx * 256)) & 0xFFFF, f=f,
                                r=gmrun.lfsr_seed(len(enemies)), frame=S.header(key)))
            if n in ENEMY_TYPES:
                continue
        ox, oy = sprinfo[key[0]]["origin"]
        # in a brick (depth 100, before the things' 101): hidden, OXH bit 5, a treasure's bit
        # 4 (G5-8); the Kali head's and the tiki's parts are off their own cell
        inb = (n not in ("oKaliHead", "oGiantTikiHead") and 0 <= y // 16 < H
               and G.kind(x // 16, y // 16) & 31 == OBJ_KIND["oBrick"])
        hid = (0x10 if n in TREASURES else 0x20) if inb else 0
        for pi in range(len(S.placed[key][2])):
            glo, pw, pg = S.header(key, pi)
            if n == "oDice":                        # a die: its face (sDice1-6 side by
                glo += 2 * (var - 1)                #   side, 2 columns each: area.DICE_KEYS)
            table.append(((x - ox) // 2, y - oy + 16 * pi, glo, pw, pg, hid))
    table.sort(key=lambda t: t[1])                  # by y (stable: the order made)
    assert len(table) <= 255 and len(enemies) <= 32 and len(G.pushes) <= 16
    pblocks = [(16 * cx, 16 * cy) for cx, cy in G.pushes]
    # ---- the start: the entrance ----
    ent = [k for k in range(GW * H) if G.grid[k] & 31 == OBJ_KIND["oEntrance"]]
    ex, ey = (16 * (ent[0] % GW), 16 * (ent[0] // GW)) if ent else (16, 16)
    cx0 = max(0, min(176, ex // 2 - 76))
    cy0 = max(0, min(368, ey - 80))
    treasures.sort(key=lambda t: t[1])
    assert len(treasures) <= TRMAX
    return Level(pages, nchars, gmap, runs, lmap, table, pblocks, enemies, treasures,
                 (ex + 8, ey + 8, cx0, cy0), made)


GAPMIN = 3                    # empty cells in a row that make a run of their own


def row_runs(rl, mrow, gaps=True):
    """A row's runs as the cart keeps them: (column, code) where the code changes. A
    cell's code: palette << 5; a cell in a stretch of GAPMIN or more empty cells (no
    visible layer: character 0), 1 (drawn as a header into the DMA hole); another empty
    cell, the run it's in (0 at the start). src/levelbuild.asm lb_runs does the same."""
    import os
    if os.environ.get("SPL_NOGAP"):              # (a test: no gaps, the runs as before)
        gaps = False
    W = len(mrow)
    pal = [None] * W
    for k, (x, p) in enumerate(rl):
        for xx in range(x, rl[k + 1][0] if k + 1 < len(rl) else W):
            pal[xx] = p
    gap = [False] * W
    x = 0
    while x < W:
        if mrow[x] == 0:
            e = x
            while e < W and mrow[e] == 0:
                e += 1
            if gaps and e - x >= GAPMIN:
                for xx in range(x, e):
                    gap[xx] = True
            x = e
        else:
            x += 1
    out, cur = [], None
    for x in range(W):
        if gap[x]:
            c = 1
        elif mrow[x] == 0:
            c = cur if cur is not None else 0
        else:
            c = pal[x] << 5
        if c != cur:
            out.append((x, c))
            cur = c
    return out


ROWRES = 16                   # the run bytes kept for each row still to come


def level_runs(LV):
    """Each row's runs (row_runs), gaps kept while the runs so far, the row's and ROWRES
    for each row after it fit RUNMAX; else the row plain. lb_runs does the same."""
    rows, n, H = [], 0, len(LV.runs)
    for y, (rl, mrow) in enumerate(zip(LV.runs, LV.map)):
        g = row_runs(rl, mrow)
        if any(c == 1 for _, c in g) and n + 2 * len(g) + 2 + ROWRES * (H - 1 - y) > RUNMAX:
            g = row_runs(rl, mrow, gaps=False)
        rows.append(g)
        n += 2 * len(g) + 2
    return rows


def runtime_image(G, LV, A):
    """What the generator and the builder leave in RAM for play, as the cart has it after
    a load: $6000-$7FFF (the grid, its flags, the solids, the things, the overlays' and
    characters' counts), the overlays ($4600-$48FF), the one-layer stacks' and the
    characters' palettes ($4A00-$4AFF)."""
    T = A.terrain
    vis = [k for k in T.keys if k not in T.empty]
    lid = {k: i + 1 for i, k in enumerate(vis)}
    g = bytearray(0x2000)
    for k in range(GW * H):
        g[k] = G.grid[k]
        g[0x0A00 + k] = G.flags[k]
    assert len(G.solids) <= 800
    for k, (cx, cy) in enumerate(G.solids):
        g[0x1400 + 2 * k] = cx
        g[0x1401 + 2 * k] = cy
    g[0x1E53] = len(G.solids) & 0xFF
    g[0x1E54] = len(G.solids) >> 8
    # the things as GOFF has them: the Kali head and the tiki from the cell their room's
    # symbol was on (the generator's +16,-64 and +16,+12), the rest from their own cell
    goff = []
    for code, var, x, y in G.things:
        n = THINGS[code]
        if n == "oKaliHead":
            cx, cy, dx, dy = (x - 16) // 16, (y + 64) // 16, 16, -64
        elif n == "oGiantTikiHead":
            cx, cy, dx, dy = (x - 16) // 16, (y - 12) // 16, 16, 12
        else:
            cx, cy, dx, dy = x // 16, y // 16, x % 16, y % 16
        assert 16 * cx + dx == x and 16 * cy + dy == y
        goff.append((code, var, cx, cy, dx, dy))
    assert len(goff) <= 160
    for k, e in enumerate(goff):
        g[0x1A40 + 6 * k:0x1A46 + 6 * k] = bytes(v & 0xFF for v in e)
    g[0x1E55] = len(goff)
    g[0x1E67] = G.snake                        # GSNAKE, GDARK (the level's feelings)
    g[0x1EC0] = G.dark
    # the overlays, as lb_overlays makes them
    tp = templates()
    ov = []

    def emit(name, ax, ay):
        for dx, dy, key, d in tp[name]:
            if key not in lid:
                continue
            x, y = (ax + dx) & 0xFF, (ay + dy) & 0xFF
            if x < W and y < H:
                ov.append((y, x, lid[key]))
    for code, var, cx, cy, dx, dy in goff:
        n = THINGS[code]
        if n == "oKaliHead":
            emit(f"KALI{var}", cx, cy)
        elif n == "oGiantTikiHead":
            emit("TIKIB", cx, cy)
            emit(f"ARMR{var & 15}", cx, cy)
            emit(f"ARML{var >> 4}", cx, cy)
        elif n == "oWeb" and (dx | dy) & 15 == 0:
            emit("WEB", cx + (dx >> 4), cy + (dy >> 4))
    for y in range(H):
        for x in range(GW):
            if G.flags[y * GW + x] & 0x80:
                emit("DICE", x, y)
    for v, cx, cy in G.extras:
        emit(f"EXT{v}", cx, cy)
    assert len(ov) < 256
    o = bytearray(0x300)
    for k, (y, x, l) in enumerate(ov):
        o[k], o[0x100 + k], o[0x200 + k] = y, x, l
    g[0x1E00] = len(ov)                               # NOV
    g[0x1E01] = LV.nchars                             # NCH
    d = bytearray(0x100)
    for st, (n, p) in LV.made.items():
        if len(st) == 1:
            d[0x40 + lid[st[0]]] = n                  # SINGLE ($4A40)
        d[0x80 + n] = p                               # CPAL ($4A80)
    return bytes(g), bytes(o), bytes(d)


# ---- the cart's builder (src/levelbuild.asm, bank 6) ----

GEN_NAMES = ("GW", "GGRID", "GFLG", "GOFF", "GNOFF", "GSOL", "GNSOL", "GNSOLH", "GEXT",
             "GK_PUSH", "GK_ENTR", "GO_DICE", "GK_BRICK")


def templates():
    """The overlays a thing, a flag or an extra puts on the cells: name -> [(dx, dy, layer,
    depth)], dx, dy from the anchor cell. The anchors: the Kali head's and the tiki's
    own cell (as the generator keeps it: the Kali made at +16, -64, the tiki at +16, +12),
    a web's cell, the dice sign's top-left (GFLG bit 7), an extra's cell."""
    t = {}
    for v in range(3):
        t[f"KALI{v}"] = ([(-1 + ox, -3 + oy, f"bgKaliBody@{16 * ox},{16 * oy}", 10001)
                          for oy in range(4) for ox in range(4)]
                         + [(ox, -5 + oy, f"sKaliHead{v + 1}#0@{16 * ox},{16 * oy}", 997)
                            for oy in range(2) for ox in range(2)])
    t["TIKIB"] = [(ox, 2 + oy, f"bgTiki@{16 * ox},{16 * oy}", 10001)
                  for oy in range(4) for ox in range(2)]
    for v in range(3):
        t[f"ARMR{v}"] = [(2, 2, f"bgTikiArms@{16 * v},0", 10001)]
    for v in range(3):
        t[f"ARML{v}"] = [(-1, 2, f"bgTikiArms@{16 * v},16", 10001)]
    t["WEB"] = [(0, 0, "sWeb#0@0,0", 200)]
    t["DICE"] = [(ox, oy, f"bgDiceSign@{16 * ox},{16 * oy}", 9004)
                 for oy in range(2) for ox in range(3)]
    t["WANT"] = [(ox, oy, f"bgWanted@{16 * ox},{16 * oy}", 9004)
                 for oy in range(2) for ox in range(2)]
    for v in range(2):
        t[f"EXT{v}"] = [(ox, oy, f"bgExtras@{32 * v + 16 * ox},{16 * oy}", 10002)
                        for oy in range(2) for ox in range(2)]
    return t


def builder_lines(A, gen_equates):
    """The builder's equates and tables (assembled after src/levelbuild.asm)."""
    from stbuild import pack160a
    T, S = A.terrain, A.sprites
    info, anc = objinfo(), ancestry()
    sprinfo = json.load(open(DUMP / "index.json"))["sprite_info"]
    vis = [k for k in T.keys if k not in T.empty]
    lid = {k: i + 1 for i, k in enumerate(vis)}        # layer ids: the visible layers, 1 on
    depth = {}
    # the grid's layers (KLAYER) and logic bits (LMK), by the grid's byte
    klayer, lmk = [0] * 256, [0] * 256
    for v in range(256):
        kind = v & 31
        if kind not in KIND_OBJ:
            continue
        name = KIND_OBJ[kind]
        if name.startswith("oArrowTrap") and v & 0x20:
            name += "Lit"
        elif v & 0xE0 and name not in ("oBrick", "oSign"):
            continue
        if name == "oBrick" and v >> 5 >= len(BRICK_SPR) or name == "oSign" and v >> 5 >= len(SIGN_SPR):
            continue
        a_ = anc[name]
        lmk[v] = (("oSolid" in a_ and "oMoveableSolid" not in a_) * 1 + ("oLadder" in a_) * 2
                  + ("oPlatform" in a_) * 4 + ("oExit" in a_) * 8 + (name == "oSpikes") * 16)
        if name == "oPushBlock":
            continue
        spr, d = info[name]
        if name == "oBrick":
            spr = BRICK_SPR[v >> 5]
        elif name == "oSign":
            spr = SIGN_SPR[v >> 5]
        elif name == "oSolid":
            spr = "sIceBlock"
        key = f"{spr}#0@0,0"
        depth[key] = d
        klayer[v] = lid.get(key, 0)
    for k in ("bgCaveTop@0,0", "bgCaveTop@16,0"):
        depth[k] = 3
    ovhl = [0, lid.get("bgCaveTop@0,0", 0), lid.get("bgCaveTop@16,0", 0), 0]
    tp = templates()
    names, tpls, tpln, tdx, tdy, tly = list(tp), [], [], [], [], []
    for n in names:
        parts = [(dx, dy, lid[k]) for dx, dy, k, d in tp[n] if k in lid]
        for dx, dy, k, d in tp[n]:
            depth[k] = d
        tpls.append(len(tdx))
        tpln.append(len(parts))
        for dx, dy, l in parts:
            tdx.append(dx)
            tdy.append(dy)
            tly.append(l)
    assert len(tdx) < 256
    ranks = sorted(set(depth[k] for k in vis))
    # the things, by code
    nth = len(THINGS)
    cols = {c: [0] * nth for c in ("TOVL", "TSTAT", "TENEMY", "TET", "TVXL", "TVXH", "TF", "TOX",
                                    "TOY", "TNP", "TGLO0", "TPG0", "TGLO1", "TPG1", "TPW", "TLM",
                                    "TTRK")}
    for code, n in enumerate(THINGS):
        if not n:
            continue
        cols["TOVL"][code] = {"oKaliHead": 1, "oGiantTikiHead": 2, "oWeb": 3}.get(n, 0)
        cols["TTRK"][code] = TREASURES.index(n) + 1 if n in TREASURES else 0
        cols["TSTAT"][code] = int(n in STATIC_THINGS)
        cols["TENEMY"][code] = int("oEnemy" in anc[n])
        cols["TET"][code] = ENEMY_TYPES.get(n, 0xFF)
        vx, f = ENEMY_START.get(n, (0, 0))
        vx = int(round(vx * 256)) & 0xFFFF
        cols["TVXL"][code], cols["TVXH"][code], cols["TF"][code] = vx & 0xFF, vx >> 8, f
        key = S.thing_key[n]
        ox, oy = sprinfo[key[0]]["origin"]
        cols["TOX"][code], cols["TOY"][code] = ox, oy
        np_ = len(S.placed[key][2])
        assert np_ <= 2
        cols["TNP"][code] = np_
        g0, pw, p0 = S.header(key, 0)
        g1, _, p1 = S.header(key, np_ - 1)
        cols["TGLO0"][code], cols["TPG0"][code], cols["TPW"][code] = g0, p0, pw
        cols["TGLO1"][code], cols["TPG1"][code] = g1, p1
        a_ = anc[n]
        cols["TLM"][code] = (("oSolid" in a_ and "oMoveableSolid" not in a_) * 1
                             + ("oLadder" in a_) * 2 + ("oPlatform" in a_) * 4
                             + ("oExit" in a_) * 8)
    # recolouring and masks, a byte (four pixels) at a time
    def bytemap(f):
        return [sum(f((v >> (6 - 2 * i)) & 3) << (6 - 2 * i) for i in range(4)) for v in range(256)]
    x01 = bytemap(lambda c: T.xlat[0][1][c])
    x10 = bytemap(lambda c: T.xlat[1][0][c])
    nmask = bytemap(lambda c: 0 if c else 3)
    digp = []
    for k in range(16):
        digp += hud_pages(A)[k][2:2 + 2 * NDIG]
    offs, lvlen = layout()
    eq = [ln for ln in gen_equates if ln.split("=")[0].strip() in GEN_NAMES]
    eq += [f"LW         = {W}", f"LH         = {H}", f"NDIG       = {NDIG}",
           f"OBJMAX     = {OBJMAX}", f"PBMAX      = {PBMAX}", f"ENMAX      = {ENMAX}",
           f"TRMAX      = {TRMAX}",
           f"RUNMAX     = {RUNMAX}", f"LVLEN      = ${lvlen:04X}", f"TABRAM     = ${TABRAM:04X}",
           f"RUNLIM     = ${TABRAM + offs['RUNS'] + RUNMAX + 1:04X}"]
    eq += [f"{n:10s} = ${TABRAM + o:04X}" for n, o in offs.items()]
    for n in ("KALI0", "TIKIB", "ARMR0", "ARML0", "WEB", "DICE", "WANT", "EXT0"):
        eq.append(f"T_{n.rstrip('0'):8s} = {names.index(n)}")
    L = []

    def tab(name, vals):
        L.append(f"{name}:")
        for i in range(0, len(vals), 16):
            L.append("    .byte " + ",".join(f"${v & 0xFF:02X}" for v in vals[i:i + 16]))
    tab("M48", [0, 48, 96, 144])
    tab("KLAYER", klayer)
    tab("LMK", lmk)
    tab("OVHL", ovhl)
    tab("TPLS", tpls)
    tab("TPLN", tpln)
    tab("TPDX", tdx)
    tab("TPDY", tdy)
    tab("TPLY", tly)
    for c, v in cols.items():
        tab(c, v)
    import gmrun
    tab("ENRL", [gmrun.lfsr_seed(k) & 0xFF for k in range(ENMAX)])
    tab("ENRH", [gmrun.lfsr_seed(k) >> 8 for k in range(ENMAX)])
    tab("GRL", [(0x6000 + GW * y) & 0xFF for y in range(H)])
    tab("GRH", [(0x6000 + GW * y) >> 8 for y in range(H)])
    tab("LMRL", [(0x4000 + W * y) & 0xFF for y in range(H)])
    tab("LMRH", [(0x4000 + W * y) >> 8 for y in range(H)])
    tab("LYHOME", [0] + [T.home[k] for k in vis])
    tab("LYPULL", [0] + [T.pull[k] for k in vis])
    tab("LYRANK", [0] + [ranks.index(depth[k]) for k in vis])
    L.append("LYDLO:")
    L.append("    .byte 0")
    L += [f"    .byte <LY{i:03d}" for i in range(1, len(vis) + 1)]
    L.append("LYDHI:")
    L.append("    .byte 0")
    L += [f"    .byte >LY{i:03d}" for i in range(1, len(vis) + 1)]
    for i, k in enumerate(vis):
        L.append(f"LY{i + 1:03d}:")
        b = []
        for r in range(16):
            b += pack160a(T.idx[k][r])
        L.append("    .byte " + ",".join(f"${v:02X}" for v in b))
    tab("X01", x01)
    tab("X10", x10)
    tab("NMASK", nmask)
    tab("DIGP", digp)
    return eq, L


def hud_pages(A):
    """The HUD's 16 characters (area.Hud) in the character pages (16 pages: page k glyph
    row 15 - k; characters 1-16 at bytes 2-33)."""
    from stbuild import pack160a
    pages = [[0] * (2 + 2 * NDIG) for _ in range(16)]
    for d, idx in enumerate(A.hud.glyphs):
        ci = 2 + 2 * d
        for row in range(16):
            pages[15 - row][ci:ci + 2] = pack160a(idx[row])
    return pages


def assemble_builder(A, gen_equates):
    """src/levelbuild.asm with its tables: (bank 6's bytes, symbols)."""
    import asm
    eq, tabs = builder_lines(A, gen_equates)
    src = eq + (ROOT / "src" / "levelbuild.asm").read_text().splitlines() + tabs
    a = asm.Assembler()
    code = bytes(a.assemble(src))
    assert len(code) <= 0x4000, f"the builder's bank is {len(code)} bytes"
    return code, a.sym


def reference(R, sprites):
    """What the per-level build took from the original's level (stbuild before the
    builder): the logic map, the push blocks, the enemies, the still sprites' parts
    (x, y, sprite, part) and the start."""
    import budget
    lmap = [[0] * W for _ in range(H)]
    for i in R.inst.values():
        if i.x % 16 or i.y % 16:
            continue
        cx, cy = int(i.x) // 16, int(i.y) // 16
        if not (0 <= cx < W and 0 <= cy < H):
            continue
        an = R.anc[i.object_index]
        if R.res["oSolid"] in an and R.res["oMoveableSolid"] not in an:
            lmap[cy][cx] |= 1
        if R.res["oLadder"] in an:
            lmap[cy][cx] |= 2
        if R.res["oPlatform"] in an:
            lmap[cy][cx] |= 4
        if R.res["oExit"] in an:
            lmap[cy][cx] |= 8
        if i.object_index == R.res["oSpikes"]:
            lmap[cy][cx] |= 16
    _, spr, _, _ = budget.analyse(R)
    pb = [(int(o["x"]), int(o["y"])) for o in spr if o["name"] == "oPushBlock"]
    table = []
    for o in spr:
        if o["name"] in ENEMY_TYPES or o["name"] in ("oPushBlock", "oPlayer1"):
            continue
        for pi in range(-(-int(o["h"]) // 16)):
            table.append((int(o["x"] // 2), int(o["y"]) + 16 * pi, o["spr"], pi))
    table.sort(key=lambda t: t[1])
    ens = []
    for i in sorted(R.inst.values(), key=lambda i: i.id):
        if R.res["oEnemy"] in R.anc[i.object_index]:
            ens.append((R.objs[i.object_index]["name"], int(i.x), int(i.y),
                        int(round(getattr(i, "xVel", 0) * 256)) & 0xFFFF,
                        int(getattr(i, "facing", 0))))
    ent = [i for i in R.inst.values() if R.objs[i.object_index]["name"] == "oEntrance"]
    ex, ey = (int(ent[0].x), int(ent[0].y)) if ent else (16, 16)
    return lmap, pb, table, ens, (ex + 8, ey + 8)


def main():
    import budget
    import levelgen
    import area
    ap = argparse.ArgumentParser()
    ap.add_argument("--levels", default="1-4")
    ap.add_argument("--seeds", type=int, default=10)
    a = ap.parse_args()
    lo, hi = (int(v) for v in a.levels.split("-")) if "-" in a.levels else (int(a.levels),) * 2
    info = objinfo()
    anc = ancestry()
    A = area.Area()
    bad = 0
    n = 0
    most = 0
    for lv in range(lo, hi + 1):
        for k in range(a.seeds):
            seed = (0x12345678 + k * 0x9E3779B9) & 0xFFFFFFFF or 1
            R = levelgen.generate(str(DUMP), lv, 0, cart_seed=seed, no_dark=(k % 2 == 0))
            want, _, _, _ = budget.analyse(R)
            G = from_twin(R)
            got = cells(G, info)
            n += 1
            msg = []
            diff = sorted(c for c in set(want) | set(got) if want.get(c) != got.get(c))
            if diff:
                msg.append(f"{len(diff)} cells differ; first "
                           + "; ".join(f"{c}: {want.get(c)} / {got.get(c)}" for c in diff[:2]))
            L = level(G, A, info, anc)
            most = max(most, L.nchars)
            lm, pb, tb, ens, st = reference(R, A.sprites)
            if L.lmap != lm:
                msg.append("logic map differs")
            if L.pblocks != pb:
                msg.append(f"push blocks differ: {L.pblocks[:3]} / {pb[:3]}")
            gt = [(t[0], t[1]) for t in L.table]
            if gt != [(t[0], t[1]) for t in tb]:
                msg.append(f"still sprites differ: {len(gt)} / {len(tb)}")
            ge = [(e["x"], e["y"], e["vx"], e["f"]) for e in L.enemies]
            if os.environ.get("SPL_CRIME") and ens and ens[-1][0] == "oShopkeeper":
                ens.pop()             # (the exit's, for a criminal: the level's start makes him)
            if ge != [e[1:] for e in ens]:
                msg.append(f"enemies differ: {ge[:3]} / {ens[:3]}")
            if L.start[:2] != st:
                msg.append(f"start differs: {L.start[:2]} / {st}")
            tw = [(int(i.x), int(i.y), TREASURES.index(R.objs[i.object_index]["name"]))
                  for i in sorted(R.inst.values(), key=lambda i: i.id)
                  if R.objs[i.object_index]["name"] in TREASURES]
            if sorted(L.treasures, key=lambda t: t[3]) != [v + (k,) for k, v in enumerate(tw)]:
                msg.append(f"treasures differ: {L.treasures[:3]} / {tw[:3]}")
            if msg:
                bad += 1
                print(f"level {lv} seed {seed:#010x}: " + "; ".join(msg))
    print(f"{n - bad} of {n} levels: every cell's stack and every table the same "
          f"(characters: at most {most} of 83)")


if __name__ == "__main__":
    main()
