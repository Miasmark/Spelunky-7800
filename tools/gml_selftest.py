"""Translate every script and every code action in the dump and compile the Python.
Usage: gml_selftest.py build/gmk"""
import json
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import gml  # noqa: E402

root = Path(sys.argv[1])
idx = json.loads((root / "index.json").read_text())
objs = json.loads((root / "objects.json").read_text())
scripts = set(n for n in idx["scripts"] if n)
res = {}
for kind in ("sprites", "backgrounds", "objects", "sounds", "rooms", "fonts", "paths",
             "timelines"):
    for i, n in enumerate(idx.get(kind, [])):
        if n:
            res[n] = i


def classify(n):
    if n in scripts:
        return ("script",)
    if n in res:
        return ("res", res[n])
    return None


fails = Counter()
ok = 0
units = [(f"scr_{n}", (root / "scripts" / f"{n}.gml").read_text(encoding="latin-1"))
         for n in sorted(scripts)]
for on, o in objs.items():
    for et, num, acts in o["events"]:
        for k, a in enumerate(acts):
            if a[0] == "code":
                units.append((f"ev_{on}_{et}_{num}_{k}", a[1]))
for name, src in units:
    try:
        py = gml.translate(src, "f", classify)
        compile(py, name, "exec")
        ok += 1
    except Exception as e:  # report and keep going
        fails[type(e).__name__] += 1
        if fails[type(e).__name__] <= 8:
            print(f"{name}: {type(e).__name__}: {e}")
print(f"{ok} of {len(units)} translated and compiled; failures {dict(fails)}")
