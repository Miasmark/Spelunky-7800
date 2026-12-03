"""Budget numbers for a 7800 Spelunky, measured over many generated levels.

  budget.py build/gmk --levels 1-4 --seeds 50 [--low] [--out build/budget]

For each level made by levelgen.generate():
- cells: each 16x16 cell of the level as a stack of what is drawn there and never moves
  (tiles, static solids, ladders, spikes, webs, doors, altars), with their frames and
  depth order. Distinct stacks = the characters the background needs.
- things: what the level makes, by kind (enemy, item, treasure, block, ...).
- views: every 20 x 11-tile window at a tile step, with the vertical fine offset 0 and
  8; per 16-line zone the sprite objects it holds (each zone an object touches costs a
  header) and a DMA estimate from toolkit hardware.md's measured table.
--low runs with global.graphicsHigh = 0 (no overhangs, no background blobs), the
original's own low-detail setting.
"""
import argparse
import json
import math
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import levelgen  # noqa: E402
from gmrun import Inst  # noqa: E402

# DMA per scanline, colour clocks (a7800-toolkit docs/hardware.md, "What MARIA costs")
LINE = 22.5          # every line inside a zone
HDR4 = 8.3           # a 4-byte header
HDR5 = 8.3 + 1.9     # a 5-byte header
BYTE = 3.0           # a graphics byte
CHAR2 = 9.0          # a double-wide character
LIMIT = 430          # the fork's DMALIMIT
BG = LINE + HDR5 + 21 * CHAR2   # one indirect header of 21 double-wide characters

VIEW_W, VIEW_H = 20, 11  # tiles

STATIC_ROOTS = ["oSolid", "oLadder", "oPlatform", "oSpikes", "oWeb", "oEntrance",
                "oExit", "oGiantTikiHead", "oKaliHead"]
MOVING_ROOTS = ["oMovingSolid", "oMoveableSolid"]
KINDS = ["oCharacter", "oEnemy", "oItem", "oTreasure", "oMoveableSolid",
         "oMovingSolid", "oRubblePiece", "oDetritus"]


def kind_of(R, i):
    anc = R.anc[i.object_index]
    name = R.objs[i.object_index]["name"]
    for k in KINDS:
        if R.res.get(k) in anc:
            return k
    for k in STATIC_ROOTS:
        if R.res.get(k) in anc:
            return "static"
    return "other:" + name


def is_static(R, i):
    anc = R.anc[i.object_index]
    if any(R.res.get(k) in anc for k in MOVING_ROOTS):
        return False
    return any(R.res.get(k) in anc for k in STATIC_ROOTS)


def analyse(R):
    W, H = R.RV.room_width // 16, R.RV.room_height // 16
    layers = defaultdict(list)   # (cx, cy) -> [(depth, key)]
    for t in R.tiles:
        bg, l, tp, w, h, x, y, d = t
        bgn = R.idx["backgrounds"][bg]
        for oy in range(0, int(h), 16):
            for ox in range(0, int(w), 16):
                cx, cy = int((x + ox) // 16), int((y + oy) // 16)
                layers[(cx, cy)].append((d, f"{bgn}@{int(l + ox)},{int(tp + oy)}"))
    sprites = []
    kinds = Counter()
    for i in R.inst.values():
        k = kind_of(R, i)
        name = R.objs[i.object_index]["name"]
        if k in ("other:oRoom", "other:oGame", "other:oLevel"):
            continue
        kinds[k if not k.startswith("other:") else k] += 1
        if i.sprite_index < 0 or not i.visible:
            continue
        sp = R.spr[i.sprite_index]
        if is_static(R, i) and i.x % 16 == 0 and i.y % 16 == 0:
            # a static thing on the grid: part of the cell(s) it covers, drawn at its
            # position less its origin (the Kali head's is 16, 16)
            w, h = sp["size"]
            gx, gy = sp["origin"]
            for oy in range(0, h, 16):
                for ox in range(0, w, 16):
                    layers[(int((i.x - gx) // 16) + ox // 16,
                            int((i.y - gy) // 16) + oy // 16)].append(
                        (i.depth, f"{sp['name']}#{int(i.image_index)}@{ox},{oy}"))
        elif k in ("oRubblePiece", "oDetritus"):
            continue  # level-start rubble (blocks made push blocks) falls and fades
        else:
            ox, oy = sp["origin"]
            w, h = sp["size"]
            sprites.append(dict(name=name, kind=k, x=i.x - ox, y=i.y - oy, w=w, h=h,
                                spr=sp["name"], frame=int(i.image_index),
                                flip=i.image_xscale < 0))
    cells = {}
    for c, lst in layers.items():
        if 0 <= c[0] < W and 0 <= c[1] < H:
            lst.sort(key=lambda t: -t[0])  # far first
            cells[c] = tuple(k for _, k in lst)
    return cells, sprites, kinds, (W, H)


def view_stats(sprites, size):
    W, H = size
    per_zone = Counter()        # number of objects in a zone -> count of zones
    over = 0
    worst = (0, None)
    windows = 0
    dma_hist = Counter()
    for vy0 in range(0, (H - VIEW_H) * 16 + 1, 16):
        for fine in (0, 8):
            vy = vy0 + fine
            for vx0 in range(0, (W - VIEW_W) * 16 + 1, 16):
                windows += 1
                zones = defaultdict(list)
                for s in sprites:
                    if s["x"] + s["w"] <= vx0 or s["x"] >= vx0 + VIEW_W * 16:
                        continue
                    top = s["y"] - vy
                    bot = s["y"] + s["h"] - 1 - vy
                    if bot < 0 or top >= VIEW_H * 16:
                        continue
                    for z in range(max(0, math.floor(top / 16)),
                                   min(VIEW_H, math.floor(bot / 16) + 1)):
                        zones[z].append(s)
                wmax = 0
                for z in range(VIEW_H):
                    objs = zones.get(z, [])
                    per_zone[len(objs)] += 1
                    dma = BG + sum(HDR4 + BYTE * math.ceil(o["w"] / 8) for o in objs)
                    dma_hist[int(dma // 20) * 20] += 1
                    if dma > LIMIT:
                        over += 1
                    wmax = max(wmax, len(objs))
                if wmax > worst[0]:
                    worst = (wmax, (vx0, vy))
    return dict(windows=windows, per_zone=per_zone, over=over, worst=worst,
                dma_hist=dma_hist)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("--levels", default="1-4")
    ap.add_argument("--seeds", type=int, default=30)
    ap.add_argument("--low", action="store_true")
    ap.add_argument("--out", default="build/budget")
    a = ap.parse_args()
    lo, hi = (int(v) for v in a.levels.split("-"))
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    all_cells = Counter()        # stack -> number of levels it appears in
    per_level_cells = []
    kinds_tot = Counter()
    names_tot = Counter()
    kinds_max = Counter()
    per_zone = Counter()
    dma_hist = Counter()
    over = windows = 0
    worst = (0, None, None)
    runs = 0
    first = None
    for level in range(lo, hi + 1):
        for seed in range(a.seeds):
            R = levelgen.generate(a.dump, level, seed * 7919 + level,
                                  graphics_high=not a.low)
            if first is None:
                first = R
            cells, sprites, kinds, size = analyse(R)
            runs += 1
            distinct = set(cells.values())
            per_level_cells.append(len(distinct))
            for st in distinct:
                all_cells[st] += 1
            for k, v in kinds.items():
                kinds_tot[k] += v
                kinds_max[k] = max(kinds_max[k], v)
            for s in sprites:
                names_tot[s["name"]] += 1
            vs = view_stats(sprites, size)
            per_zone.update(vs["per_zone"])
            dma_hist.update(vs["dma_hist"])
            over += vs["over"]
            windows += vs["windows"]
            if vs["worst"][0] > worst[0]:
                worst = (vs["worst"][0], vs["worst"][1], (level, seed))

    zones = sum(per_zone.values())
    report = {
        "runs": runs, "levels": a.levels, "graphics_high": not a.low,
        "background_bytes_per_line_cc": BG,
        "distinct_cells_all_runs": len(all_cells),
        "distinct_cells_per_level": dict(min=min(per_level_cells),
                                         mean=sum(per_level_cells) / runs,
                                         max=max(per_level_cells)),
        "cells_in_90pct_of_levels": sum(1 for v in all_cells.values() if v >= 0.9 * runs),
        "cells_in_10pct_of_levels": sum(1 for v in all_cells.values() if v >= 0.1 * runs),
        "things_mean_per_level": {k: round(v / runs, 1) for k, v in kinds_tot.most_common()},
        "things_max_per_level": dict(kinds_max.most_common()),
        "sprite_objects_mean_per_level": {k: round(v / runs, 2)
                                          for k, v in names_tot.most_common()},
        "zones_measured": zones,
        "objects_per_zone": {str(k): round(v / zones, 5) for k, v in sorted(per_zone.items())},
        "zones_over_dma_limit": over,
        "zone_dma_hist_cc": {str(k): v for k, v in sorted(dma_hist.items())},
        "worst_zone": dict(objects=worst[0], view_xy=worst[1], level_seed=worst[2]),
    }
    tag = "low" if a.low else "high"
    (out / f"report_{tag}.json").write_text(json.dumps(report, indent=1))
    (out / f"cells_{tag}.json").write_text(json.dumps(
        [[n, list(st)] for st, n in all_cells.most_common()], indent=0))
    print(json.dumps({k: v for k, v in report.items()
                      if k not in ("sprite_objects_mean_per_level",)}, indent=1))


if __name__ == "__main__":
    main()
