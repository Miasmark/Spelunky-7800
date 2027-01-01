"""An area's fixed art, made once at build time: what the cart's level builder composes a
level's characters from.

  python -I tools/area.py [--levels 1-4] [--seeds 10] [--preview build/area]

The terrain (the Mines):
- **the layer library:** every 16 x 16 layer a Mines cell can stack (each sprite part
  and background tile part `levelbuild.cells` can name), halved to 8 x 16;
- **two fixed palettes:** palette 0 the bricks' two browns and the veins' gold (as the
  per-level build chose them), palette 1 three colours from the stone layers, each
  layer's pixels weighted by how often the layer shows in levels (a census);
- **each layer quantized once, in its home palette:** the one that draws it closer
  (palette 1 only if its error is under `bias` x palette 0's; ladders always 0);
- **a stack's palette:** the one whose layers have the most opaque pixels (a ladder's
  forces palette 0);
- **composing:** far to near, each layer's colours moved into the stack's palette by a
  3-entry table (`XLAT`: the nearest of the other palette's colours), its opaque pixels
  over what is below. Colour 0 is clear.

What the cart keeps per layer: 16 rows x 2 bytes (160A), its home palette and its pull
(opaque pixels, 255 for a ladder). The rest of a character's making is table work.
"""
import argparse
import os
import json
import sys
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))

ROOT = Path(__file__).resolve().parent.parent
DUMP = ROOT / "build" / "gmk"
CENSUS = ROOT / "build" / "area" / "mines_census.json"
BIAS = 0.85
FORCE_P0 = ("sLadder",)          # a layer whose stack always takes palette 0
STONE = ("Ladder", "Web", "Spike", "Block", "Exit", "Entrance", "Altar", "Arrow",
         "Tiki", "Sign", "Push", "Smooth", "Ice", "Kali", "Dice")


def library():
    """Every layer key a Mines cell can stack, in a fixed order."""
    import levelbuild
    info = json.load(open(DUMP / "index.json"))["sprite_info"]
    oi = levelbuild.objinfo()
    sprites = []
    for k, name in levelbuild.KIND_OBJ.items():
        if name == "oPushBlock":
            continue
        if name == "oBrick":
            sprites += levelbuild.BRICK_SPR
        elif name == "oSign":
            sprites += levelbuild.SIGN_SPR
        elif name == "oSolid":
            sprites.append("sIceBlock")
        else:
            sprites.append(oi[name][0])
            if name.startswith("oArrowTrap"):
                sprites.append(oi[name + "Lit"][0])
    sprites += ["sWeb", "sKaliHead1", "sKaliHead2", "sKaliHead3"]
    keys = []
    for s in sprites:
        w, h = info[s]["size"]
        keys += [f"{s}#0@{ox},{oy}" for oy in range(0, h, 16) for ox in range(0, w, 16)]
    for bg, w, h in (("bgCaveTop", 32, 16), ("bgExtras", 64, 32), ("bgKaliBody", 64, 64),
                     ("bgTiki", 32, 64), ("bgTikiArms", 48, 32), ("bgDiceSign", 48, 32),
                     ("bgWanted", 32, 32)):
        keys += [f"{bg}@{ox},{oy}" for oy in range(0, h, 16) for ox in range(0, w, 16)]
    return keys


def census(levels=(1, 2, 3, 4), seeds=10, refresh=False):
    """How many cells show each layer, over levels made on the cart's random numbers."""
    if CENSUS.exists() and not refresh:
        return Counter(json.loads(CENSUS.read_text()))
    import levelbuild
    import levelgen
    info = levelbuild.objinfo()
    n = Counter()
    for lv in levels:
        for k in range(seeds):
            seed = (0x12345678 + k * 0x9E3779B9) & 0xFFFFFFFF or 1
            R = levelgen.generate(str(DUMP), lv, 0, cart_seed=seed, no_dark=(k % 2 == 0))
            for st in levelbuild.cells(levelbuild.from_twin(R), info).values():
                n.update(st)
    CENSUS.parent.mkdir(parents=True, exist_ok=True)
    CENSUS.write_text(json.dumps(n))
    return n


def wkmeans(pixels, weights, k, iters=30, seed=1):
    """k-means with a weight per pixel."""
    pixels = np.asarray(pixels, dtype=float)
    w = np.asarray(weights, dtype=float)
    rng = np.random.default_rng(seed)
    cent = pixels[rng.choice(len(pixels), size=k, replace=False, p=w / w.sum())]
    for _ in range(iters):
        lab = ((pixels[:, None, :] - cent[None]) ** 2).sum(axis=2).argmin(axis=1)
        for j in range(k):
            m = lab == j
            if m.any():
                cent[j] = (pixels[m] * w[m, None]).sum(axis=0) / w[m].sum()
    return cent


class Terrain:
    """The area's terrain art: palettes, the layers in their home palettes, XLAT."""

    def __init__(self, bias=BIAS, force=FORCE_P0):
        import cellcolours
        from stbuild import NTSC, halve, kmeans, nearest7800, quantize
        self.keys = library()
        cache = {}
        self.rgba = {k: halve(cellcolours.load(DUMP, cache, k)) for k in self.keys}
        bgimg = np.asarray(Image.open(DUMP / "backgrounds" / "bgCave.png").convert("RGB"), float)
        self.bg = nearest7800(bgimg.reshape(-1, 3).mean(axis=0))
        bg_rgb = NTSC[self.bg]
        self.bg_rgb = bg_rgb

        def opaque_far(arr):
            p = arr[arr[:, :, 3] > 0][:, :3]
            return p[((p - bg_rgb) ** 2).sum(axis=1) > 30 ** 2] if len(p) else p
        # palette 0: as the per-level build made it (the bricks and the veins: no level in it)
        brick = np.vstack([opaque_far(self.rgba[k]) for k in ("sBrick#0@0,0", "sBrick2#0@0,0")])
        browns = [nearest7800(c, avoid=[self.bg]) for c in kmeans(brick, 2)]
        gpx = opaque_far(self.rgba["sBrickGold#0@0,0"])
        yellow = gpx[:, 0] + gpx[:, 1] - 2 * gpx[:, 2]
        gold = nearest7800(gpx[yellow >= np.percentile(yellow, 80)].mean(axis=0),
                           avoid=[self.bg] + browns)
        pal0 = sorted(browns + [gold], key=lambda c: NTSC[c].sum())
        # palette 1: the stone layers, each pixel weighted by how often its layer shows
        cn = census()
        px, wt = [], []
        for k in self.keys:
            if any(s in k for s in STONE) and cn.get(k, 0):
                p = opaque_far(self.rgba[k])
                px.append(p)
                wt.append(np.full(len(p), float(cn[k])))
        pal1 = sorted((nearest7800(c, avoid=[self.bg]) for c in wkmeans(np.vstack(px),
                                                                          np.concatenate(wt), 3)),
                      key=lambda c: NTSC[c].sum())
        self.pals = [pal0, pal1]
        prgb = [NTSC[p] for p in self.pals]
        # XLAT[a][b][i]: palette a's colour i as palette b's nearest (1-3; 0 stays clear)
        self.xlat = [[[0] + [1 + int(((prgb[b] - prgb[a][i - 1]) ** 2).sum(axis=1).argmin())
                             for i in (1, 2, 3)] for b in (0, 1)] for a in (0, 1)]
        self.home, self.idx, self.pull = {}, {}, {}
        for k in self.keys:
            i0, e0 = quantize(self.rgba[k], prgb[0], bg_rgb)
            i1, e1 = quantize(self.rgba[k], prgb[1], bg_rgb)
            h = 0 if (e0 <= e1 / bias or any(f in k for f in force)) else 1
            self.home[k] = h
            self.idx[k] = i0 if h == 0 else i1
            self.pull[k] = 255 if any(f in k for f in force) else int((self.idx[k] > 0).sum())
        # layers that show nothing: every pixel the background's once quantized
        self.empty = {k for k in self.keys if not (self.idx[k] > 0).any()}

    def visible(self, stack):
        """A stack less its clear layers (what the cart keeps of a cell)."""
        return tuple(k for k in stack if k not in self.empty)

    def palette_of(self, stack):
        if any(self.pull[k] == 255 for k in stack):
            return 0
        s = [0, 0]
        for k in stack:
            s[self.home[k]] += self.pull[k]
        return 0 if s[0] >= s[1] else 1

    def compose(self, stack):
        """A stack -> (palette, 16 x 8 indices), as the cart makes it."""
        p = self.palette_of(stack)
        out = np.zeros((16, 8), dtype=int)
        for k in stack:
            t = np.array(self.xlat[self.home[k]][p])[self.idx[k]]
            out[t > 0] = t[t > 0]
        return p, out

    def error(self, stack, p, idx):
        """Squared colour error of a made character against the original's composite."""
        import cellcolours
        from stbuild import NTSC, halve
        img = Image.new("RGBA", (16, 16))
        cache = {}
        for k in stack:
            img.alpha_composite(cellcolours.load(DUMP, cache, k))
        ref = halve(img)
        cols = np.vstack([self.bg_rgb[None], NTSC[self.pals[p]]])
        got = cols[idx]
        want = np.where(ref[:, :, 3:4] > 0, ref[:, :, :3], self.bg_rgb)
        return float(((got - want) ** 2).sum())


# the game's player: PFR 0 stand, 1 duck, 2-7 run, 8 jump, 9 fall, 10 look up, 11 hang,
# 12-17 climb, 18-23 stun and death; then the same facing right (mirrored). All in the
# stand frame's palette.
PLAYER = [("sStandLeft", 0), ("sDuckLeft", 0)] + [("sRunLeft", k) for k in range(6)] \
    + [("sJumpLeft", 0), ("sFallLeft", 0), ("sLookLeft", 0), ("sHangLeft", 0)] \
    + [("sClimbUp", k) for k in range(6)] \
    + [("sStunL", 0), ("sDieL", 0), ("sDieLBounce", 0), ("sDieLFall", 0), ("sDieLL", 0),
       ("sDieLR", 0)] + [("sAttackLeft", k) for k in range(11)]
SPR_BLOCKS = [0xC0, 0xE0]        # MARIA's fixed half: 16-line sprite blocks (holes $B0, $D0, $F0)
RAM_BLOCK = 0x60                 # MARIA's RAM: the area's block (copied from bank 4 at a load)
RAM_COLS = 214                   #   columns 0-213 (214-255: the character map's rows)
# the area's own: in the RAM block (the Mines' enemies, the arrows)
RAM_OBJS = ("oSnake", "oSpiderHang", "oGiantSpiderHang", "oScarab", "oCaveman")
RAM_NAMES = {"sArrowRot"}
# the caveman's sprites (src/mines.asm's sprite ids 0-7) and their frames
CAVE_SPRITES = [("sCavemanLeft", 1), ("sCavemanRunLeft", 4), ("sCavemanStunL", 5),
                ("sCavemanBounceL", 1), ("sCavemanFallL", 1), ("sCavemanDieLL", 1),
                ("sCavemanDieLR", 1), ("sCavemanDeadL", 1),
                ("sCavemanHeldL", 1), ("sCavemanDHeldL", 1)]   # (held: one frame each)
# the loose giant spider's frames (src/mines2.asm's GSF*): every other one of its flip,
# its walk, its jump, its crawl (its squirt drawn with its walk's); it never faces right
GSP_KEYS = ([("sGiantSpiderFlip", f) for f in (0, 2, 4, 6, 8)]
            + [("sGiantSpider", f) for f in range(4)] + [("sGiantSpiderJump", 0)]
            + [("sGiantSpiderCrawl", f) for f in range(4)])
# the treasure made in play (kinds 5-9: src/things.asm), each in a level treasure's palette
TR_MADE_KEYS = [(("sGoldChunk", 0), "sGoldBar"), (("sGoldNugget", 0), "sGoldBar"),
                (("sEmerald", 0), "sEmeraldBig"), (("sSapphire", 0), "sSapphireBig"),
                (("sRuby", 0), "sRubyBig")]
# an open chest (oPlayer1 line 834), in the chest's palette
CHEST_KEYS = [(("sChestOpen", 0), "sChest")]
# the scarab's other frames (its frame 0 is its thing's)
SCARAB_KEYS = [("sScarab", 1), ("sScarab", 2)]
# the snake's walk (sSnakeWalkL, 4 frames; mirrored facing right, as oEnemy draws it) and
# the bat's flight (sBatLeft, sBatRight: 3 each), in their things' palettes, in the fixed
# half's blocks (the user's choice, 2026-12-03: the RAM block has no room); src/mines2.asm
# an_look picks them (ANGLO: snake 0-7, bat 8-13, the dropped spider's flip 14-22 and
# walk 23-26 (oSpider: sSpiderFlip once, then sSpider; never mirrored), then the hanging
# bat's frame, 27)
ANIM_KEYS = ([(("sSnakeWalkL", f), "sSnakeLeft") for f in range(4)]
             + [(("sSnakeWalkL", f, "R"), "sSnakeLeft") for f in range(4)]
             + [(("sBatLeft", f), "sBatHang") for f in range(3)]
             + [(("sBatRight", f), "sBatHang") for f in range(3)]
             + [(("sSpiderFlip", f), "sSpiderHang") for f in range(9)]
             + [(("sSpider", f), "sSpiderHang") for f in range(4)])
# the bank window's block ($A000-$AFFF of MARIA's half): the same image in every bank 0-6
# (stbuild), so a switch at any moment changes nothing MARIA reads. Holey-16 zones read
# $9000-$9FFF and $B000-$BFFF as zeros, so a straddle below the block reads nothing.
WIN_BLOCK = 0xA0
# window block $80 ($8000-$8FFF of MARIA's half): the same image in every bank 0-6, as
# block $A0's. A straddle reads MARIA RAM pages $71-$7F below it, zero only in columns
# 0-213 (the character map's rows from 214), so only those are used (FINDINGS "Window
# $80's straddle test cart"; the Pocket's test passed 2026-12-19).
W80_BLOCK = 0x80
W80_COLS = 214
W80_OBJS = ("oBat",)              # its still frame (2 columns: room in $60 for the ghost)
# held items' left looks (each object's step while held: G1-10), in the right frame's
# palette; the bow's frame 0 only until its draw (G7)
W80_KEYS = [(("sKeyLeft", 0), "sKeyRight"), (("sMattockLeft", 0), "sMattockRight"),
            (("sWebCannonL", 0), "sWebCannonR"), (("sPistolLeft", 0), "sPistolRight"),
            (("sMacheteLeft", 0), "sMacheteRight"), (("sBowLeft", 0), "sBowRight")]
# the skeleton (G3-7; every frame: the user's choice): the rise's 0-5 (oFakeBones isn't
# mirrored), then facing left and right: the stand, the walk's 0-4; in the fake bones'
# palette (src/skeleton.asm's KRGLO and bank 1's SKGLO: this order)
SKEL_KEYS = ([(("sSkeletonCreateL", f), "sFakeBonesLeft") for f in range(6)]
             + [(((n, f, "R") if r else (n, f)), "sFakeBonesLeft") for r in (False, True)
                for n, f in [("sSkeletonLeft", 0)] + [("sSkeletonWalkLeft", k) for k in range(5)]])
# the jetpack worn (G5: src/equip.asm): facing left, and from the back (right: the item's)
W80_KEYS = W80_KEYS + SKEL_KEYS + [(("sJetpackLeft", 0), "sJetpackRight"),
                                   (("sJetpackBack", 0), "sJetpackRight")]
# the cape worn (oCape; in the order of src/equip.asm's CPGLO): still, open, moving, left
# then right; its back
CAPE_KEYS = ([("sCapeDL", 0), ("sCapeDR", 0)] + [(n, f) for n in ("sCapeUL", "sCapeUR")
             for f in range(2)] + [(n, f) for n in ("sCapeLeft", "sCapeRight") for f in range(5)]
             + [("sCapeBack", 0)])
W80_KEYS = W80_KEYS + [(k, "sCape") for k in CAPE_KEYS]
# the parachute (oParachute, oParaUsed; src/equip.asm's PRGLO): opening from its frame 1
# (0 is never drawn; 4 is sParachute's picture too), then used
PARA_KEYS = [("sParaOpen", f) for f in range(1, 5)] + [("sParaUsed", 0)]
W80_KEYS = W80_KEYS + [(k, "sParaPickup") for k in PARA_KEYS]
# the bow drawn (oBow's frames 1-3 by bowStrength; bank 3's bow_look): in the fixed blocks
BOW_KEYS = [((n, f), "sBowRight") for n in ("sBowLeft", "sBowRight") for f in range(1, 4)]
# the compass's arrows (scrDrawHUD; src/shopkeeper.asm's CMGLO), then the small ones, cut to
# the 8 pixels (a byte) that hold them
COMPASS_KEYS = [(f"sCompass{s}{d}", 0) for s in ("", "Small")
                for d in ("Down", "LL", "LR", "Left", "Right")]
COMPASS_CUT = {"sCompassSmallDown": 4, "sCompassSmallLL": 0, "sCompassSmallLR": 8,
               "sCompassSmallLeft": 0, "sCompassSmallRight": 8}
W80_KEYS = W80_KEYS + [(k, "sCompass") for k in COMPASS_KEYS]
# the machete swung (oMachetePre, oSlash; src/equip.asm's WGLO): its back swing, the slash's
# frames 1 and 2 (0 is never drawn; 2 in two parts), each facing, cut to what is drawn:
# the sprite, its frame, the cut's x and y, its width (16 high)
SLASH_CUT = {"sMachR": ("sMachetePreR", 0, 8, 0, 8), "sMachL": ("sMachetePreL", 0, 0, 0, 8),
             "sSlashR1": ("sSlashRight", 1, 4, 0, 24), "sSlashR2": ("sSlashRight", 2, 22, 8, 10),
             "sSlashR3": ("sSlashRight", 2, 22, 24, 10),
             "sSlashL1": ("sSlashLeft", 1, 4, 0, 24), "sSlashL2": ("sSlashLeft", 2, 0, 8, 10),
             "sSlashL3": ("sSlashLeft", 2, 0, 24, 10)}
W80_KEYS = W80_KEYS + [((k, 0), "sMacheteRight") for k in SLASH_CUT]
# the mattock swung (oMattockHit's three frames, oMattockPre), each facing, and its head
MATTOCK_CUT = {**{f"sMatH{f}{k}": (f"sMattockHit{f}", k, 0, 0, 16) for f in "RL" for k in range(3)},
               "sMatPR": ("sMattockPreR", 0, 0, 0, 16), "sMatPL": ("sMattockPreL", 0, 0, 0, 16)}
W80_KEYS = W80_KEYS + [((k, 0), "sMattockRight") for k in MATTOCK_CUT] \
    + [(("sMattockHead", 0), "sMattockRight")]
SLASH_CUT.update(MATTOCK_CUT)
# the player leaving by the exit (sPExit: src/bank0.asm's xt_draw): its 16 frames are 12
# pictures (2 is 0, 6 is 4 ..), and mirrored they are each other's (1 and 3, 5 and 7 ..);
# the bloodied spikes, drawn over the level's own
PEXIT_AS = [f - 2 if f % 4 == 2 else f for f in range(16)]
W80_KEYS = W80_KEYS + [(("sPExit", f), "sStandLeft") for f in range(16) if PEXIT_AS[f] == f] \
    + [(("sSpikesBlood", 0), "sDamselLeft")]
# the web ball (oWebBall; src/webball.asm's WBGLO): itself, opening (sWebCreate's frames 1-3; 0
# is never drawn, 4 is the web), the web off the grid; and the web's palettes as it fades
WEBBALL_KEYS = [("sWebBall", 0), ("sWebCreate", 1), ("sWebCreate", 2), ("sWebCreate", 3), ("sWebCreate", 4)]
W80_KEYS = W80_KEYS + [(k, "sWeb") for k in WEBBALL_KEYS]
WEB_SHADES = [int(v) for v in os.environ.get("SPL_WEBPAL", "513")]
# the level's own art (A1): the boulder's and the skeleton's columns, copied into the RAM
# block $60 at a level's start only when the level holds a tiki head or fake bones, over the
# giant spider's columns, or the caveman's in a level with a giant spider. A level with both
# and one of these is made again (src/gen.asm gen_cap, levelgen.over_cap)
LV_SKEL = {k for k, _ in SKEL_KEYS}
LV_COLS = {"boulder": 32, "skel": 36}
LV_AT = {"boulder": 0, "skel": 32}
# the damsel (oDamsel): her sprites' frames, each facing (the original mirrors facing
# right), in sDamselLeft's palette; equal images placed once (src/damsel.asm's DMLOOK)
DAMSEL_SPRITES = [("sDamselLeft", 1), ("sDamselYellL", 10), ("sDamselRunL", 4),
                  ("sDamselStunL", 5), ("sDamselDieLL", 1), ("sDamselDieLR", 1),
                  ("sDamselBounceL", 1), ("sDamselFallL", 1), ("sDamselDieL", 1),
                  ("sDamselHoldL", 1), ("sDamselExit", 16), ("sDamselExit2", 17)]
DAMSEL_KEYS = [((n, f, "R") if flip else (n, f), "sDamselLeft")
               for flip in (False, True) for n, c in DAMSEL_SPRITES for f in range(c)]
# the shopkeeper (oShopkeeper, src/shopkeeper.asm): his sprites in the order of their
# numbers (the caveman's 0-9, then the throw), each with the frame drawn for each of its
# frames (frames cut to fit: the run whole, the throw's 7 to 4, the stars' 6 to 2); each
# facing, in sShopLeft's palette
SHOP_SPRITES = [("sShopLeft", [0]), ("sShopRunLeft", [0, 1, 2, 3, 4, 5]),
                ("sShopStunL", [1, 1, 1, 3, 3, 3]), ("sShopBounceL", [0]),
                ("sShopFallL", [0]), ("sShopDieLL", [0]), ("sShopDieLR", [0]),
                ("sShopDieL", [0]), ("sShopHeldL", [1, 1, 1, 3, 3, 3]),
                ("sShopDHeldL", [0]), ("sShopThrowL", [0, 0, 2, 2, 4, 4, 6])]
SHOP_FRAMES = [(n, f) for n, fm in SHOP_SPRITES for f in fm]   # every frame, as drawn
SHOP_KEYS = [((n, f, "R") if flip else (n, f), "sShopLeft")
             for flip in (False, True) for n, fm in SHOP_SPRITES for f in sorted(set(fm))]
# "HELP!" (oYellHelp), one facing
WIN_KEYS = (DAMSEL_KEYS + [(("sYellHelp", 0), "sDamselLeft")]
            + [k for k in SHOP_KEYS if k[0] != ("sShopLeft", 0)]
            + [(("sShotgunLeft", 0), "sShotgunRight")])   # (his gun facing left)
# the particles (src/mines2.asm's dz_*): blood 0-2, a flame 3, a smoke puff 4-11, burning's
# flame 12-20 (DZBASE); in the window block, each frame in its closest palette
PART_KEYS = ([("sBlood", k) for k in range(3)] + [("sFlame", 0)]
             + [("sSmokePuff", k) for k in range(8)] + [("sBurn", k) for k in range(9)]
             + [("sShotgunBlastLeft", k) for k in range(10)]       # the shotgun's flash,
             + [("sShotgunBlastRight", k) for k in range(10)]      #   21-30 and 31-40
             + [("sFlareSpark", k) for k in range(5)])             # the jetpack's spark 41-45
# the bones (oBone: a skeleton's, a skull's, the ghost's kill): the frames placed, and the
# one drawn for each of the original's eight (46-53). Every other frame, a quarter turn
# apart: they lie in the fixed half's sprite blocks (4 of their last 5 columns), the window
# block $A0 being full
BONE_KEYS = [("sBone", k) for k in range(0, 8, 2)]
BONE_SHOWN = [("sBone", k & 6) for k in range(8)]
# the rubble (oRubbleSmall, oRubble: src/mines.asm's rub_*, 56-59): hand-drawn at 160A's width
# (halved, the original's 2- and 4-pixel cores lose their light side), 2 light, 1 dark; drawn
# in the terrain's two palettes: P0 brown (brick, a jar), P1 grey (blocks, traps, altars)
RUBBLE_KEYS = [("rubble", 0), ("rubble", 1)]
RUBBLE_ART = [["....", "....", ".22.", ".21.", ".11."],
              ["....", "....", ".22.", "2212", "1211", ".11."]]
# the pick-up signs (oItemsGet: sItemGet, sBombsGet, sRopeGet, each yellow then white) and the
# idol's coin (oBigCollect: src/mines2.asm's dz_got): hand-drawn at 160A's width, the words stacked,
# without their + (halved they can't be read; the user's choice, 2026-12-31), W the letters, on
# a box of colour 1; one picture a sign, drawn in P0 (gold) and P5 (white) in turn
GET_ART = {"getitem": ["WWW.WWW", ".W...W.", ".W...W.", ".W...W.", "WWW..W.", ".......",
                       "WWW.W.W", "W...WWW", "WW..WWW", "W...W.W", "WWW.W.W"],
           "getbomb": ["WW..WWW", "W.W.W.W", "WW..W.W", "W.W.W.W", "WW..WWW", ".......",
                       "W.W.WW.", "WWW.W.W", "WWW.WW.", "W.W.W.W", "W.W.WW."],
           "getrope": ["WW..WWW", "W.W.W.W", "WW..W.W", "W.W.W.W", "W.W.WWW", ".......",
                       "WW..WWW", "W.W.W..", "WW..WW.", "W...W..", "W...WWW"],
           "getcoin": ["..W..", "..W..", ".WWWW", ".WWWW", "W.W..", "W.W..", ".WWW.", ".WWW.",
                       "..W.W", "..W.W", "WWWW.", "WWWW.", "..W..", "..W.."]}


def get_art(name):
    """a sign as 16 rows of 8 colour numbers: its letters 3 on a box of 1 (8 by 13: ITEM square as
    the others, the user's wish), the coin with 1 round it."""
    g = [[0] * 10 for _ in range(18)]
    for r, row in enumerate(GET_ART[name]):
        for x, c in enumerate(row):
            if c == "W":
                g[r + 2][x + 2] = 3
    if name != "getcoin":
        return [[g[r][x] or int(r <= 13) for x in range(1, 9)] for r in range(1, 17)]
    return [[g[r][x] or int(any(g[r + a][x + b] == 3 for a in (-1, 0, 1) for b in (-1, 0, 1)))
             for x in range(1, 9)] for r in range(1, 17)]


# the shopkeeper's bullet (src/shopkeeper.asm): in the window block, its closest palette
SHOT_KEYS = [("sBullet", 0)]
# Kali's ball and chain (drawn for the port: reduced, the ball's black outline was see-through):
# each its palette, its first line, its pixels (the ball's from its left edge, x - 8; a link's x - 4)
BALL_ART = {("sBall", 0): (3, 6, ["...11", "..1221", ".122321", ".123321", ".122321", ".122221",
                                  ".112211", ".112111", "..1111", "...11"]),
            ("sChain", 0): (5, 10, [".33.", "3..2", "3..2", ".22."])}
# the kissing parlour (src/mines2.asm's kz_*): her kiss (sDamselKissL), each facing, in
# her palette: in MARIA's RAM block $40, above the level's characters and below column $D6
# (copied there at a load: KZART); equal images placed once. Only what never straddles two
# zones may be there (she stands on a tile): a straddling part's lower header reads the 16
# pages below its block, and $30-$3F is nothing on this cart, an open bus on a console (MAME
# reads zeros). The heart (oHeart's sSmoochHeart, a particle), in its closest palette, is in
# window block $80 for that reason, as the dice and the sparkle are (2026-12-22)
KISS_KEYS = [(("sDamselKissL", f, "R") if flip else ("sDamselKissL", f))
             for flip in (False, True) for f in range(10)]
HEART_KEYS = [("sSmoochHeart", k) for k in range(2)]
# the dice house (G2: src/shopkeeper.asm's dc_art): the six faces side by side (a still
# die's look is sDice1's + 2 * (value - 1): src/levelbuild.asm, src/items.asm im_conv),
# the roll's six frames and the bet's red arrow, in window
# block $80 (they fly: see above): the faces and the roll in sDice1's palette (sDice1
# stays in the grouping), the arrow in its closest
DICE_KEYS = ([(f"sDice{v}", 0) for v in range(1, 7)] + [("sDiceRoll", k) for k in range(6)]
             + [("sRedArrowDown", 0)])
# the faces hand-drawn at 160A's width (the user, 2026-12-20: "They need to be
# readable"): halved, the original's 2-pixel pips beside 2-pixel gaps average to grey
# and faces 3-6 lose them. Each face 8 pixels by the original's 10 rows (6-15 of 16): a
# white front of 7 (the pips' columns 1, 3, 5; white between and at its edges), a grey
# side of 1, grey corners; a pip 1 by 2 (square on screen) in the palette's dark red
# ($34: P5 has no black, and a transparent pip took the colour of whatever was behind
# the die, the player's brown or skin; the user's choice, 2026-12-20); face 1's pip a
# red diamond. The pips where the original has them (2: top right and bottom left; 6:
# two columns of three).
DICE_PIPS = {1: [], 2: [(5, 1), (1, 7)], 3: [(5, 1), (3, 4), (1, 7)],
             4: [(1, 1), (5, 1), (1, 7), (5, 7)], 5: [(1, 1), (5, 1), (3, 4), (1, 7), (5, 7)],
             6: [(1, 1), (5, 1), (1, 4), (5, 4), (1, 7), (5, 7)]}


def dice_face(v):
    """face v (1-6) as an 8-wide RGBA frame (halve()'s form: 16 rows, floats)."""
    W, G, R = (255, 255, 255), (128, 128, 128), (192, 0, 0)
    f = np.zeros((16, 8, 4))
    for r in range(10):
        for x in range(8):
            c = W if x < 7 else G
            if r in (0, 9) and x in (0, 6):
                c = G                               # (the front's corners)
            if r in (0, 9) and x == 7:
                continue                            # (the side's corners: round)
            f[6 + r, x] = c + (255,)
    for x, r in DICE_PIPS[v]:
        f[6 + r:8 + r, x] = R + (255,)              # (a pip: the dark red)
    if v == 1:                                      # (a red diamond in the middle)
        for x, r in [(3, 3), (2, 4), (3, 4), (4, 4), (2, 5), (3, 5), (4, 5), (3, 6)]:
            f[6 + r, x] = R + (255,)
    return f


# the bet's marker (sRedArrowDown: "ROLL" over a red arrowhead, 16 pixels wide), hand-
# drawn at 8: the word can't fit in a row (2 pixels a letter), so "RO" over "LL" in 3 by
# 5 letters and a small arrowhead below, the original's 16 rows (the user's choice,
# 2026-12-20); in the die's palette (its white and red)
ROLL_MARK = ["WWW.WWW.", "W.W.W.W.", "WW..W.W.", "W.W.W.W.", "W.W.WWW.", "........",
             "W...W...", "W...W...", "W...W...", "W...W...", "WWW.WWW.", "........",
             "RRRRRRR.", ".RRRRR..", "..RRR...", "...R...."]


def roll_mark():
    """the bet's marker as an 8-wide RGBA frame (halve()'s form)."""
    f = np.zeros((16, 8, 4))
    for y, row in enumerate(ROLL_MARK):
        for x, c in enumerate(row):
            if c != ".":
                f[y, x] = {"W": (255, 255, 255), "R": (192, 0, 0)}[c] + (255,)
    return f


# the boulder trap (G3: src/mines2.asm's bl_*): sBoulderRotateR's 4 frames (sBoulderRotateL
# is them backwards, sBoulder its frame 0) and the tiki head's hole (sGTHHole), each 32
# lines in two 16-line parts, in window block $80 (the same in every bank), each in its
# closest palette
BOULDER_KEYS = [("sBoulderRotateR", k) for k in range(4)] + [("sGTHHole", 0)]
# the ghost (G3-8; the disappear every other frame: the user's choice), 24 x 24 in two
# 16-line parts, streamed: its frames in bank 0 (gh_data), drawn from two slots of 6 columns
# in the RAM block (gh_c0), a new frame into the one not shown; src/ghost.asm's GHBASE order (0 right, 4 left, 8 turning left, 15
# turning right, 22 disappearing)
GHOST_KEYS = ([("sGhostRight", k) for k in range(4)] + [("sGhostLeft", k) for k in range(4)]
              + [("sGhostTurnLeft", k) for k in range(7)]
              + [("sGhostTurnRight", k) for k in range(7)]
              + [("sGhostDisappear", k) for k in range(0, 14, 2)])
KZ_BLOCK = 0x40
KZ_END = 0xD6                    # (the character map's first column in $50-$5F)
KZ_COLS = 48                     # at most: the characters keep $D6 - 48 bytes (83 of them)
BANK = 0x4000
RED_RGB = (192, 0, 0)            # the blood's red (sBlood), kept in one sprite palette


class Sprites:
    """The area's sprite frames, fixed for every level: the player's, each thing's own
    sprite at frame 0 and the push block's. Six palettes (2-7) shared by kind, then
    every frame placed in MARIA's fixed half ($C000-$FFFF), 16-line parts in the blocks.

    keys: (sprite, frame) or (sprite, frame, "R") mirrored; placed[key] = (palette,
    width in bytes, [(block, column)] a part each 16 lines)."""

    def __init__(self, bg, bg_rgb, pal0):
        import levelbuild
        from stbuild import NTSC, halve, kmeans, nearest7800, pack160a, quantize, solid_inside
        oi = levelbuild.objinfo()
        self.frames = {}
        kinds_px = {}

        def opaque_far(arr):
            p = arr[arr[:, :, 3] > 0][:, :3]
            return p[((p - bg_rgb) ** 2).sum(axis=1) > 30 ** 2] if len(p) else p

        def add(key, kind):
            name, k = key[0], key[1]
            img = Image.open(DUMP / "sprites" / f"{name}_{k}.png").convert("RGBA")
            if len(key) > 2:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            self.frames[key] = halve(img)
            kinds_px.setdefault(kind, []).append(opaque_far(self.frames[key]))
        self.player_keys = []
        for flip in (False, True):
            for name, k in PLAYER:
                key = (name, k, "R") if flip else (name, k)
                add(key, "sStandLeft")
                self.player_keys.append(key)
        self.thing_key = {}
        for code, n in enumerate(levelbuild.THINGS):
            if n:
                key = (oi[n][0], 0)
                if key not in self.frames:
                    add(key, key[0])
                self.thing_key[n] = key
        self.thing_key["oPushBlock"] = ("sBlock", 0)
        add(("sBlock", 0), "sBlock")
        # an animated enemy's frames, each facing (the original mirrors facing right):
        # in its static frame's palette, out of the grouping
        self.kin_keys = {}
        for flip in (False, True):
            for name, n in CAVE_SPRITES:
                for f in range(n):
                    key = (name, f, "R") if flip else (name, f)
                    if key in self.frames:
                        continue
                    img = Image.open(DUMP / "sprites" / f"{name}_{f}.png").convert("RGBA")
                    if flip:
                        img = img.transpose(Image.FLIP_LEFT_RIGHT)
                    self.frames[key] = halve(img)
                    self.kin_keys[key] = "sCavemanLeft"
        for key in GSP_KEYS:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            self.frames[key] = halve(img)
            self.kin_keys[key] = "sGiantSpiderHang"
        for key, kin in TR_MADE_KEYS + CHEST_KEYS:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            self.frames[key] = halve(img)
            self.kin_keys[key] = kin
        for key in SCARAB_KEYS:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            self.frames[key] = halve(img)
            self.kin_keys[key] = "sScarab"
        for key, kin in ANIM_KEYS + BOW_KEYS:   # the snake's walk and the bat's flight
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            if len(key) > 2:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            self.frames[key] = halve(img)
            self.kin_keys[key] = kin
        self.win_keys = []                      # the window block's (WIN_KEYS)
        for key, kin in WIN_KEYS:
            if key in self.frames:              # (the still damsel's own: where it was)
                continue
            img =Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            if len(key) > 2:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            self.frames[key] = halve(img)
            self.kin_keys[key] = kin
            self.win_keys.append(key)
        self.w80_keys = []                      # window block $80's (W80_KEYS)
        for key, kin in W80_KEYS:
            n, f, x0, y0, w0 = SLASH_CUT.get(key[0], (key[0], key[1], 0, 0, 0))
            img = Image.open(DUMP / "sprites" / f"{n}_{f}.png").convert("RGBA")
            if w0:                              # (past its foot: clear)
                img = img.crop((x0, y0, x0 + w0, y0 + 16))
            if len(key) > 2:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            if key[0] in COMPASS_CUT:
                c = COMPASS_CUT[key[0]]
                img = img.crop((c, 0, c + 8, img.height))
            self.frames[key] = halve(img)
            self.kin_keys[key] = kin
            self.w80_keys.append(key)
        self.dc_keys = DICE_KEYS                # (sDice1 grouped as a thing's, its halved
        for key in self.dc_keys:                #   pixels; placed last, hand-drawn faces)
            if key[0].startswith("sDice") and key[0][5:].isdigit():
                self.frames[key] = dice_face(int(key[0][5:]))
                continue
            if key[0] == "sRedArrowDown":
                self.frames[key] = roll_mark()
                continue
            if key not in self.frames:
                img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
                self.frames[key] = halve(img)
        self.kz_keys = KISS_KEYS + HEART_KEYS   # (out of the grouping: placed last)
        for key in self.kz_keys:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            if len(key) > 2:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            self.frames[key] = halve(img)
        # the whip: front right, front left, back (facing right), back (facing left); in
        # the player's palette, its pixels left out of the grouping
        self.whip_keys = [("sWhipRight", 0), ("sWhipLeft", 0), ("sWhipPreR", 0),
                          ("sWhipPreL", 0)]
        # frames added after the palettes are made, each in the closest (the grouping
        # stays as it was)
        # the rope: the thrown end, the top, a segment, and two segments stacked (one
        # 16-line part: "sRope2" is made here)
        self.late_keys = [("sBombArmed", 0), ("sBombArmed", 1)] + [
            ("sExplosion", k) for k in range(10)] + [
            ("sRopeEnd", 0), ("sRopeTop", 0), ("sRope", 0), ("sRope2", 0)] + [
            ("sArrowRot", k) for k in range(8)] + PART_KEYS + BONE_KEYS + SHOT_KEYS + [
            ("sUdjatEye", 0),                  # (G1: the Udjat eye, made in play)
            ("sFlare", 0), ("sFlare", 1)]      # (W2: a flare, its frames side by side)
        self.win_keys += PART_KEYS + SHOT_KEYS
        for key in self.late_keys:
            if key[0] == "sArrowRot":           # sArrowRight turned 45 * k degrees (image_angle)
                img = Image.open(DUMP / "sprites" / "sArrowRight_0.png").convert("RGBA")
                img = img.rotate(45 * key[1], resample=Image.NEAREST)
            elif key[0] == "sRope2":
                seg = Image.open(DUMP / "sprites" / "sRope_0.png").convert("RGBA")
                img = Image.new("RGBA", (seg.width, 2 * seg.height))
                img.paste(seg, (0, 0))
                img.paste(seg, (0, seg.height))
            else:
                img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            self.frames[key] = halve(img)
        for key in self.whip_keys:
            self.frames[key] = halve(Image.open(DUMP / "sprites" / f"{key[0]}_0.png").convert("RGBA"))
        # a 3-colour set per kind, merged two at a time (the least added error) into six
        kpix = {k: np.vstack(v) if sum(len(a) for a in v) else np.zeros((1, 3))
                for k, v in kinds_px.items()}
        errc = {}

        def gerr(g):
            g = tuple(sorted(g))
            if g not in errc:
                px = np.vstack([kpix[k] for k in g])
                c = kmeans(px, 3)
                errc[g] = ((px[:, None, :] - c[None]) ** 2).sum(axis=2).min(axis=1).sum()
            return errc[g]
        groups = [[k] for k in sorted(kpix)]
        while len(groups) > 6:
            best = None
            for a in range(len(groups)):
                for b in range(a + 1, len(groups)):
                    e = gerr(groups[a] + groups[b]) - gerr(groups[a]) - gerr(groups[b])
                    if best is None or e < best[0]:
                        best = (e, a, b)
            _, a, b = best
            m = groups[a] + groups[b]
            groups = [g for i, g in enumerate(groups) if i not in (a, b)] + [m]
        self.groups = groups
        # a red (the user, 2026-12-03: blood, flames, the HUD's heart): one group's
        # palette keeps the blood's red as a colour, the group whose own frames lose
        # least with it (its other two colours fitted again around it)
        red = None if os.environ.get("SPL_NORED") else nearest7800(RED_RGB, avoid=[bg])

        def fit(px, fixed):
            # k-means with the colours in fixed kept: 3 colours in all
            free = 3 - len(fixed)
            cent = np.vstack([np.array(fixed, dtype=float).reshape(-1, 3),
                              kmeans(px, free)]) if free < 3 else kmeans(px, 3)
            for _ in range(20 if fixed else 0):     # (none fixed: k-means' own, as before)
                lab = ((px[:, None, :] - cent[None]) ** 2).sum(axis=2).argmin(axis=1)
                for j in range(len(fixed), 3):
                    if (lab == j).any():
                        cent[j] = px[lab == j].mean(axis=0)
            q = [nearest7800(v, avoid=[bg]) for v in cent[len(fixed):]]
            q = ([red] if fixed else []) + q
            e = ((px[:, None, :] - NTSC[q][None]) ** 2).sum(axis=2).min(axis=1).sum()
            return q, e
        fits = []
        for g in groups:
            px = np.vstack([kpix[k] for k in g])
            q0, e0 = fit(px, [])
            q1, e1 = fit(px, [NTSC[red]]) if red is not None else (q0, e0)
            fits.append((q0, e0, q1, e1, len(px)))
        self.red_group = None
        if red is not None:
            # among the groups that keep a white beside it (the HUD's heart: red with a
            # white rim, its digits white), else among all
            white = [gi for gi, f in enumerate(fits) if NTSC[f[2]].min(axis=1).max() >= 200]
            self.red_group = min(white or range(len(groups)), key=lambda gi: fits[gi][3] - fits[gi][1])
            if os.environ.get("SPL_REDPAL"):       # (a trial: the red in palette N)
                self.red_group = int(os.environ["SPL_REDPAL"]) - 2
            self.red_costs = [(gi + 2, (f[3] - f[1]) / max(f[4], 1)) for gi, f in enumerate(fits)]
        self.pals = []
        kind_pal = {}
        for gi, g in enumerate(groups):
            q = fits[gi][2] if gi == self.red_group else fits[gi][0]
            self.pals.append(sorted(q, key=lambda v: NTSC[v].sum()))
            for k in g:
                kind_pal[k] = gi + 2
        while len(self.pals) < 6:
            self.pals.append([0x0F, 0x0F, 0x0F])
        # every frame into MARIA's fixed half (16K: $C000-$FFFF), or the area's into her
        # RAM block (self.ram: pages $60-$6F, for bank 4)
        self.maria = bytearray(BANK)
        self.ram = bytearray(0x1000)
        self.win = bytearray(BANK)              # the window, $8000-$BFFF (block $A0's pages)
        self.lv_cols = {k: [] for k in LV_COLS}
        self.col = {b: 0 for b in SPR_BLOCKS}
        self.col[RAM_BLOCK] = 0
        self.col[WIN_BLOCK] = 0
        self.col[W80_BLOCK] = 0
        win_seen = {}                           # a window frame's bytes -> its placing
        ram_names = set(RAM_NAMES) | {self.thing_key[n][0] for n in RAM_OBJS if n in self.thing_key}
        w80_objs = {self.thing_key[n] for n in W80_OBJS if n in self.thing_key}
        ram_names |= {n for n, _ in CAVE_SPRITES} | {k[0] for k in GSP_KEYS}
        self.placed = {}
        for key in self.late_keys:
            px = self.frames[key]
            errs = [quantize(px, NTSC[self.pals[p]], bg_rgb)[1] for p in range(6)]
            kind_pal[key] = 2 + int(np.argmin(errs))
            if key[0] == "sFlare":              # (red and white, chosen; 7: orange, cream; 6: peach)
                kind_pal[key] = int(os.environ.get("SPL_FLPAL", 5))
        for key, px in self.frames.items():
            if key in self.kz_keys or key in self.dc_keys:
                continue
            if key in self.late_keys:
                pal = kind_pal[key]
            elif key in self.kin_keys:
                pal = kind_pal[self.kin_keys[key]]
            else:
                pal = kind_pal["sStandLeft" if key in self.player_keys or key in self.whip_keys
                               else key[0]]
            if self.kin_keys.get(key) == "sParaPickup":  # (white and grey: the palette's
                pal = 5                         #   with both)
            if self.kin_keys.get(key) == "sCompass":  # (the arrows: the palette with the red)
                pal = int(os.environ.get("SPL_CPPAL", "50")[0])
            if self.kin_keys.get(key) == "sCape":  # (the cape worn: the terrain's palette, its
                pal = 0                         #   yellow; the player's oranges hid it)
            if key[0] == "sSpikesBlood":            # (the palette with the red)
                pal = 5
            if key in WEBBALL_KEYS:                 # (white and grey)
                pal = 5
            if "sMattockRight" in (key[0], self.kin_keys.get(key)):  # (its blade grey and white)
                pal = int(os.environ.get("SPL_MTPAL", 5))
            bow = "sBowRight" in (key[0], self.kin_keys.get(key))
            if bow:                             # (the arrow's palette: red-brown, grey, white)
                pal = 5
            idx, _ = quantize(px, NTSC[self.pals[pal - 2] if pal else pal0], bg_rgb)
            if bow:                             # (its string white, its grip grey, its limbs and
                hi, lo = px[..., :3].max(axis=2), px[..., :3].min(axis=2)   #   their edge red-
                idx = np.where(px[..., 3] == 0, 0, np.where((hi - lo > 4) | (hi < 60), 1,  # brown)
                                                            np.where((hi > 180) | (hi == 96), 3, 2)))
            if key[0] == "sSpikesBlood":        # (the dark reds of its tips red too: the
                idx = np.where((px[..., 3] > 0) & (px[..., 0] > px[..., 1] + 40), 1, idx)
            if key[0] == "sFlare" and pal == 5: #   level's grey ones showed over them)
                # (its ring red, all inside it white: the palette's grey left out)
                idx = np.where(idx > 0, np.where(px[..., 1] < 140, 1, 3), 0)
            if self.kin_keys.get(key) == "sCompass" and os.environ.get("SPL_CPPAL", "50") == "50":
                # (red, their ridge white: any of the ridge's light red in the pixel; the
                # small ones' black outline red too, else little is left of them)
                body = px[..., 3] > 0 if "Small" in key[0] else idx > 0
                idx = np.where(body, np.where(px[..., 1] > 20, 3, 1), 0)
            if (key in self.player_keys or key[0] == "sPExit") and not os.environ.get("SPL_SEETHRU"):
                # (its body solid: see stbuild.solid_inside; SPL_SEETHRU=1: as before)
                idx = solid_inside(px, idx, NTSC[self.pals[pal - 2]])
            if key[0] == "sPExit":
                # (his black neck and legs, on the outside, the darkest brown: the damsel
                # leaving with him, behind, showed through beside his neck)
                idx[:, 2:6] = np.where((idx[:, 2:6] == 0) & (px[:, 2:6, 3] > 0), 1, idx[:, 2:6])
            h, w = idx.shape
            wb = (w + 3) // 4
            wide = np.zeros((h, wb * 4), dtype=int)
            wide[:, :w] = idx
            if key in self.win_keys:
                sig = (pal, wide.tobytes(), wide.shape)
                if sig in win_seen:
                    self.placed[key] = win_seen[sig]
                    continue
            parts = []
            if key in LV_SKEL:                  # the level's own art (lv_put)
                assert h <= 16, key
                self.placed[key] = (pal, wb, [self.lv_put("skel", wide)])
                continue
            if key in self.w80_keys or key in w80_objs:   # window block $80: one part
                assert h <= 16, key
                c0 = self.col[W80_BLOCK]
                assert c0 + wb <= W80_COLS, "window block $80's safe columns are full"
                self.col[W80_BLOCK] += wb
                for r in range(h):
                    off = ((W80_BLOCK + 15 - r) << 8) + c0 - 0x8000
                    self.win[off:off + wb] = bytes(pack160a(wide[r]))
                self.placed[key] = (pal, wb, [(W80_BLOCK, c0)])
                continue
            for p0 in range(0, h, 16):
                if key in self.win_keys:
                    blk = WIN_BLOCK
                    assert self.col[blk] + wb <= 256, "the window block is full"
                elif key[0] in ram_names:
                    blk = RAM_BLOCK
                    assert self.col[blk] + wb <= RAM_COLS, "the RAM block is full"
                else:
                    blk = next(b for b in SPR_BLOCKS if self.col[b] + wb <= 256)
                c0 = self.col[blk]
                if key[0] == "sExplosion" and blk in SPR_BLOCKS:    # (each part has its own
                    c0 -= self.shared(blk, c0, wide[p0:p0 + 16])    #   address: EXGLO)
                self.col[blk] = c0 + wb
                for r in range(min(16, h - p0)):
                    row = bytes(pack160a(wide[p0 + r]))
                    if blk == RAM_BLOCK:
                        off = ((15 - r) << 8) + c0
                        self.ram[off:off + wb] = row
                    elif blk == WIN_BLOCK:
                        off = ((blk + 15 - r) << 8) + c0 - 0x8000
                        self.win[off:off + wb] = row
                    else:
                        off = ((blk + 15 - r) << 8) + c0 - 0xC000
                        self.maria[off:off + wb] = row
                parts.append((blk, c0))
            self.placed[key] = (pal, wb, parts)
            if key in self.win_keys:
                win_seen[sig] = self.placed[key]
        for key, (pal, top, art) in BALL_ART.items():   # the ball and chain: the fixed half
            blk, wb = SPR_BLOCKS[-1], (max(map(len, art)) + 3) // 4
            c0 = self.col[blk]
            assert c0 + wb <= 256, "block $E0 is full"
            self.col[blk] += wb
            for r, row in enumerate(art):
                off = ((blk + 15 - top - r) << 8) + c0 - 0xC000
                self.maria[off:off + wb] = bytes(pack160a([int(v) if v != "." else 0
                                                           for v in row.ljust(4 * wb, ".")]))
            self.placed[key] = (pal, wb, [(blk, c0)])
        for key, art in zip(RUBBLE_KEYS, RUBBLE_ART):   # the rubble: the window block
            c0 = self.col[WIN_BLOCK]
            assert c0 < 256, "the window block is full"
            self.col[WIN_BLOCK] += 1
            for r, row in enumerate(art):
                self.win[((WIN_BLOCK + 15 - r) << 8) + c0 - 0x8000] = bytes(
                    pack160a([int(v) if v != "." else 0 for v in row]))[0]
            self.placed[key] = (0, 1, [(WIN_BLOCK, c0)])
        # the parlour's frames: the top columns of MARIA's RAM block $40 (kz_rows: page p's
        # bytes from column kz_c0, for bank 4's KZART)
        kz, kz_seen = [], {}
        def w80_put(wide):
            n = wide.shape[1] // 4
            c0 = self.col[W80_BLOCK]
            assert c0 + n <= W80_COLS, "window block $80's safe columns are full"
            self.col[W80_BLOCK] += n
            for r in range(wide.shape[0]):
                off = ((W80_BLOCK + 15 - r) << 8) + c0 - 0x8000
                self.win[off:off + n] = bytes(pack160a(wide[r]))
            return W80_BLOCK, c0
        for key in self.kz_keys:
            px = self.frames[key]
            if key[0] == "sDamselKissL":
                pal = kind_pal["sDamselLeft"]
            else:
                errs = [quantize(px, NTSC[self.pals[p]], bg_rgb)[1] for p in range(6)]
                pal = 2 + int(np.argmin(errs))
            idx, _ = quantize(px, NTSC[self.pals[pal - 2]], bg_rgb)
            h, w = idx.shape
            assert h <= 16, key
            wb = (w + 3) // 4
            wide = np.zeros((h, wb * 4), dtype=int)
            wide[:, :w] = idx
            if key in HEART_KEYS:
                self.placed[key] = (pal, wb, [w80_put(wide)])
                continue
            sig = (pal, wide.tobytes(), wide.shape)
            if sig in kz_seen:
                kz_seen[sig].append(key)
                continue
            kz_seen[sig] = [key]
            kz.append((sig, pal, wb, wide))
        total = sum(wb for _, _, wb, _ in kz)
        assert total <= KZ_COLS, f"the parlour's frames take {total} columns"
        self.kz_c0 = KZ_END - total
        self.kz_rows = [bytearray(total) for _ in range(16)]
        c = self.kz_c0
        for sig, pal, wb, wide in kz:
            for r in range(wide.shape[0]):
                self.kz_rows[15 - r][c - self.kz_c0:c - self.kz_c0 + wb] = bytes(pack160a(wide[r]))
            for key in kz_seen[sig]:
                self.placed[key] = (pal, wb, [(KZ_BLOCK, c)])
            c += wb

        # the dice house's frames: window block $80, side by side from column dc_c0
        dc = []
        for key in self.dc_keys:
            px = self.frames[key]
            if key[0].startswith("sDice") or key[0] == "sRedArrowDown":
                pal = kind_pal["sDice1"]
            else:
                errs = [quantize(px, NTSC[self.pals[p]], bg_rgb)[1] for p in range(6)]
                pal = 2 + int(np.argmin(errs))
            idx, _ = quantize(px, NTSC[self.pals[pal - 2]], bg_rgb)
            h, w = idx.shape
            assert h <= 16, key
            wb = (w + 3) // 4
            wide = np.zeros((h, wb * 4), dtype=int)
            wide[:, :w] = idx
            dc.append((key, pal, wb, wide))
        assert all(wb == 2 for key, pal, wb, wide in dc[:6]), "a die's face isn't 2 columns"
        self.dc_c0 = self.col[W80_BLOCK]
        for key, pal, wb, wide in dc:
            self.placed[key] = (pal, wb, [w80_put(wide)])

        # the goods' sparkle (G4-6: src/shopkeeper.asm's spk_*): sSmallCollect's three
        # pictures (0, 6, 8), one column each, in P7. The cart repeats each every second
        # column (7 columns: goods stand 16 pixels apart), so one wide sprite does a run of
        # up to four
        self.spk_c0 = self.col[W80_BLOCK]
        for k in (0, 6, 8):
            px = halve(Image.open(DUMP / "sprites" / f"sSmallCollect_{k}.png").convert("RGBA"))
            idx, _ = quantize(px, NTSC[self.pals[5]], bg_rgb)
            assert idx.shape == (10, 4), idx.shape
            wide = np.zeros((10, 28), dtype=int)
            for n in range(4):
                wide[:, 8 * n:8 * n + 4] = idx
            w80_put(wide)
        for n in range(1, 5):
            self.placed[("sparkle", n)] = (7, 2 * n - 1, [(W80_BLOCK, self.spk_c0)])

        # the boulder's frames and the hole: window block $80, two parts each
        for key in BOULDER_KEYS:
            img = Image.open(DUMP / "sprites" / f"{key[0]}_{key[1]}.png").convert("RGBA")
            px = halve(img)
            errs = [quantize(px, NTSC[self.pals[p]], bg_rgb)[1] for p in range(6)]
            pal = 2 + int(np.argmin(errs))
            idx, _ = quantize(px, NTSC[self.pals[pal - 2]], bg_rgb)
            h, w = idx.shape
            assert h == 32, key
            wb = (w + 3) // 4
            wide = np.zeros((h, wb * 4), dtype=int)
            wide[:, :w] = idx
            if key[0] != "sGTHHole":            # (the level's own art: lv_put; the hole
                self.placed[key] = (pal, wb, [self.lv_put("boulder", wide[p0:p0 + 16])
                                              for p0 in (0, 16)])   # is the Kali head's too)
                continue
            parts = []
            for p0 in (0, 16):
                c0 = self.col[W80_BLOCK]
                assert c0 + wb <= W80_COLS, "window block $80's safe columns are full"
                self.col[W80_BLOCK] += wb
                for r in range(16):
                    off = ((W80_BLOCK + 15 - r) << 8) + c0 - 0x8000
                    self.win[off:off + wb] = bytes(pack160a(wide[p0 + r]))
                parts.append((W80_BLOCK, c0))
            self.placed[key] = (pal, wb, parts)

        # the pick-up signs and the idol's coin: window block $80, 2 columns each
        for name in GET_ART:
            self.placed[(name, 0)] = (0, 2, [w80_put(np.array(get_art(name)))])

        # the ghost's frames, in the sprite palette nearest its colours (one for all its
        # frames: the first four's), equal ones once: gh_data's, 72 bytes each (3 columns
        # of 24 lines, from the top), gh_index by GHOST_KEYS; two slots of 6 columns (16
        # lines, then 8: the rest of the second part stays 0) in the RAM block
        gimg = [halve(Image.open(DUMP / "sprites" / f"{k[0]}_{k[1]}.png").convert("RGBA"))
                for k in GHOST_KEYS]
        errs = [sum(quantize(px, NTSC[self.pals[p]], bg_rgb)[1] for px in gimg[:4])
                for p in range(6)]
        self.gh_pal = 2 + int(np.argmin(errs))
        self.gh_data, self.gh_index = [], []
        for key, px in zip(GHOST_KEYS, gimg):
            idx, _ = quantize(px, NTSC[self.pals[self.gh_pal - 2]], bg_rgb)
            assert idx.shape == (24, 12), (key, idx.shape)
            rows = [bytes(pack160a(idx[r])) for r in range(24)]
            fr = bytes(rows[r][c] for c in range(3) for r in range(24))
            if fr not in self.gh_data:
                self.gh_data.append(fr)
            self.gh_index.append(self.gh_data.index(fr))
        self.gh_c0 = self.col[RAM_BLOCK]
        self.col[RAM_BLOCK] += 12
        assert self.col[RAM_BLOCK] <= RAM_COLS, "the RAM block is full"

    def lv_put(self, kind, wide):
        """a 16-line part of the level's own art (A1): its columns kept, 16 bytes each from
        page 0 up, for the CPU to copy into the RAM block; its place, a column from the
        level's base (LVART: over the giant spider's or the caveman's, whichever the level
        hasn't)."""
        from stbuild import pack160a
        v = self.lv_cols[kind]
        rel = LV_AT[kind] + len(v)
        rows = [bytes(pack160a(wide[r])) for r in range(wide.shape[0])]
        rows += [bytes(len(rows[0]))] * (16 - len(rows))
        v += [bytes(rows[15 - p][c] for p in range(16)) for c in range(len(rows[0]))]
        assert len(v) <= LV_COLS[kind], f"{kind}: {len(v)} columns"
        return RAM_BLOCK, rel

    def shared(self, blk, c0, wide):
        """how many of a part's first columns are the last ones placed already (blank ones,
        mostly): it can start on them."""
        from stbuild import pack160a
        rows = [bytes(pack160a(wide[r])) for r in range(16)]
        new = [bytes(rows[r][c] for r in range(16)) for c in range(len(rows[0]))]
        at = lambda c: bytes(self.maria[((blk + 15 - r) << 8) + c - 0xC000] for r in range(16))
        return max(n for n in range(min(len(new), c0) + 1)
                   if [at(c0 - n + k) for k in range(n)] == new[:n])

    def lv_bases(self):
        """the two bases: the caveman's columns, the giant spider's (both whole)."""
        def span(names):
            c = sorted({q for k, (p, wb, parts) in self.placed.items() if k[0] in names
                        for b, c0 in parts if b == RAM_BLOCK for q in range(c0, c0 + wb)})
            run = [q for q in c if q >= c[-1] - (len(c) - 1)]
            while run[-1] - run[0] + 1 != len(run):      # (its last unbroken run)
                run = run[1:]
            return run[0], len(run)
        cv, cn = span({n for n, _ in CAVE_SPRITES})
        gs, gn = span({n for n, _ in GSP_KEYS})
        assert min(cn, gn) >= sum(LV_COLS.values()), (cn, gn)
        return cv, gs

    def header(self, key, part=0):
        """(graphics low byte, palette | width, page) of a frame's part."""
        pal, wb, parts = self.placed[key]
        return parts[part][1], (pal << 5) | ((32 - wb) & 31), parts[part][0]


HEX = ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
       "101101111001001", "111100111001111", "111100111101111", "111001001010010",
       "111101111101111", "111101111001111", "010101111101101", "110101110101110",
       "111100100100111", "110101101101110", "111100110100111", "111100110100100"]
HUD_ICONS = ["sHeart", "sBombIcon", "sRopeIcon", "sDollarSign"]
# each header's characters (first, how many), its x (the original's 8, 64, 120, 176 closed up
# for the equipment at the right end: the user's choice, 2026-12-23), its group
HUD_HDR = [(0, 3, 2, 0), (3, 3, 48, 1), (6, 3, 94, 2), (9, 7, 140, 3)]
# the equipment's small icons, drawn by hand after the original's (sUdjatEyeIcon ..): 6 wide
# pixels by 7 lines, a palette and its colours 1-3; in the original's order
HUD_SMALL = [
    ("sUdjatEyeIcon", 7, ["......", ".2332.", "231132", "331133", "231132", ".2332.", "......"]),
    ("sKapalaIcon", 5, [".3333.", "3....3", "3....3", "333333", "3.33.3", ".3333.", ".3.3.."]),
    ("sSpectaclesIcon", 7, ["......", "2....2", "2....2", "332233", "33..33", "......", "......"]),
    ("sGlovesIcon", 4, ["3.3.3.", "3.3.3.", "333333", "333333", "233332", ".2222.", "......"]),
    ("sMittIcon", 7, [".222..", "22222.", "222212", "222112", "122222", ".1222.", "......"]),
    ("sSpringShoesIcon", 7, [".22...", ".22...", ".2222.", ".22222", "..3...", ".3333.", "..3..."]),
    ("sSpikeShoesIcon", 6, [".22...", ".22...", ".2222.", ".22222", ".22222", ".3.3.3", "......"]),
    ("sCapeIcon", 0, [".3333.", ".3333.", ".3332.", "33332.", "3332..", "33....", "......"]),
    ("sJetpackIcon", 2, [".2..2.", "31..31", "312231", "31..31", "312231", "31..31", "......"]),
    ("sCompassIcon", 5, [".333..", "33133.", "31113.", "33133.", ".333..", "......", "......"]),
    ("sParachuteIcon", 6, [".222..", "23232.", "22322.", "23232.", ".222..", "......", "......"]),
    ("sArrowIcon", 7, ["......"] * 7)]    # (its pictures below: with the arrows' number)
HUD_SMALL_PG = 0x90               # their page: a hole to the zones of play, in every bank


def hud_small_art():
    """The icons' pictures: HUD_SMALL's, the Kapala's five (blood 0, 1-2 ... 7-8: the cup
    filling), an arrow with its number, 0-19. -> (pictures, first Kapala, first arrow)."""
    art = [rows for _, _, rows in HUD_SMALL[:11]]
    kap = len(art)
    cup = art[1]
    for a, b in (("3....3", "3....3"), ("3....3", "3.11.3"), ("3....3", "311113"),
                 ("3.11.3", "311113"), ("311113", "311113")):
        art.append([cup[0], a, b] + cup[3:])
    arr = len(art)
    dig = ["333 3.3 3.3 3.3 333", ".3. 33. .3. .3. 333", "333 ..3 333 3.. 333", "333 ..3 333 ..3 333",
           "3.3 3.3 333 ..3 ..3", "333 3.. 333 ..3 333", "333 3.. 333 3.3 333", "333 ..3 ..3 ..3 ..3",
           "333 3.3 333 3.3 333", "333 3.3 333 ..3 333"]
    for n in range(20):
        rows = [".3......", "333....."]
        for r, d in enumerate(dig[n % 10].split()):
            rows.append((".2." if r < 3 else "1.1" if n < 10 else ".1.") + ("3." + d if n > 9 else "." + d + "."))
        art.append(rows)
    return art, kap, arr


def hud_small():
    """-> {offset in the window: byte}: each icon twice, on the first line (2 columns each)
    and the second (after them)."""
    out = {}
    art = hud_small_art()[0]
    for k, rows in enumerate(art):
        for low in (0, 1):
            for r, row in enumerate(rows):
                px = [0 if c == "." else int(c) for c in row.ljust(8, ".")]
                page = HUD_SMALL_PG + 15 - (r + 8 * low)
                for b in (0, 1):
                    v = px[4 * b] << 6 | px[4 * b + 1] << 4 | px[4 * b + 2] << 2 | px[4 * b + 3]
                    out[(page << 8) + 2 * k + 2 * len(art) * low + b - 0x8000] = v
    return out




class Hud:
    """The HUD's 16 characters (1-16 of every level's set) and the palette of each of its
    four groups (life, bombs, ropes, money: an icon, then the number).
    - the digits 0-9: the original's big font (sFont), halved, its white as colour 3
      (each palette's brightest), the black outline left clear;
    - the icons: sHeart, sBombIcon, sRopeIcon, sDollarSign, their black outline left
      clear, each in whichever of the eight palettes draws the rest closest, colourful
      pixels weighted up (no palette changes for the HUD).
    measure=True: the hex digits 0-F instead (the spare-cycles readout, --measure)."""

    def __init__(self, pals, bg_rgb, measure=False):
        from stbuild import NTSC, halve, quantize
        self.measure = measure
        g = []
        if measure:
            for bits in HEX:
                idx = np.zeros((16, 8), dtype=int)
                for row in range(16):
                    r5 = (row - 3) // 2 if 3 <= row < 13 else -1
                    if r5 >= 0:
                        for x in range(3):
                            if bits[r5 * 3 + x] == "1":
                                idx[row, 2 + x] = 3
                g.append(idx)
            self.glyphs, self.pal = g, [1, 1, 1, 1]
            return
        for d in range(10):
            img = Image.open(DUMP / "sprites" / f"sFont_{ord('0') + d - 32}.png").convert("RGBA")
            h = halve(img)
            g.append(((h[:, :, 3] > 0) & (h[:, :, :3].sum(axis=2) > 384)).astype(int) * 3)
        self.pal = []
        for name in HUD_ICONS:
            h = halve(Image.open(DUMP / "sprites" / f"{name}_0.png").convert("RGBA"))
            h[h[:, :, :3].max(axis=2) < 8, 3] = 0     # the black outline: clear
            op = h[:, :, 3] > 0               # colourful pixels count more (the heart's red
            rgb = h[op][:, :, ] [:, :3]       #   against its white rim)
            w = 1 + 4 * (rgb.max(axis=1) - rgb.min(axis=1)) / 255
            best = None
            for p, pal in enumerate(pals):
                cols = NTSC[pal]              # every pixel left a colour of the palette (a
                d = ((rgb[:, None, :] - cols[None]) ** 2).sum(axis=2)   # dark one too: the
                # (and a grey kept grey: the chroma's difference counts twice, else the
                # bomb's dark grey went to the red, 2026-12-03)
                cr = rgb.max(axis=1) - rgb.min(axis=1)
                cc = cols.max(axis=1) - cols.min(axis=1)
                d = d + 2 * (cr[:, None] - cc[None]) ** 2
                k = d.argmin(axis=1)          #   bomb's body is near the background's)
                idx = np.zeros((16, 8), dtype=int)
                idx[op] = k + 1
                e = float((w * d[np.arange(len(k)), k]).sum())
                # the digits are drawn in colour 3: as far from the original's white, for
                # about two digits' pixels (80)
                e += 80 * float(((cols[2] - 255) ** 2).sum())
                if best is None or e < best[0]:
                    best = (e, p, idx)
            g.append(best[2])
            self.pal.append(best[1])
        # the sticky bomb's (character 15), in the palette with both grey and white
        self.sticky_pal = max(range(2, 8), key=lambda p: NTSC[pals[p]].min(axis=1).max())
        h = halve(Image.open(DUMP / "sprites" / "sStickyBombIcon_0.png").convert("RGBA"))
        op = (h[:, :, 3] > 0) & (h[:, :, :3].max(axis=2) >= 8)
        cols = NTSC[pals[self.sticky_pal]]
        grey = [i for i in range(3) if cols[i].max() - cols[i].min() < 24]
        idx = np.zeros((16, 8), dtype=int)
        lum = h[op][:, :3].mean(axis=1)
        idx[op] = [grey[int(np.argmin([abs(cols[i].mean() - v) for i in grey]))] + 1 for v in lum]
        g += [idx, np.zeros((16, 8), dtype=int)]
        self.glyphs = g


class Area:
    """An area's fixed art: the terrain, the sprites and the HUD."""

    def __init__(self, bias=BIAS, force=FORCE_P0, measure=False):
        self.terrain = Terrain(bias, force)
        self.sprites = Sprites(self.terrain.bg, self.terrain.bg_rgb, self.terrain.pals[0])
        self.hud = Hud(self.terrain.pals + self.sprites.pals, self.terrain.bg_rgb, measure)


def main():
    import levelbuild
    import levelgen
    from stbuild import NTSC, quantize
    ap = argparse.ArgumentParser()
    ap.add_argument("--levels", default="1-4")
    ap.add_argument("--seeds", type=int, default=3)
    ap.add_argument("--preview", default="", help="a folder: each level's cells, old and new")
    a = ap.parse_args()
    T = Terrain()
    print(f"layers {len(T.keys)} (palette 1: {sum(T.home.values())}); BACKGRND ${T.bg:02X} "
          f"P0 {[f'${c:02X}' for c in T.pals[0]]} P1 {[f'${c:02X}' for c in T.pals[1]]}")
    print(f"XLAT 0->1 {T.xlat[0][1]} 1->0 {T.xlat[1][0]}")
    lo, hi = (int(v) for v in a.levels.split("-")) if "-" in a.levels else (int(a.levels),) * 2
    info = levelbuild.objinfo()
    for lv in range(lo, hi + 1):
        for k in range(a.seeds):
            seed = (0x2468ACE1 + k * 0x9E3779B9) & 0xFFFFFFFF
            R = levelgen.generate(str(DUMP), lv, 0, cart_seed=seed, no_dark=(k % 2 == 0))
            cells = levelbuild.cells(levelbuild.from_twin(R), info)
            stacks = sorted(set(cells.values()))
            made = {st: T.compose(st) for st in stacks}
            chars = {(p, i.tobytes()) for p, i in made.values()}
            e = sum(T.error(st, *made[st]) for st in cells.values())
            px = 16 * 8 * len(cells)
            print(f"level {lv} seed {seed:#010x}: {len(stacks)} stacks, {len(chars)} characters "
                  f"(palette 1: {sum(1 for p, _ in chars if p)}); rms error "
                  f"{(e / px) ** .5:.1f} a pixel")
            if a.preview:
                out = Path(a.preview)
                out.mkdir(parents=True, exist_ok=True)
                im = Image.new("RGB", (42 * 16, 34 * 16), tuple(int(v) for v in T.bg_rgb))
                for (cx, cy), st in cells.items():
                    p, idx = made[st]
                    cols = np.vstack([T.bg_rgb[None], NTSC[T.pals[p]]])
                    rgb = np.repeat(cols[idx], 2, axis=1).astype(np.uint8)
                    im.paste(Image.fromarray(rgb), (cx * 16, cy * 16))
                im.save(out / f"l{lv}_{seed:08x}.png")


if __name__ == "__main__":
    main()
