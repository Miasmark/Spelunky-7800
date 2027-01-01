"""The transition room compared: a level run by tools/playercmp.py (its arguments, its
--tag), then the cart's room (trans.log, from tools/playerlog.lua) against the original's
(tools/transtwin.py) started from the twin's state at the step before the cart's room
began: its counters (c), money (m), xmoney and times (l), the level (--level), and the
rest of the script.

Compared each room step: drawLoot, the counters, moneyCount, hurryup, the next level, the
tunnel man (n: his talk, the gift, RTUN; tests: SPL_ROOMLV, SPL_TUNNEL), the
people (a: oPDummy, oDamselKiss, oHeart: sprite, frame, place), and
the text (each row's string from x 32, or its own x: the twin's draw_text calls merged by
y, the label and its value). python -I tools/transcmp.py --tag t1 [playercmp's arguments]
"""
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def fields(line):
    """the line's fields by letter; t (the text, with its spaces) is the rest of the line"""
    out = {}
    head, _, text = line.partition(" t")
    for w in head.split()[1:]:
        out.setdefault(w[0], w[1:])
    out["t"] = text
    return out


def words(line):
    """a player log's fields by letter (the first of each)"""
    out = {}
    for w in line.split()[1:]:
        out.setdefault(w[0], w[1:])
    return out


def rows(t):
    """x,y,colour,text;... -> {y: (colour, the row's text from its first x)}"""
    by = {}
    for item in filter(None, t.split(";")):
        x, y, col, s = item.split(",", 3)
        by.setdefault(int(y), []).append((int(x), col, s))
    out = {}
    for y, items in by.items():
        x0 = min(x for x, _, _ in items)
        line = [" "] * 40
        for x, _, s in items:
            for k, ch in enumerate(s):
                line[(x - x0) // 8 + k] = ch
        out[y] = (x0, items[0][1], "".join(line).rstrip())
    return out


def main():
    args = sys.argv[1:]
    tag = args[args.index("--tag") + 1]
    script = args[args.index("--script") + 1] if "--script" in args else ""
    level = int(args[args.index("--level") + 1]) if "--level" in args else 1
    level = int(os.environ.get("SPL_ROOMLV", level + 1)) - 1
    r = subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "playercmp.py"), "--show", "4"]
                       + args, capture_output=True, text=True)
    print(r.stdout.strip().splitlines()[-1] if r.stdout.strip() else r.stderr[-800:])
    rd = ROOT / "build" / "runs" / ("pl_" + tag)
    tl = rd / "trans.log"
    if not tl.exists():
        print("no transition on the cart")
        return
    cart = [ln.split(None, 1) for ln in tl.read_text().splitlines() if ln.strip()]
    s0 = int(fields("x " + cart[0][1])["s"])
    twin = {}
    for ln in (rd / "twin.log").read_text().splitlines()[1:]:
        p = ln.split()
        if p and p[0].isdigit():
            twin[int(p[0])] = words(ln)
    # (the cart's clock, oGame.time, stands still during the exit's animation, its log
    # repeating the step; the twin's steps go on: its last level step is the count of
    # the cart's player lines less one. The keys stay the cart's: the script from s0)
    # The room's input is the cart's own state at its level's last step (its counters,
    # money, xmoney and times; playercmp checks them against the original's every step):
    # the room's logic compared alone. The exit's length is compared below (G3-9b2).
    last = [ln for ln in (rd / "cart.log").read_text().splitlines()[1:]
            if ln.split() and ln.split()[0].isdigit()][-1]
    st = words(last)
    money = int(st["m"].split(",")[0])
    xmoney, gtime, ltime = (float(v) for v in st["l"].split(","))
    steps = []
    for part in script.split(";"):
        n, keys = part.split(":")
        steps += [keys] * int(n)
    rest = steps[s0:] or ["-"]
    rs, k = [], 0
    while k < len(rest):
        j = k
        while j < len(rest) and rest[j] == rest[k]:
            j += 1
        rs.append(f"{j - k}:{rest[k]}")
        k = j
    out = rd / "trans_twin.log"
    subprocess.run([sys.executable, "-I", str(ROOT / "tools" / "transtwin.py"), "--level", str(level),
                    "--counters", st["c"], "--xtime", str(int(ltime)), "--time", str(int(gtime)),
                    "--money", str(money), "--xmoney", str(int(xmoney)), "--script", ";".join(rs),
                    "--tunnel", os.environ.get("SPL_TUNNEL", "0"),
                    "-o", str(out)], check=True, capture_output=True)
    tw = [ln.split(None, 1) for ln in out.read_text().splitlines() if ln.strip()]
    print(f"the room from step {s0}: cart {len(cart)} steps, original {len(tw)}")
    # the exit's animation's length (G3-9b2): the cart's last level step, repeated while
    # its clock stands still, against the original's sPExit from its first step to the
    # step its image_index wraps (the Animation End: the room next)
    cl = [ln.split()[0] for ln in (rd / "cart.log").read_text().splitlines()[1:]
          if ln.split() and ln.split()[0].isdigit()]
    clen = cl.count(cl[-1])
    ex = [(int(p[0]), float(p[7])) for p in (ln.split() for ln in
          (rd / "twin.log").read_text().splitlines()[1:])
          if len(p) > 7 and p[0].isdigit() and p[6] == "sPExit"]
    olen = next((ex[j][0] - ex[0][0] for j in range(1, len(ex)) if ex[j][1] < ex[j - 1][1]),
                None)
    print(f"the exit's animation: cart {clen} steps, original {olen}"
          + ("" if clen == olen else " (DIFFER)"))
    bad = 0
    for k in range(min(len(cart), len(tw))):
        a, b = fields("x " + tw[k][1]), fields("x " + cart[k][1])
        a["a"] = re.sub(r"sStandLeft\.\d+", "sStandLeft.0", a["a"])   # (its one frame)
        diffs = [f for f in "dcmhgnab" if a.get(f) != b.get(f)]
        ra, rb = rows(a.get("t", "")), rows(b.get("t", ""))
        if ra != rb:
            diffs.append("t")
        if diffs:
            bad += 1
            if bad <= 6:
                print(f"step {k}: differ in {diffs}")
                for f in diffs:
                    if f == "t":
                        for y in sorted(set(ra) | set(rb)):
                            if ra.get(y) != rb.get(y):
                                print(f"   y {y}: original {ra.get(y)} cart {rb.get(y)}")
                    else:
                        print(f"   {f}: original {a.get(f)} cart {b.get(f)}")
    if len(cart) != len(tw):
        print(f"lengths differ: cart {len(cart)}, original {len(tw)}")
    print(f"room steps differ on {bad} of {min(len(cart), len(tw))}")


if __name__ == "__main__":
    main()
