"""The transition room's picture in 320C (G3-9d): rTransition1's bricks, box, tunnel and
doors, and the people (icons320.folk), as columns for MARIA's pages $B0-$BF and $F0-$FF,
and the display lists that show them.

Those 32 pages are holes in every zone of play (16-line holey zones: she reads none of
$9000-$9FFF, $B000-$BFFF, $D000-$DFFF, $F000-$FFFF there); the room's zones have no holes.
$B0's are in the window, the same in every bank as the rest of it.

The look is the user's choice (docs/FINDINGS.md G3-9d): 4 colours for the room (white or
the wall's grey, three browns), 4 for the people. A colour a pixel pair.
"""
import numpy as np
from PIL import Image

import icons320

WALL = [0x0F, 0x12, 0x23, 0x1A]          # palettes 0-3 of the room's lines: the first is
GREY = 0x03                              #   white (the box, the text), grey in the tunnel
# the bricks as one visit to rTransition1 rolled them (oBrick's create is random)
GRID = ["bb2bg2bbbbbbGbbbbbgb", "bbbbgbbbbggbbbbb2Gbb", "bbddddddddddddddddbb",
        "Gb................b2", "b2................gb", "bb................bb",
        "bb................22", "bb................bb", "2bUUUUUUUUUUUUUUUUb2",
        "Gb................gb", "bg................b2", "bb................bb",
        "Gguuuuuuuuuuuuuuuugb", "bGb2bbGgbbbbGbbbbbb2", "bbbbgbbbGGbggbbgbbbb"]
BRICKS = {"b": "sBrick", "2": "sBrick2", "g": "sBrickGold", "G": "sBrickGoldBig",
          "u": "sCaveUp", "U": "sCaveUp2", "d": "sBrickDown"}


def original(dump):
    """the room's picture without its people and text: 240 x 320 x 3"""
    cv = np.zeros((240, 320, 3))
    bg = np.asarray(Image.open(dump / "backgrounds" / "bgCave.png").convert("RGB")).astype(float)
    cv[:] = np.tile(bg, (4, 5, 1))[:240, :320]

    def put(im, x, y):
        a = np.asarray(im.convert("RGBA")).astype(float)
        h, w = min(a.shape[0], 240 - y), a.shape[1]
        m = a[:h, :, 3] > 127
        cv[y:y + h, x:x + w][m] = a[:h, :, :3][m]

    def spr(n):
        return Image.open(dump / "sprites" / f"{n}_0.png")
    put(spr("sEntrance"), 32, 176)
    put(spr("sExit"), 272, 176)
    for r, row in enumerate(GRID):
        for c, k in enumerate(row):
            if k != ".":
                put(spr(BRICKS[k]), 16 * c, 16 * r)
    cv[48:128, 32:288] = 0
    for k in range(16):
        put(spr("sMenuTop"), 32 + 16 * k, 32)
        put(spr("sMenuBottom"), 32 + 16 * k, 128)
    for y in range(48, 128, 16):
        put(spr("sMenuLeft"), 16, y)
        put(spr("sMenuRight"), 288, y)
    for n, x, y in (("LL", 16, 128), ("LR", 288, 128), ("UL", 16, 32), ("UR", 288, 32)):
        put(spr("sMenu" + n), x, y)
    top = Image.open(dump / "backgrounds" / "bgCaveTop.png")
    for k in range(16):
        put(top.crop((0, 0, 16, 16) if k % 3 else (16, 0, 32, 16)), 32 + 16 * k, 176)
    return cv


def letters(dump, ntsc):
    """-> 240 rows of 320: '.' off, 0-3 lit in that colour of the room's four"""
    o = original(dump)
    out = np.full((240, 320), -1)
    browns = np.array([ntsc[c] for c in WALL[1:]])

    def lit(y0, y1, x0, x1, thr, src=None, grey=False, over=False):
        s = o if src is None else src
        for y in range(y0, y1):
            for x in range(x0, x1, 2):
                p = s[y, x:x + 2]
                on = p.max(axis=1) >= thr
                if over and not on.any():
                    continue
                c = 0
                if on.any() and not grey:
                    c = 1 + int(((browns - p[on].mean(axis=0)) ** 2).sum(1).argmin())
                out[y, x:x + 2] = np.where(on, c, -1)
    lit(0, 240, 0, 320, 45)
    lit(144, 192, 32, 288, 26, grey=True)             # the back wall
    lit(176, 192, 32, 48, 30, grey=True)              # the doors
    lit(176, 192, 272, 288, 30, grey=True)
    f = np.where((o[:, :, :1] > o[:, :, 2:3] + 20), o, 0)
    lit(186, 192, 32, 288, 45, src=f, over=True)      # the floor's stones before them
    white = o[32:144, 16:304].min(axis=2) > 170       # the box: black, its white line
    out[37:131, 18:302] = -1
    box = out[32:144, 16:304]
    for y, x in zip(*np.nonzero(white)):
        q = x ^ 1                                     # (its pair's other pixel: off unless
        if not white[y, q]:                           #   white too)
            box[y, q] = -1
        box[y, x] = 0
    # the darkest brown is the tunnel man's blue on lines 136-199: the next brown there
    b = out[136:200]
    b[b == 1] = 2
    # the palettes change on lines 90 and 91 (nmi_tn): no brick beside the box there
    for y in (90, 91):
        side = out[y]
        side[side > 0] = -1
    return out


def column_bytes(rows):
    """16 lines of 4k pixels (ints: -1 off, 0-3) -> k columns of 16 bytes, top line first"""
    cols = []
    for x in range(0, len(rows[0]), 4):
        col = []
        for r in rows:
            b = 0
            for i in range(4):
                v = int(r[x + i])
                if v >= 0:
                    b |= (0x80 >> i) | v << (0 if i > 1 else 2)
            col.append(b)
        cols.append(tuple(col))
    return cols


class Blocks:
    """runs of columns in two blocks of 16 pages ($B0, $F0), a run found again if there"""

    def __init__(self):
        self.b = {0xB0: [], 0xF0: []}

    def add(self, cols):
        n = len(cols)
        for pg, have in self.b.items():
            for k in range(len(have) - n + 1):
                if have[k:k + n] == cols:
                    return k, pg
        for pg, have in self.b.items():
            if len(have) + n <= 256:
                have += cols
                return len(have) - n, pg
        raise AssertionError("the transition room's art is over 512 columns")

    def image(self, pg):
        out = bytearray(4096)
        for c, col in enumerate(self.b[pg]):
            for line, v in enumerate(col):
                out[(15 - line) * 256 + c] = v        # (the zone's offset counts down)
        return bytes(out)


# the tunnel man, drawn by hand from sTunnelManLeft: g grey, U blue, b brown; K his teeth
# (the people's skin: a second header)
TUNNEL_BLUE = 0x95
TUNNELMAN = ["....#g#g#g#.....",
             "...g#g#g#g#g....",
             "...#g#g#g#g##...",
             "...##########...",
             "...#bbbb##b##...",
             "..####bb##b###..",
             "..#bbbbbbbb###..",
             "...bKKKKbb#b#...",
             "....#bbbb#b##...",
             "...##UU##UU###..",
             "..bb#UUUUUU#bb..",
             "..bb#UUUUUU#bb..",
             "..#b#UUUUUU#b#..",
             "....UUUUUUUU....",
             "....UUU##UUU....",
             "....ggg##ggg...."]
# his talk (oTransition's draw)
TALK = [("HEY", "HEY THERE! I'M THE TUNNEL MAN!"), ("DIG", "I DIG SHORTCUTS."),
        ("CAN", "CAN YOU LEND ME A LITTLE MONEY?"), ("NEED", "I NEED $"),
        ("FOR", " FOR A NEW SHORTCUT."), ("DON", "DONATE: "),
        ("A3", "THANKS! YOU WON'T REGRET IT!"), ("A4", "I'LL NEVER GET THIS SHORTCUT BUILT!"),
        ("A5", "ONE SHORTCUT, COMING UP!")]


def talk(at):
    """his strings from the address at -> (the glyph codes, each ended by $FF; the addresses)"""
    out, eq = bytearray(), {}
    for n, s in TALK:
        eq["TMS_" + n] = at + len(out)
        out += bytes(ord(c) - 32 for c in s) + b"\xFF"
    return bytes(out), eq


SETS = [("sRunLeft", range(6), True), ("sStandLeft", range(1), True), ("sPExit", range(16), True),
        ("sDamselKissL", range(10), False)]
LISTS, DLL = 0x1A00, 0x1800
# Kali's ball and its four links in the room, a picture for each distance he can be from it
# (TNPX units, 2 pixels: 0-17), in MARIA's $5000 from column BALL_C0 (src/ball.asm kb_rst)
BALL_C0, BALL_N = 16, 18


def ball_images(dump):
    """-> (each picture's first column, its columns, the lines 185-190 of all of them in a
    row, the lines 183-184 of the ball's three columns). Its left edge: the ball's x - 6."""
    def art(n):                                    # '.' off, 0 the grey, 1 the light grey; the
        im = np.asarray(Image.open(dump / "sprites" / f"{n}_0.png").convert("RGBA")).astype(int)
        v = im[:, :, :3].mean(axis=2)              #   black outline -2: off over the ball too
        return np.where(im[:, :, 3] < 128, -1, np.where(v < 16, -2, np.where(v < 112, 0, 1)))
    ball, link = art("sBall"), art("sChain")
    starts, widths, rows, tops = [], [], [[] for _ in range(6)], None
    for d in range(BALL_N):
        w = (2 * d + 9 + 3) // 4                   # (to the last link's right edge, x + 2)
        cv = np.full((16, 4 * w), -1)              # lines 176-191

        def put(a, x, y):
            for r, c in zip(*np.nonzero(a != -1)):
                cv[y + r - 176, x + c + 6] = a[r, c]
        put(ball, -8, 186 - 10)
        for k in range(1, 5):                      # (in front of it, the last in front)
            put(link, d * k // 2 - 8, (186 * 4 - 2 * k) // 4 - 8)
        for y in range(16):                        # a colour a pair: light if either is
            for x in range(0, 4 * w, 2):
                q = cv[y, x:x + 2]
                cv[y, x:x + 2] = np.where(q >= 0, q.max(), -1)
        cols = column_bytes(cv)
        starts.append(BALL_C0 + sum(widths))
        widths.append(w)
        for k in range(6):
            rows[k] += [c[9 + k] for c in cols]
        top = [[c[k] for c in cols[:3]] for k in range(16)]
        assert not any(map(any, top[:7])) and not any(top[15]), d
        assert not any(c[k] for c in cols[3:] for k in (*range(9), 15)), d
        assert tops in (None, top[7:9]), d
        tops = top[7:9]
    assert len(rows[0]) <= 128 and BALL_C0 + len(rows[0]) <= 0xD6
    return starts, widths, bytes(sum(rows, [])), bytes(sum(tops, []))


BLANK = 0x1880


def build(dump, ntsc):
    """-> (the blocks' images, the lists' image, the DLL's, the frames' (column, page), the
    offsets of the moving headers, the heart's bytes)"""
    pic = letters(dump, ntsc)
    B = Blocks()

    def strip(y, x0, x1):
        return B.add(column_bytes(pic[y:y + 16, x0:x1]))
    key = "TKRY"
    frames = []
    for n, fs, flip in SETS:
        for f in fs:
            im = Image.open(dump / "sprites" / f"{n}_{f}.png").convert("RGBA")
            if flip:
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            rows = icons320.folk(n, f, np.asarray(im))
            frames.append(B.add(column_bytes([[key.find(ch) for ch in r] for r in rows])))
    tm = B.add(column_bytes([["gUb".find(ch) for ch in r] for r in TUNNELMAN]))
    tk = B.add(column_bytes([[1 if ch == "K" else -1 for ch in r[4:8]] for r in TUNNELMAN]))
    hearts = b""
    for h in icons320.HEARTS:                          # (16 lines of 4 bytes, top first)
        cols = column_bytes([[key.find(ch) for ch in r] for r in h])
        hearts += bytes(c[line] for line in range(16) for c in cols)

    lists, dll, at = bytearray(), bytearray([0x0F, BLANK >> 8, BLANK & 255,
                                             0x08, BLANK >> 8, BLANK & 255]), {}

    def head(col, page, pal, w, x):                    # a 5-byte header, 320C, direct
        return [col, 0xC0, page, pal << 5 | (32 - w) & 31, x // 2]

    def head4(col, page, pal, w, x):                   # a 4-byte one (the mode stays: 320C)
        return [col, pal << 5 | (32 - w) & 31, page, x // 2]

    def art(top, y, h, x0, x1, pal=0, at_x=None):
        """columns x0-x1 of the picture's 16 lines from top, in a zone at y of h lines"""
        c, pg = strip(top, x0, x1)
        return head(c, pg + 15 - (y - top) - (h - 1), pal, (x1 - x0) // 4, x0 if at_x is None else at_x)

    def wide(top, y, h, step):
        """a line across the screen: two bricks, 256 pixels a step at a time, two bricks"""
        out = art(top, y, h, 0, 32) + art(top, y, h, 288, 320)
        for x in range(32, 288, step):
            out += art(top, y, h, x, x + step)
        return out

    def sides(y, h, pal=0):
        top = y - y % 16
        return art(top, y, h, 0, 20, pal) + art(top, y, h, 300, 320, pal)

    def text(k, n=31, x=32, pal=0):
        return [32 * k, 0x60, 0x19, pal << 5 | (32 - n), x // 2]

    def icons(z, base, pal):
        return [48 * z, 0xC0, base, pal << 5 | 8, 44, 48 * z + 24, 0xC0, base, pal << 5 | 8, 92]

    def heart(z):                                      # MARIA's RAM $5000, 4 columns a zone
        return head(4 * z, 0x50, 4, 4, 168)

    def zone(y, h, body, dli=False):
        nonlocal lists
        a = LISTS + len(lists)
        dll.extend([(0x80 if dli else 0) | (h - 1), a >> 8, a & 255])
        lists += bytes(body) + b"\0\0"
        return a
    zone(32, 16, wide(32, 32, 16, 64))
    zone(48, 8, sides(48, 8) + text(0, pal=4))
    zone(56, 8, sides(56, 8))
    zone(64, 8, sides(64, 8) + text(1))
    zone(72, 3, sides(72, 3))
    zone(75, 5, sides(75, 5) + icons(0, 0x40, 4), True)
    zone(80, 8, sides(80, 8) + text(2, 12) + icons(1, 0x40, 4))
    zone(88, 3, sides(88, 3) + icons(2, 0x45, 4))
    zone(91, 5, sides(91, 5, 4) + icons(2, 0x40, 0))
    zone(96, 8, sides(96, 8, 4) + text(3, 12) + icons(3, 0x40, 0))
    zone(104, 8, sides(104, 8, 4) + icons(4, 0x40, 0))
    zone(112, 8, sides(112, 8) + text(4), True)
    zone(120, 8, sides(120, 8))
    zone(128, 8, wide(128, 128, 8, 64))
    # (the grey's DLI 8 lines early: after a wide line's DMA its store takes over a line;
    # nothing on these lines is white)
    zone(136, 8, wide(128, 136, 8, 64) + heart(0), True)
    zone(144, 16, wide(144, 144, 16, 64) + heart(1))
    zone(160, 16, wide(160, 160, 16, 64) + heart(2))
    # (this zone is the busy one: three runs across it and 4-byte headers, 416 of MARIA's
    # 430 cycles a line; 8 a header, 10 a 5-byte one, 3 a byte, 16 the line's)
    room = sum((art(176, 176, 16, a, b) for a, b in ((0, 128), (128, 256), (256, 320))), [])
    # (the tunnel man off the screen till he is there: tm_new; the ball: kb_rs)
    a = zone(176, 16, room + head4(*tm, 0, 4, 336) + head4(*tk, 4, 1, 336) + head4(*frames[23], 4, 4, 176)
             + head4(*frames[0], 4, 4, 32) + head4(12, 0x50, 4, 4, 168)
             + head4(BALL_C0, 0x50, 0, 11, 336)) + len(room)
    at["TNLTM"], at["TNLDM"], at["TNLPL"], at["TNLBL"] = a, a + 8, a + 12, a + 20
    zone(192, 8, wide(192, 192, 8, 64))
    at["TNDLT"] = len(dll)
    zone(200, 8, wide(192, 200, 8, 64), True)
    floor = [(0, 128), (128, 256), (256, 320)]
    zone(208, 8, sum((art(208, 208, 8, a, b) for a, b in floor), []))
    zone(216, 8, sum((art(208, 216, 8, a, b) for a, b in floor), []) + text(5, 8, 128))
    # the three rows' other lists, for the tunnel man's talk: the outer bricks and two texts
    # (tm_text fills them in), all in one page
    if (len(lists) & 0xFF) + 66 > 256:
        lists += bytes(-len(lists) & 0xFF)
    at["TNLT"] = LISTS + len(lists) + 10
    for y in (200, 208, 216):
        lists += bytes(art(y - y % 16, y, 8, 0, 16) + art(y - y % 16, y, 8, 304, 320)
                       + [0, 0x60, 0x19, 0, 0] * 2) + b"\0\0"
    dll.extend([0x8F, BLANK >> 8, BLANK & 255, 0x09, BLANK >> 8, BLANK & 255])
    lines = sum((dll[k] & 15) + 1 for k in range(0, len(dll), 3))
    assert lines == 25 + 192 + 26, lines
    assert len(lists) <= 0x300 and len(dll) <= 0x80, (len(lists), len(dll))
    return B, bytes(lists), bytes(dll), frames, at, hearts
