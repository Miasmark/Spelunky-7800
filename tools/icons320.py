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


# ---- the room's people (G3-9d): each of the original's colours given one of the four by
# hand, '#' black; where a pair's two lit pixels differ, the earlier letter of the order wins
FOLK_PAL = [0x29, 0x3D, 0x34, 0x1C]      # palettes 4-7: T tan, K skin, R red, Y yellow
_PLAYER = {(200, 122, 44): "T", (142, 89, 37): "R", (237, 175, 56): "Y", (255, 216, 181): "K",
           (227, 166, 136): "K", (255, 255, 255): "K", (237, 28, 36): "K", (255, 0, 0): "K",
           (115, 115, 115): "T", (75, 75, 75): "T"}
# the damsel (sDamselLeft is her kiss's frame 0; its frames 2-6 are one drawing) and the
# heart, drawn by hand: her lips clear of the dress, her hair yellow
_KISS = {0: (0,), 1: (1,), 3: (2, 3, 4, 5, 6), 7: (7,), 8: (8,), 9: (9,)}
_FACE = {
    0: ["....#######.....",
        "...#YYYYYYY#....",
        "..#YYYYYYYYY#...",
        "..#YTTTTTTTTT#..",
        "..#TKKKKKKTTT#..",
        "...###KK##YY#...",
        "...#K#KK#KYY#...",
        "..#KKKRRKKYYT#..",
        "..##KKKKKKYYT#.."],
    1: ["...#######......",
        "..#YYYYYYY#.....",
        ".#YYYYYYYYT#....",
        ".#YYTTTTTTTT#...",
        ".#TTKKKKKKTT#...",
        "..###KK##YY#....",
        "..#KRRKKYYY#....",
        ".#KKRRKKYYT#....",
        ".##KKKKKYYT#...."],
    3: ["..#######.......",
        ".#YYYYYYY#......",
        "#YYYYYYYYY#.....",
        "#YTTTTTTTTT#....",
        "#TKKKKKKTTT#....",
        ".###KK##YY#.....",
        ".#RRRRKKYY#.....",
        "#KRR#RKKYYT#....",
        "#KRRRRKKYYT#...."],
    7: ["...#YYYYYYY#....",
        "..#YYYYYYYYY#...",
        "..#YTTTTTTTTT#..",
        "..#TKKKKKKTTT#..",
        "...###KK##YY#...",
        ".K.#KKRRKKYY#...",
        "..#KK###KKYYT#..",
        "K.#KK###KKYYT#..",
        "....##KKKK####.."],
    8: ["....#YYYYYYY#...",
        "...#YYYYYYYYT#..",
        "...#YYTTTTTTTT#.",
        "...#TTKKKKKKTT#.",
        "....###KK##YY#..",
        "....#KRRKKYYY#..",
        "...#KK##KKKKYY#.",
        ".K.#KK##KKKKYY#.",
        "K...##KKKK####.."],
}
_FACE[9] = _FACE[8][:7] + ["...#KK##KKKKYY#.", ".K..##KKKK####.."]
_BODY = {
    0: ["...##RKKRRR##...",
        "...#RRKKRRK#....",
        "...#K#RRRRK#....",
        "....##RRRR#.....",
        ".....#RRRR#.....",
        ".....#K#.K#.....",
        "......#..##....."],
    1: ["..##KKKKRR#.....",
        "..#KRRKKRRK#....",
        "...#K#RRRRK#....",
        "....##RRRR#.....",
        ".....#RRRR#.....",
        ".....#K#.K#.....",
        "......#..##....."],
    2: ["...##RKKRRR##...",
        "...#RRKKRRK#....",
        "K..#K#RRRRK#....",
        "....##RRRR#.....",
        ".....#RRRR#.....",
        ".....#K#.K#.....",
        "......#..##....."],
}
_LEAN = {3: 1, 9: 2}
_E = ["." * 16]
HEARTS = [_E * 3 + ["....##...##.....",
                    "...#RR#.#RR#....",
                    "..#RRRR#RRRR#...",
                    "..#RKKRRRRRR#...",
                    "..#RRRRRRRRR#...",
                    "..#RRRRRRRRR#...",
                    "...#RRRRRRR#....",
                    "....#RRRRR#.....",
                    ".....#RRR#......",
                    "......#R#.......",
                    ".......#........"] + _E * 2,
          _E * 4 + [".....##.##......",
                    "....#RR#RR#.....",
                    "...#RRRRRRR#....",
                    "...#KKRRRRR#....",
                    "...#RRRRRRR#....",
                    "....#RRRRR#.....",
                    ".....#RRR#......",
                    "......#R#.......",
                    ".......#........"] + _E * 3]


def folk(name, frame, a):
    """a frame (RGBA, as it is shown) -> rows of letters, as ICONS"""
    if name in ("sDamselLeft", "sDamselKissL"):
        f = [k for k, v in _KISS.items() if frame in v][0] if name == "sDamselKissL" else 0
        return _FACE[f] + _BODY[_LEAN.get(f, 0)]
    if name == "sSmoochHeart":
        return HEARTS[frame]
    cols, order = (_PLAYER, "YKTR")
    rows = []
    for y, r in enumerate(a):
        out = ["." if p[3] <= 127 else cols.get(tuple(int(v) for v in p[:3]), "#") for p in r]
        if y < 11:                                   # (the greys up here are his eyes)
            out = ["#" if c == "T" and int(p[0]) == int(p[2]) else c for c, p in zip(out, r)]
        if y < 5 and name != "sPExit":               # (his hat's dark brown, inside its edge)
            out = ["R" if tuple(int(v) for v in p[:3]) == (99, 47, 29) and 0 < x < 15
                   and out[x - 1] not in ".#" and "." not in out[x + 1] else c
                   for x, (c, p) in enumerate(zip(out, r))]
        for x in range(0, len(out), 2):
            pr = out[x:x + 2]
            if all(c not in ".#" for c in pr) and pr[0] != pr[1]:
                out[x:x + 2] = [min(pr, key=order.index)] * 2
        rows.append("".join(out))
    return rows


def check_rows(name, rows):
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), (name, len(rows), [len(r) for r in rows])
    for y, r in enumerate(rows):
        for x in range(0, 16, 2):
            assert r[x] in ".#" or r[x + 1] in ".#" or r[x] == r[x + 1], f"{name} row {y} column {x}: {r}"


for _f in range(10):
    check_rows(f"kiss {_f}", folk("sDamselKissL", _f, None))
for _h in HEARTS:
    check_rows("heart", _h)
