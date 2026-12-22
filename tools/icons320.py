"""The level-complete screen's icons drawn by hand in 320C (G3-9c): a colour a pixel pair.

Each icon: rows of pixels, '.' see-through, '#' black, a letter lit in that colour. Both
lit pixels of a pair (columns 0-1, 2-3, ...) share one colour: check() says where not.
The loot's row: G gold, E green, S blue, R red. The kills': W white, T tan, L green,
P purple. The others are converted from the original's sprites (build time).
"""

_GEM = [".CC.", "CCC#", "CC##", ".C#."]
_BIG = ["..#CC#..",
        ".#CCCC#.",
        "#CCC##C#",
        "CCCC##CC",
        "#CCCCC##",
        ".#CCC##.",
        "..#C##..",
        "...##..."]


def _in(rows, c):
    return [r.replace("C", c) for r in rows]


def _mirror(top, rows, h):
    w = 2 * len(rows[0])
    out = [r + r[::-1] for r in rows]
    return ["." * w] * top + out + ["." * w] * (h - top - len(out))


ICONS = {
    "sEmerald": _in(_GEM, "E"), "sSapphire": _in(_GEM, "S"), "sRuby": _in(_GEM, "R"),
    "sGoldChunk": [".GG.", "GGG#", "GGR#", ".RR."],
    "sEmeraldBig": _in(_BIG, "E"), "sSapphireBig": _in(_BIG, "S"), "sRubyBig": _in(_BIG, "R"),
    "sGoldNugget": ["..#GG#..",
                    ".#GGGG#.",
                    "#GGGGGG#",
                    "GGGG#GRR",
                    "GGG#GGRR",
                    "#GG#GGR#",
                    ".#GGRRR#",
                    "..##RR#."],
    "sDamselLeft": ["....#######.....",
                    "...#GGGGGGG#....",
                    "..#GGGGGGGGG#...",
                    "..GGRRRRRRGGGG..",
                    "..G#GG#GG#G#GG..",
                    "..G#GG#GG#G#GG..",
                    "..G#GGGGGGG#GG..",
                    "..GG#GRRG##GGG..",
                    "...G##GGGG##GG..",
                    "....##RRRR##G...",
                    "....GGRRRRGG#...",
                    "....G#RRRR#G#...",
                    "....G#RRRR#G....",
                    ".....#RRRR#.....",
                    ".....#G##G#.....",
                    ".....#GG#GG....."],
    "sDamselLeftIco": ["....#######.....",
                       "...#WWWWWWW#....",
                       "..#WWWWWWWWW#...",
                       "..WW#TTTTTWWWW..",
                       "..W#TT#TT#T#WW..",
                       "..W#TT#TT#T#WW..",
                       "..WWTTTTTTTTWW..",
                       "..WWTT##TT#WWW..",
                       "...W##TTTT##WW..",
                       "....##PPPP##W...",
                       "....TTPPPPTT#...",
                       "....T#PPPP#T#...",
                       "....T#PPPP#T....",
                       ".....#PPPP#.....",
                       ".....#T##T#.....",
                       ".....#WW#WW....."],
    "sShopLeftIco": ["................",
                     ".....#TTTT##....",
                     "....#TTTTT#W#...",
                     "....TTTTTT#WW#..",
                     "....T##T###WW#..",
                     "....TT#TT#TT#W..",
                     "....TTTTTTTT#W..",
                     "....WW##WWWW#...",
                     ".....WWWWWW#....",
                     "......#WW##.....",
                     "....#WWWWWW##...",
                     "..TT#WWWWWW#TT..",
                     "..TT########TT..",
                     "...T#WWWWWW#T...",
                     "....##TT##TT#...",
                     "....#TT##TT##..."],
    "sGiantSpiderDisp": _mirror(8, ["..........######",
                                    "........##PPPPPP",
                                    "....####PPPPPPPP",
                                    "..##WWW#PPPP##PP",
                                    ".#WW##W#PPPPPPPP",
                                    ".WW#WWW##PPPPPPP",
                                    "#W##W##WW##PTTPP",
                                    "WW#WW#WW##PPTTPP",
                                    "W##W##W#WW##PPPP",
                                    "W#WW#WW#W#W##WW#",
                                    "W#W##W##W#W##WW#",
                                    "##W##W##W##W##W#",
                                    "..W#.WW#.W##....",
                                    "..WW#.WW#.......",
                                    "...W#..W#......."], 32),
}


def check():
    for n, rows in ICONS.items():
        assert len({len(r) for r in rows}) == 1 and len(rows[0]) % 2 == 0, (n, [len(r) for r in rows])
        for y, r in enumerate(rows):
            for x in range(0, len(r), 2):
                a, b = r[x], r[x + 1]
                assert a in ".#" or b in ".#" or a == b, f"{n} row {y} columns {x}-{x + 1}: {a}{b}"


check()


# ---- the build's side: the conversion of the rest, and the tables for bank 0 ----
LOOT_PAL = [0x1C, 0xC8, 0x98, 0x36]      # palettes 4-7: G E S R
KILL_PAL = [0x0F, 0x39, 0xD9, 0x67]      # palettes 0-3: W T L P (0 is the text's white too)
BMX, BMY, BMW = 88, 72, 48               # the bitmap: its left, its top, bytes a line
# the counters' order (src/game.asm CNT): each one's icon; the loot's (0-12) at x 100 + 4 k,
# the kills' at 96 + 8 k
KINDS = ["sGoldChunk", "sGoldNugget", "sGoldBarDraw", "sGoldBarsDraw", "sEmerald", "sEmeraldBig",
         "sSapphire", "sSapphireBig", "sRuby", "sRubyBig", "sDamselLeft", "sScarabDisp",
         "sGoldIdolIco", "sBatLeft", "sSnakeLeft", "sSpider", "sSkeletonLeft", "sCavemanLeft",
         "sGiantSpiderDisp", "sShopLeftIco", "sDamselLeftIco"]


def convert(a, cols, key):
    """an RGBA sprite as rows of letters: a pixel lit from 0.45 of the sprite's own bright
    end (80 at most), else black; a pair's colour from its lit pixels' mean, the hue first"""
    import numpy as np
    a = np.asarray(a).astype(float)
    cols = np.asarray(cols, float)
    vis = a[a[:, :, 3] > 127][:, :3].max(axis=1)
    thr = min(80, 0.45 * np.percentile(vis, 90))
    rows = []
    for r in a:
        out = ""
        for x in range(0, len(r), 2):
            p = r[x:x + 2]
            op = p[:, 3] > 127
            on = op & (p[:, :3].max(axis=1) >= thr)
            ch = "#"
            if on.any():
                c = p[on][:, :3].mean(axis=0)
                d = ((cols / cols.max(axis=1, keepdims=True) - c / c.max()) ** 2).sum(1) * 65025 \
                    + 0.15 * ((cols - c) ** 2).sum(1)
                ch = key[int(d.argmin())]
            out += "".join("." if not op[k] else ch if on[k] else "#" for k in range(2))
        rows.append(out)
    return rows


def tables(sprites, info, ntsc):
    """-> (IKW, IKH, IKDX, IKDY, offsets, blob): for each kind its size (bytes, lines), its
    first byte's column less (x - BMX) >> 2, its first line less drawPosY, and where its
    planes start in the blob: the bytes kept (AND), then the bytes put (ORA)"""
    from PIL import Image
    w_, h_, dx_, dy_, off, blob = [], [], [], [], [], b""
    for k, n in enumerate(KINDS):
        kill = k >= 13
        key = "WTLP" if kill else "GESR"
        rows = ICONS.get(n) or convert(Image.open(sprites / f"{n}_0.png").convert("RGBA"),
                                       [ntsc[c] for c in (KILL_PAL if kill else LOOT_PAL)], key)
        ox, oy = info[n]["origin"]
        left = (96 if kill else 100) - ox - BMX
        s = left % 4
        dx = (left - s) // 4 - (((96 if kill else 100) - BMX) >> 2)
        rows = ["." * s + r for r in rows]
        rows = [r + "." * (-len(r) % 4) for r in rows]
        while set(rows[-1]) == {"."}:
            rows.pop()
        top = 0
        while set(rows[top]) == {"."}:
            top += 1
        rows = rows[top:]
        while all(r[:4] == "...." for r in rows):
            rows = [r[4:] for r in rows]
            dx += 1
        while all(r[-4:] == "...." for r in rows):
            rows = [r[:-4] for r in rows]
        keep, put = [], []
        for r in rows:
            for x in range(0, len(r), 4):
                m, d = 0xFF, 0
                for i, ch in enumerate(r[x:x + 4]):
                    if ch != ".":
                        m &= ~(0x80 >> i)
                    if ch in key:
                        sh = 0 if i > 1 else 2
                        d |= (0x80 >> i) | key.index(ch) << sh
                        m &= ~(3 << sh)
                keep.append(m & 0xFF)
                put.append(d)
        w_.append(len(rows[0]) // 4)
        h_.append(len(rows))
        dx_.append(dx)
        dy_.append(top - oy)
        off.append(len(blob))
        blob += bytes(keep) + bytes(put)
    return w_, h_, dx_, dy_, off, blob
