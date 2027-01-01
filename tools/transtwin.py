"""The original's transition room (rTransition1: oTransition, oPDummy, oDamselKiss), run by
gmrun from the globals at a level's exit, for the cart's transition (src/transition.asm,
G3-9) to be compared with (tools/transcmp.py).

A step, as GM8 orders them: begin step, alarms, step, end step, the animations (other 7:
Animation End), then every instance's draw (depth order); oTransition's draw is captured
as its text lines.

One line a step:
  k d<drawLoot> c<the 20 counters> m<moneyCount> h<hurryup> p<oPDummy's x or -> g<1 once
  room_goto is called> n<the tunnel man's talk,donate or -,the cart's RTUN: how much of the three
  shortcuts is done> a<oPDummy/oDamselKiss/oHeart: sprite.frame.x.y or -> b<Kali's ball, its
  four links: x,y, or -> t<the text: x,y,colour,string;...>
The counters in tools/playertwin.py's COUNTERS order (the cart's CNT).
"""
import argparse
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gmrun                              # noqa: E402
from playertwin import COUNTERS, KEYS     # noqa: E402


def parse_script(s):
    steps = []
    for part in s.split(";"):
        n, keys = part.split(":")
        held = set() if keys == "-" else {KEYS[c] for c in keys}
        steps += [held] * int(n)
    return steps


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default="build/gmk")
    ap.add_argument("--level", type=int, default=1, help="the level just completed")
    ap.add_argument("--counters", default=",".join(["0"] * 20))
    ap.add_argument("--xtime", type=int, default=0, help="the level's living steps")
    ap.add_argument("--time", type=int, default=0, help="the game's living steps")
    ap.add_argument("--money", type=int, default=0)
    ap.add_argument("--xmoney", type=int, default=0)
    ap.add_argument("--tunnel", type=int, default=0, help="the cart's RTUN: 0-600003")
    ap.add_argument("--script", default="300:-")
    ap.add_argument("-o", "--out", default="build/twin/trans.log")
    a = ap.parse_args()

    R = gmrun.Runtime(a.dump)
    G = R.G
    R.script("scrClearGlobals", None, None, [])
    G.currLevel = a.level + 1
    G.firstTime = False
    G.kaliPunish = int(os.environ.get("SPL_KPUN") or 0)     # (2 on: the ball and chain)
    for n, v in zip(COUNTERS, (int(v) for v in a.counters.split(","))):
        setattr(G, n, v)
    G.xtime, G.time = 30 * a.xtime, 30 * a.time
    G.money, G.xmoney = a.money, a.xmoney
    G.gameStart = False
    G.tunnel1Max, G.tunnel2Max, G.tunnel3Max = 100000, 200000, 300000    # (oGlobals' create)
    t = a.tunnel                               # (src/tunnelman.asm)
    G.tunnel1 = 100001 - t if t < 100001 else 0 if t < 300002 else 600003 - t
    G.tunnel2 = 200001 if t < 100001 else 300002 - t if t < 300002 else 0

    def done():
        if G.tunnel2 == 0:
            return 600003 - G.tunnel1
        return 300002 - G.tunnel2 if G.tunnel1 == 0 else 100001 - G.tunnel1
    room = {5: "rTransition1x", 9: "rTransition2x", 13: "rTransition3x"}.get(a.level + 1, "rTransition1")
    pad = R.ref(R.create(0, 0, R.res["oGamepad"]))
    G.gamepad = pad.id

    went = []
    R.b_room_goto = lambda S, O, r: went.append(r)
    text, colour = [], [0xFFFFFF]
    R.b_draw_set_color = lambda S, O, c: colour.__setitem__(0, c)
    R.b_draw_set_font = lambda S, O, f: 0
    R.b_draw_text = lambda S, O, x, y, s: text.append(
        f"{x:g},{y:g},{'Y' if colour[0] == 0x00FFFF else 'W'},{s}")

    R.setup_room(room)
    made = [R.create(x, y, obj) for x, y, obj, cc in R.rooms[room]["inst"]]
    for iid in made:
        i = R.inst.get(iid)
        if i is not None:
            R.event(i, 7, 4)                   # room start

    def order():                              # (the pad set by the script: not stepped)
        return [o.id for o in sorted(R.inst.values(), key=lambda o: o.id) if o.id != pad.id]

    def order_objs():
        return [o for o in sorted(R.inst.values(), key=lambda o: o.id) if o._alive]

    has_ev = {}

    def has(obj, et, num):
        key = (obj, et, num)
        if key not in has_ev:
            has_ev[key] = R.find_event(obj, et, num)[1] is not None
        return has_ev[key]

    def phase(et, num):
        for iid in order():
            o = R.inst.get(iid)
            if o is not None and has(o.object_index, et, num):
                R.event(o, et, num)

    trans = next(o for o in R.inst.values() if R.objs[o.object_index]["name"] == "oTransition")
    lines = []
    steps = parse_script(a.script)
    prev = steps[0]                            # (held from the level: not pressed)
    for k, held in enumerate(steps):
        for f in ("attack", "start", "up", "down"):
            setattr(pad, f + "Pressed", 0)
        for f in held - prev:
            if f == "attack":
                pad.attackPressed = 1
            elif f == "jump":                   # (the cart: button 1 is the start key here)
                pad.startPressed = 1
            elif f in ("up", "down"):
                setattr(pad, f + "Pressed", 1)
        prev = held
        pad.up, pad.down = int("up" in held), int("down" in held)
        phase(3, 1)
        for iid in order():
            o = R.inst.get(iid)
            if o is None:
                continue
            al = o.__dict__.get("alarm", {})
            for n in range(12):
                key = (0, n)
                if al.get(key, 0) > 0:
                    al[key] -= 1
                    if al[key] == 0 and o._alive:
                        R.event(o, 2, n)
        phase(3, 0)
        phase(3, 2)
        for iid in order():
            o = R.inst.get(iid)
            if o is None or o.sprite_index < 0 or not o._alive:
                continue
            nfr = max(1, R.spr[o.sprite_index]["frames"])
            o.image_index = o.image_index + o.image_speed
            if o.image_index >= nfr:
                o.image_index -= nfr
                if has(o.object_index, 7, 7):
                    R.event(o, 7, 7)
        text.clear()
        for o in sorted((o for o in R.inst.values() if o._alive),
                        key=lambda o: (-getattr(o, "depth", 0), o.id)):
            if has(o.object_index, 8, 0):
                R.event(o, 8, 0)
        dummy = next((o for o in R.inst.values()
                      if o._alive and R.objs[o.object_index]["name"] == "oPDummy"), None)
        px = f"{dummy.x:g}" if dummy is not None else "-"
        def look(name):                        # (its sprite, its frame, x, y)
            o = next((o for o in R.inst.values()
                      if o._alive and R.objs[o.object_index]["name"] == name), None)
            if o is None or o.sprite_index < 0:
                return "-"
            return f"{R.spr[o.sprite_index]['name']}.{int(o.image_index)}.{o.x:g}.{o.y:g}"

        acts = "/".join(look(n) for n in ("oPDummy", "oDamselKiss", "oHeart"))
        man = next((o for o in R.inst.values()
                    if o._alive and R.objs[o.object_index]["name"] == "oTunnelMan"), None)
        tun = (f"{man.talk:g},{man.donate:g}" if man is not None else "-") + f",{done():g}"
        ball = ";".join(f"{math.floor(o.x)},{math.floor(o.y)}" for o in order_objs()
                        if R.objs[o.object_index]["name"] in ("oBall2", "oChain2")) or "-"
        lines.append(f"{k} d{trans.drawLoot:g} c" + ",".join(f"{getattr(G, n, 0):g}" for n in COUNTERS)
                     + f" m{trans.moneyCount:g} h{1 if trans.hurryup else 0} p{px}"
                     + f" g{1 if went else 0} n{tun} a{acts} b{ball} t" + ";".join(text))
        if went:
            break
    Path(a.out).parent.mkdir(parents=True, exist_ok=True)
    Path(a.out).write_text("\n".join(lines) + "\n")
    print(f"{len(lines)} steps; unknown builtins: {dict(R.unknown.most_common(12))}")


if __name__ == "__main__":
    main()
