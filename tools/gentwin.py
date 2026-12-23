"""The level generator's reference: the original's generator on the cart's random numbers
(gmrun.CartRng), with snapshots at the stages the cart's generator is checked at.

  python -I tools/gentwin.py --level 1 --seed 0x12345678 [-o build/gen/twin.json]

A snapshot: the random numbers so far (calls, state), the room path, every object on
the grid (cell -> [object, sprite]) and every object off it. Stages:
  init     scrInitLevel begins
  borders  scrLevelGen begins (the side walls made)
  path     scrLevelGen ends
  rooms    scrEntityGen begins (the rooms, the dark level and the specials' rolls)
  entities scrSetupWalls begins
  walls    scrSetupWalls ends
  end      the level made
"""
import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import gmrun  # noqa: E402
import levelgen  # noqa: E402

# the grid's kinds (the cart's GGRID); everything else is a thing (GOFF), in creation order
TERRAIN = {"oBrick", "oBlock", "oPushBlock", "oLadderOrange", "oLadderTop", "oSpikes", "oEntrance",
           "oExit", "oAltarLeft", "oAltarRight", "oSacAltarLeft", "oSacAltarRight", "oSolid",
           "oBrickSmooth", "oSign", "oArrowTrapLeft", "oArrowTrapRight", "oArrowTrapLeftLit",
           "oArrowTrapRightLit"}
STAGES = {("scrInitLevel", "in"): "init", ("scrLevelGen", "in"): "borders",
          ("scrLevelGen", "out"): "path", ("scrEntityGen", "in"): "rooms",
          ("scrSetupWalls", "in"): "entities", ("scrSetupWalls", "out"): "walls"}


def snapshot(R):
    grid, off, sol, things = {}, [], [], []
    for i in sorted(R.inst.values(), key=lambda o: o.id):
        name = R.objs[i.object_index]["name"]
        if name in ("oGame", "oRoom", "oLevel", "oPlayer1", "oGamepad"):
            continue
        spr = R.spr[i.sprite_index]["name"] if i.sprite_index >= 0 else "-"
        if i.x % 16 == 0 and i.y % 16 == 0:
            grid.setdefault(f"{int(i.x) // 16},{int(i.y) // 16}", []).append(
                [name, spr, int(bool(getattr(i, "invincible", 0)))
                 | 2 * int(bool(getattr(i, "shopWall", 0)))])
            if R.res["oSolid"] in R.anc[i.object_index]:
                sol.append(f"{int(i.x) // 16},{int(i.y) // 16}")
        else:
            off.append([name, spr, i.x, i.y])
        if name not in TERRAIN:                 # (5th: a shop's goods, the GOFF var's 1)
            things.append([name, spr, i.x, i.y,
                           int(R.res["oItem"] in R.anc[i.object_index] and name != "oDamsel"
                               and bool(getattr(i, "forSale", 0)))])
    path = [[R.aget(R.G, "roomPath", x, y) for x in range(4)] for y in range(5)]
    tiles = [[R.idx["backgrounds"][t[0]], t[1], t[2], t[5], t[6]] for t in R.tiles]
    return dict(calls=R.rng.calls, state=R.rng.x, path=path, grid=grid, off=off, sol=sol,
                things=things, tiles=tiles)


def run(dump, level, seed, no_dark=None):
    snaps = {}
    _script = gmrun.Runtime.script
    _random = gmrun.Runtime.b_random
    calls = []

    def b_random(self, S, O, n):          # every call's range (low byte) and who made it
        if isinstance(self.rng, gmrun.CartRng):
            calls.append((int(n) & 0xFF, self.objs[S.object_index]["name"]
                          if hasattr(S, "object_index") else "-",
                          int(getattr(S, "x", -1)), int(getattr(S, "y", -1))))
        return _random(self, S, O, n)
    gmrun.Runtime.b_random = b_random

    def script(self, name, S, O, args):
        if (name, "in") in STAGES and isinstance(self.rng, gmrun.CartRng):
            snaps.setdefault(STAGES[(name, "in")], snapshot(self))
        out = _script(self, name, S, O, args)
        if (name, "out") in STAGES and isinstance(self.rng, gmrun.CartRng):
            snaps.setdefault(STAGES[(name, "out")], snapshot(self))
        return out
    gmrun.Runtime.script = script
    levelgen.AGAIN[:] = [snaps.clear]     # (a level over the cap: made again; its calls kept, as the cart logs them)
    from_ = [0]                           # (one left half made: its calls end elsewhere on the
    levelgen.FULL[:] = [lambda: from_.__setitem__(0, len(calls))]   #   cart; compared from here)
    try:
        R = levelgen.generate(dump, level, 0, cart_seed=seed, no_dark=no_dark)
    finally:
        levelgen.AGAIN.clear()
        levelgen.FULL.clear()
        gmrun.Runtime.script = _script
        gmrun.Runtime.b_random = _random
    snaps["end"] = snapshot(R)
    snaps["calls"] = calls
    snaps["from"] = from_[0]
    snaps["_R"] = R                       # the level itself (not written to the json)
    return snaps


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default="build/gmk")
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=lambda v: int(v, 0), default=0x12345678)
    ap.add_argument("-o", "--out", default="build/gen/twin.json")
    a = ap.parse_args()
    snaps = run(a.dump, a.level, a.seed)
    snaps.pop("_R")
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    Path(a.out).write_text(json.dumps(snaps))
    for k, v in snaps.items():
        if k in ("calls", "from", "_R"):
            continue
        print(f"{k:9s} calls {v['calls']:5d} state {v['state']:08X} grid {len(v['grid']):4d} "
              f"off {len(v['off']):3d}")


if __name__ == "__main__":
    main()
