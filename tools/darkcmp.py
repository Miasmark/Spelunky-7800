"""The dark levels' light, the cart's against the original's: playercmp.py run with
SPL_DARKLOG=1 --tag TAG first, then   python -I tools/darkcmp.py TAG...
A tile is lit on the cart if its middle is in one of oScreen's circles. Each step's lit tiles
in view (the cart logs the picture before: its line s+1 is step s's) against the circles the
twin logged: tiles whose middle is within EDGE pixels of an edge may go either way (the
player's radius is kept to 4 pixels, the half widths to every other line). The dimming's step
against the one for the original's darkness (stbuild.dark_step), the same or next to it where
the distance is within 6 pixels of a threshold."""
import math
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
EDGE = 4


def fields(path, col):
    out = {}
    for ln in Path(path).read_text().splitlines()[1:]:
        v = ln.split()
        f = [w[1:] for w in v if w.startswith("D") and ";" in w]
        if f and v[0].lstrip("-").isdigit() and int(v[0]) >= 0 and int(v[0]) not in out:
            out[int(v[0])] = f[-1].split(";")
    return out


def main():
    from stbuild import dark_step
    bad_total = 0
    for tag in sys.argv[1:]:
        rd = ROOT / "build" / "runs" / ("pl_" + tag)
        t, c = fields(rd / "twin.log", 0), fields(rd / "cart.log", 0)
        n = wrong = edge = lit = sbad = snear = lsteps = 0
        first = sfirst = None
        for s in sorted(t):
            if s + 1 not in c:
                continue
            d, dead = t[s][0].split(",")
            st, col, r = (int(v) for v in c[s + 1][0].split(","))
            n += 1
            if int(dead) or st == 0:
                if (st == 0) != bool(int(dead)):
                    sbad += 1
                    sfirst = sfirst or (s, t[s][0], st)
                continue
            dist = float(d) * 160
            want = 1 + dark_step(dist)
            if st != want:
                if {1 + dark_step(max(0, dist - 6)), 1 + dark_step(dist + 6)} & {st}:
                    snear += 1
                else:
                    sbad += 1
                    sfirst = sfirst or (s, f"darkness {d} (step {want})", st)
            circ = [tuple(float(v) for v in w.split(",")) for w in t[s][1:] if w]
            w0 = 0
            for z, sp in enumerate(c[s + 1][1:]):
                got = set()
                for q in sp.split(","):
                    if q:
                        a, b = q.split("-")
                        got |= set(range(int(a), int(b) + 1))
                for x in range(21):
                    if col + x > 41:
                        continue
                    px, py = 16 * (col + x) + 8, 16 * (r + z) + 8
                    m = max((rr - math.hypot(px - cx, py - cy) for cx, cy, rr in circ), default=-99)
                    lit += x in got
                    if (m >= 0) != (x in got):
                        if abs(m) <= EDGE:
                            edge += 1
                        else:
                            w0 += 1
                            first = first or (s, (col + x, r + z), round(m, 1), x in got)
            wrong += w0
            lsteps += w0 > 0
        bad_total += wrong + sbad
        print(f"{tag}: {n} steps, {lit} lit tiles; wrong {wrong} on {lsteps} steps"
              + (f" (first: step {first[0]}, tile {first[1]}, {first[2]} inside, cart {'lit' if first[3] else 'dark'})" if first else "")
              + f", at an edge {edge}; the dimming wrong on {sbad}"
              + (f" (first: step {sfirst[0]}, {sfirst[1]}, cart {sfirst[2]})" if sfirst else "")
              + f", next to a threshold {snear}")
    sys.exit(1 if bad_total else 0)


if __name__ == "__main__":
    main()
