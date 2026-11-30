#!/usr/bin/env python3
"""Run the original player (oPlayer1, characterStepEvent) in a generated level with
scripted input, and log it every step: the reference the 7800 player is checked against.

    python -I tools/playertwin.py [--level 1] [--seed 79191] [--script "30:-;60:r;8:rj;40:r"]
                                  [-o build/twin/player.log] [--png FRAME,FRAME]

The script is frames:keys pairs; keys are letters held for those frames: l r u d (the
stick), j (jump), a (attack), n (run), b (bomb), o (rope); - for none. Pressed and
released come from the change between steps, as gamepad.* would give them.

A step, as GM8 orders them for the player: xprevious/yprevious, begin step, alarms
(counted down, the event run at 0), step, end step. oGame.time goes up one a step
(moveTo spreads fractional speeds by it). Nothing else in the level moves.
"""
import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import levelgen  # noqa: E402
from gmrun import Bag  # noqa: E402

KEYS = {"l": "left", "r": "right", "u": "up", "d": "down", "j": "jump", "a": "attack",
        "n": "run", "b": "bomb", "o": "rope"}
FIELDS = ["left", "right", "up", "down", "jump", "attack", "run", "start"]
PRESSED = ["left", "right", "up", "down", "jump", "attack", "bomb", "rope", "start", "item",
           "pay", "flare"]
RELEASED = ["left", "right", "jump", "attack"]


def parse(script):
    steps = []
    for part in script.split(";"):
        if not part.strip():
            continue
        n, keys = part.split(":")
        held = {KEYS[c] for c in keys if c in KEYS}
        steps += [held] * int(n)
    return steps


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default="build/gmk")
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=int, default=79191)
    ap.add_argument("--script", default="30:-;60:r;8:rj;40:r;60:l;10:lj;30:-")
    ap.add_argument("-o", "--out", default="build/twin/player.log")
    ap.add_argument("--png", default="")
    ap.add_argument("--start", default="", help="x,y: the player starts here, not at the entrance")
    a = ap.parse_args()
    R = levelgen.generate(a.dump, a.level, a.seed)
    G = R.G
    pad = R.ref(R.create(0, 0, R.res["oGamepad"]))
    G.gamepad = pad.id
    game = R.ref(R.res["oGame"])
    player = R.ref(R.res["oPlayer1"])
    if a.start:
        player.x, player.y = (float(v) for v in a.start.split(","))
    steps = parse(a.script)

    def follow():
        # the view (rLevel: 320 x 240, borders 128 and 96, instant) follows the player,
        # as GM8 does after the draw; clamped to the room
        vx = R.aget(R.RV, "view_xview", 0)
        vy = R.aget(R.RV, "view_yview", 0)
        if player.x < vx + 128:
            vx = player.x - 128
        if player.x > vx + 320 - 128:
            vx = player.x - (320 - 128)
        if player.y < vy + 96:
            vy = player.y - 96
        if player.y > vy + 240 - 96:
            vy = player.y - (240 - 96)
        vx = max(0, min(R.RV.room_width - 320, vx))
        vy = max(0, min(R.RV.room_height - 240, vy))
        for n, v in (("view_xview", vx), ("view_yview", vy), ("view_wview", 320),
                     ("view_hview", 240)):
            R.aset(R.RV, n, (0, 0), v)
    follow()
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    lines = ["step x y xVel yVel state sprite"]
    prev = set()
    snaps = {int(v) for v in a.png.split(",") if v}
    # the enemies: a slot each and their own random stream, in creation order (the
    # cart's table); deactivated instances count too
    import gmrun

    def every():
        return sorted(list(R.inst.values()) + list(R.inactive.values()), key=lambda o: o.id)
    enemies = [o for o in every() if R.res["oEnemy"] in R.anc[o.object_index]]
    for kk, e in enumerate(enemies):
        e.__dict__["_k"] = kk
        e.__dict__["_rng"] = gmrun.Lfsr(gmrun.lfsr_seed(kk))
    nslots = len(enemies)
    first = {R.res["oGame"]}                  # persistent from the title: older than all
    nostep = {R.res["oGamepad"]}              # driven by the harness
    has_ev = {}

    def has(obj, et, num):
        key = (obj, et, num)
        if key not in has_ev:
            has_ev[key] = R.find_event(obj, et, num)[1] is not None
        return has_ev[key]

    def order():
        return [o.id for o in sorted(R.inst.values(),
                                     key=lambda o: (o.object_index not in first, o.id))]

    def phase(et, num):
        for iid in order():
            o = R.inst.get(iid)
            if o is None or o.object_index in nostep:
                continue
            if has(o.object_index, et, num):
                R.event(o, et, num)

    coll = {}

    def collisions():
        # each instance's collision events, against every active instance of the target
        # whose box overlaps its own
        for iid in order():
            o = R.inst.get(iid)
            if o is None or o.object_index in nostep:
                continue
            if o.object_index not in coll:
                evs = []
                ob = o.object_index
                seen = set()
                while ob >= 0:
                    for e in R.objs[ob]["events"]:
                        if e[0] == 4 and e[1] not in seen:
                            seen.add(e[1])
                            evs.append(e[1])
                    ob = R.objs[ob]["parent"]
                coll[o.object_index] = evs
            for target in coll[o.object_index]:
                bb = R.bbox(o)
                if bb is None:
                    continue
                for j in list(R.near(bb[0], bb[1], bb[2] - 1e-9, bb[3] - 1e-9)):
                    if j is o or not R.matches(j, target) or not o._alive:
                        continue
                    b2 = R.bbox(j)
                    if b2 and bb[0] < b2[2] and b2[0] < bb[2] and bb[1] < b2[3] and b2[1] < bb[3]:
                        R.event(o, 4, target, other=j)

    def enemy_log():
        slot = ["-"] * nslots
        for o in every():
            kk = o.__dict__.get("_k")
            if kk is not None and o._alive:
                name = R.objs[o.object_index]["name"][1:]
                slot[kk] = f"{name},{o.x:g},{o.y:g},{getattr(o, 'status', 0):g}"
        return "e" + ";".join(slot)

    for k, held in enumerate(steps):
        for f in FIELDS + [p + "Pressed" for p in PRESSED] + [r + "Released" for r in RELEASED]:
            setattr(pad, f, 0)
        for f in held:
            setattr(pad, f, 1)
        for f in held - prev:
            setattr(pad, f + "Pressed", 1)
        for f in prev - held:
            if f in RELEASED:
                setattr(pad, f + "Released", 1)
        prev = held
        i = player
        if not i._alive:
            lines.append(f"{k} dead")
            break
        for o in R.inst.values():
            o.xprevious, o.yprevious = o.x, o.y
        phase(3, 1)                            # begin step
        for iid in order():                    # alarms
            o = R.inst.get(iid)
            if o is None or o.object_index in nostep:
                continue
            al = o.__dict__.get("alarm", {})
            for key in sorted(al):
                if al[key] > 0:
                    al[key] -= 1
                    if al[key] == 0 and o._alive:
                        R.event(o, 2, key[1])
        phase(3, 0)                            # step: oGame (gameStepEvent), the player,
        collisions()                           #   oLevel (deactivation), the rest
        phase(3, 2)                            # end step
        # GM8 then advances the animations; passing the last frame fires Animation End
        # (other 7), which the ledge-flip (DUCKTOHANG) and the whip finish in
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
        # the draw event: characterDrawEvent sets image_xscale from facing (-1 facing
        # right), which mirrors the player's box for the next step's instance_place
        if i._alive:
            R.event(i, 8, 0)
            follow()
        spr = R.spr[i.sprite_index]["name"] if i.sprite_index >= 0 else "-"
        lines.append(f"{k} {i.x:g} {i.y:g} {getattr(i, 'xVel', 0):g} {getattr(i, 'yVel', 0):g} "
                     f"{getattr(i, 'state', 0):g} {spr} {i.image_index:.2f} {i.image_speed:.2f} "
                     + "b" + ";".join(f"{o.x:g},{o.y:g}" for o in every()
                                      if R.objs[o.object_index]["name"] == "oPushBlock")
                     + " " + enemy_log()
                     + f" p{getattr(R.G, 'plife', 0):g},{getattr(i, 'invincible', 0):g},"
                       f"{int(bool(getattr(i, 'stunned', 0)))},{int(bool(getattr(i, 'dead', 0)))},"
                       f"{getattr(i, 'fallTimer', 0):g}")
        if k in snaps:
            levelgen.render(R, str(out.with_name(f"player_{k}.png")), a.dump)
    out.write_text("\n".join(lines) + "\n")
    print(f"{len(lines) - 1} steps -> {out}")
    print("unknown builtins:", dict(R.unknown.most_common(25)))
    print("other actions:", dict(R.actions.most_common(10)))
    print("missing variables:", dict(Bag.missing.most_common(20)))


if __name__ == "__main__":
    main()
