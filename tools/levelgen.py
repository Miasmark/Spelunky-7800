"""Generate Spelunky levels by running the original GML in tools/gmrun.py.

  levelgen.py build/gmk --level 1 --seed 5 --png build/levels/l1_s5.png
  levelgen.py build/gmk --level 1 --runs 200 --stats

A run: scrClearGlobals, then room rLevel as GM builds it (its instances' create events in
placement order, then each one's room-start event; oGame's calls scrInitLevel).
"""
import os
import argparse
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from gmrun import Bag, Inst, Runtime  # noqa: E402


AGAIN = []                               # called when a level is made again (gentwin's stages)
FULL = []                                # ... when it was left half made (Full; gentwin's calls)
SOLMAX, PBMAX, TRMAX = 800, 16, 48       # the port's limits (src/gen.asm)
TREASURES = {"oGoldBar", "oGoldBars", "oRubyBig", "oSapphireBig", "oEmeraldBig"}


class Full(Exception):
    """more than SOLMAX solids stand: the cart's list is full (src/gen.asm gen_over)"""


def over_cap(R):
    """more than the port holds (src/gen.asm gen_cap): more art than MARIA's RAM block does (a
    giant spider and a caveman with a tiki head or fake bones), push blocks or treasures."""
    n = Counter(R.objs[i.object_index]["name"] for i in R.inst.values() if i._alive)
    return ("oGiantSpiderHang" in n and "oCaveman" in n and bool(n.keys() & {"oGiantTikiHead", "oFakeBones"})
            or n["oPushBlock"] > PBMAX or sum(n[t] for t in TREASURES) > TRMAX)


def count_solids(R):
    """The cart's list of solids (gsol_add), beside the runtime's create: full of standing ones,
    Full."""
    create, sol, made = R.create, R.res["oSolid"], [0]

    def standing():
        return sum(1 for i in R.inst.values() if i._alive and sol in R.anc[i.object_index]
                   and i.x % 16 == 0 and i.y % 16 == 0 and 0 <= i.x < 16 * 43 and 0 <= i.y < 16 * 34)

    def counted(x, y, obj, creator=None):
        iid = create(x, y, obj, creator)
        if sol in R.anc[obj]:
            made[0] += 1
            if made[0] > SOLMAX:
                made[0] = standing()
                if made[0] > SOLMAX:
                    raise Full
        return iid
    R.create = counted


def generate(dump, level, seed, quiet=True, graphics_high=True, cart_seed=None, no_dark=None):
    """The original's level. On the cart's numbers (cart_seed) a level over the cart's cap is
    made again from the numbers as they stand (the user's decision, 2026-12-04; A1); one that
    fills the cart's list of solids from the number after its first."""
    while True:
        try:
            R = _generate(dump, level, seed, quiet, graphics_high, cart_seed, no_dark)
        except Full:
            from gmrun import CartRng
            r = CartRng(cart_seed)
            r.step()
            cart_seed = r.x
            for f in AGAIN + FULL:
                f()
            continue
        if cart_seed is None or not over_cap(R):
            return R
        cart_seed = R.rng.x
        for f in AGAIN:
            f()


def _generate(dump, level, seed, quiet, graphics_high, cart_seed, no_dark):
    R = Runtime(dump, seed)
    if cart_seed is not None:            # the cart's generator's random numbers
        from gmrun import CartRng
        R.rng = CartRng(cart_seed)
        count_solids(R)
    R.setup_room("rLevel")
    boot = Bag()
    R.script("scrClearGlobals", boot, boot, [])
    G = R.G
    G.gameStart = 1
    G.currLevel = level
    G.graphicsHigh = 1 if graphics_high else 0
    G.cleanSolids = 1  # left set by the previous level's exit (oPlayer1); scrEntityGen clears it
    crime = os.environ.get("SPL_CRIME", "")   # (tests: a thief level; "m" first: a murderer)
    if crime:
        G.murderer = 1 if crime.startswith("m") else 0
        G.thiefLevel = int(crime.lstrip("m") or 0)
    import g1kinds                       # (tests: SPL_CARRY, an item carried in: oLevel's
    _, ptype = g1kinds.carry(os.environ.get("SPL_CARRY", ""))   # create re-makes it;
    if ptype:                            #   SPL_EQUIP, the equipment had)
        G.pickupItem = ptype
    for g, v in g1kinds.equip(os.environ.get("SPL_EQUIP", ""))[1].items():
        setattr(G, g, v)
    if os.environ.get("SPL_KPUN"):       # (tests: global.kaliPunish; 2 on: the ball and chain)
        G.kaliPunish = int(os.environ["SPL_KPUN"])
    if no_dark is None and os.environ.get("SPL_DARK"):   # (tests: playercmp --dark)
        no_dark = False
    if no_dark is not None:              # noDarkLevel (the last level's time decides it)
        G.noDarkLevel = 1 if no_dark else 0
    room = R.rooms["rLevel"]
    made = []
    for x, y, obj, cc in room["inst"]:
        made.append(R.create(x, y, obj))
    for iid in made:
        i = R.inst.get(iid)
        if i is not None:
            R.event(i, 7, 4)  # room start
    obj = os.environ.get("SPL_CARRY", "")
    if ptype and obj in R.res:           # (SPL_CARRY: a kind scrHoldItem doesn't re-make, a
        for p in list(R.inst.values()):  #   lamp: made here, held as scrHoldItem would)
            if p._alive and R.objs[p.object_index]["name"] == "oPlayer1" and not p.holdItem:
                n = R.create(p.x, p.y, R.res[obj])
                i = R.inst[n]
                i.held, i.cost, i.new = 1, 0, 0
                p.holdItem, p.pickupItemType, p.whoaTimer = n, ptype, p.whoaTimerMax
    dmat = os.environ.get("SPL_DMAT")    # (tests: playercmp --dmat x,y: the damsel moved
    if dmat:                             #   there, for the twin and the cart alike)
        dx, dy = (float(v) for v in dmat.split(","))
        for i in R.inst.values():
            if i._alive and R.objs[i.object_index]["name"] == "oDamsel":
                i.x, i.y = dx, dy
                break
        else:                            # (none in the level: one made there)
            R.create(dx, dy, R.res["oDamsel"])
    lat = os.environ.get("SPL_LAMPAT")   # (tests: x,y: the level's lamp moved there, for the
    if lat:                              #   twin and the cart alike)
        for i in R.inst.values():
            if i._alive and R.objs[i.object_index]["name"] in ("oLamp", "oLampRed"):
                i.x, i.y = (float(v) for v in lat.split(","))
                break
        else:
            raise SystemExit("SPL_LAMPAT: no lamp in this level")
    R.__dict__.pop("create", None)       # (in play solids aren't counted)
    return R


def tile_map(R):
    """42 x 34 grid of the object name of the solid (or ladder etc.) at each cell."""
    w, h = R.RV.room_width // 16, R.RV.room_height // 16
    grid = [[None] * w for _ in range(h)]
    for i in R.inst.values():
        if i.x % 16 == 0 and i.y % 16 == 0 and 0 <= i.x // 16 < w and 0 <= i.y // 16 < h:
            name = R.objs[i.object_index]["name"]
            if R.res["oSolid"] in R.anc[i.object_index] or name.startswith("oLadder"):
                grid[int(i.y // 16)][int(i.x // 16)] = name
    return grid


def render(R, path, dump):
    from PIL import Image
    root = Path(dump)
    W, H = R.RV.room_width, R.RV.room_height
    img = Image.new("RGBA", (W, H), (24, 16, 12, 255))
    cache = {}

    def frame(spr, k):
        key = (spr, k)
        if key not in cache:
            info = R.spr[spr]
            p = root / "sprites" / f"{info['name']}_{k % max(1, info['frames'])}.png"
            cache[key] = Image.open(p).convert("RGBA") if p.exists() else None
        return cache[key]

    items = []
    for t in R.tiles:
        items.append((t[7], "tile", t))
    for i in R.inst.values():
        if i.sprite_index >= 0 and i.visible:
            items.append((i.depth, "inst", i))
    items.sort(key=lambda it: -it[0])
    bgcache = {}
    for _, kind, it in items:
        if kind == "tile":
            bg, l, t, w, h, x, y, _d = it
            name = R.idx["backgrounds"][bg]
            if name not in bgcache:
                p = root / "backgrounds" / f"{name}.png"
                bgcache[name] = Image.open(p).convert("RGBA") if p.exists() else None
            if bgcache[name] is not None:
                img.alpha_composite(bgcache[name].crop((l, t, l + w, t + h)), (int(x), int(y)))
        else:
            fr = frame(it.sprite_index, int(it.image_index))
            if fr is None:
                continue
            ox, oy = R.spr[it.sprite_index]["origin"]
            if it.image_xscale < 0:
                fr = fr.transpose(Image.FLIP_LEFT_RIGHT)
                px = int(it.x - (fr.size[0] - ox))
            else:
                px = int(it.x - ox)
            py = int(it.y - oy)
            if -64 < px < W and -64 < py < H:
                img.alpha_composite(fr, (max(px, 0), max(py, 0)),
                                    (max(-px, 0), max(-py, 0)))
    img.save(path)


def summary(R):
    c = Counter(R.objs[i.object_index]["name"] for i in R.inst.values())
    return c


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--png")
    args = ap.parse_args()
    R = generate(args.dump, args.level, args.seed)
    c = summary(R)
    print(f"{len(R.inst)} instances, {len(R.tiles)} tiles")
    for n, k in c.most_common():
        print(f"  {k:4} {n}")
    print("unknown builtins:", dict(R.unknown.most_common(30)))
    print("other actions:", dict(R.actions.most_common(15)))
    print("missing variables (top):", dict(Bag.missing.most_common(15)))
    if args.png:
        Path(args.png).parent.mkdir(parents=True, exist_ok=True)
        render(R, args.png, args.dump)
        print("wrote", args.png)


if __name__ == "__main__":
    main()
