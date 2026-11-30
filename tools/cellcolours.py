"""Colours of each distinct background cell from budget.py's cells_<tag>.json.

  cellcolours.py build/gmk build/budget/cells_high.json [--sheet out.png]

A cell is composited from its layers (far first) as the original draws it; the count is
of distinct opaque colours, the cave background left out. 160A gives a character 3
colours plus the background colour, from its header's palette.
"""
import argparse
import json
import re
from collections import Counter
from pathlib import Path

from PIL import Image


def load(root, cache, key):
    if key in cache:
        return cache[key]
    m = re.fullmatch(r"(.+)#(\d+)@(\d+),(\d+)", key)
    if m:
        name, fr, ox, oy = m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4))
        p = root / "sprites" / f"{name}_{fr}.png"
        if not p.exists():
            p = root / "sprites" / f"{name}_0.png"
    else:
        m = re.fullmatch(r"(.+)@(\d+),(\d+)", key)
        name, ox, oy = m.group(1), int(m.group(2)), int(m.group(3))
        p = root / "backgrounds" / f"{name}.png"
    im = Image.open(p).convert("RGBA")
    cell = Image.new("RGBA", (16, 16))
    cell.alpha_composite(im.crop((ox, oy, ox + 16, oy + 16)))
    cache[key] = cell
    return cell


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("cells")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    root = Path(a.dump)
    cells = json.loads(Path(a.cells).read_text())
    cache = {}
    hist = Counter()
    weighted = Counter()
    out = []
    for n, stack in cells:
        img = Image.new("RGBA", (16, 16))
        for k in stack:
            img.alpha_composite(load(root, cache, k))
        cols = {c[:3] for c in img.getdata() if c[3] > 0}
        out.append((n, stack, len(cols), img))
        hist[len(cols)] += 1
        weighted[len(cols)] += n
    total = sum(n for n, *_ in out)
    print("colours per cell: distinct cells (share of cell-level appearances)")
    for k in sorted(hist):
        print(f"  {k:2}: {hist[k]:4}  ({weighted[k] / total:.1%})")
    print("most common cells:")
    for n, stack, k, _ in out[:25]:
        print(f"  {n:4} levels  {k:2} colours  {' + '.join(stack)}")
    if a.sheet:
        cols = 24
        rows = (len(out) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * 34, rows * 34), (40, 30, 30, 255))
        for i, (_, _, _, img) in enumerate(out):
            sheet.alpha_composite(img.resize((32, 32), Image.NEAREST),
                                  ((i % cols) * 34, (i // cols) * 34))
        sheet.save(a.sheet)
        print("wrote", a.sheet)


if __name__ == "__main__":
    main()
