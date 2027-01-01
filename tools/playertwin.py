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
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import levelgen  # noqa: E402
from gmrun import Bag  # noqa: E402

DBGV = bool(os.environ.get("DBGV"))
DBGV_S = os.environ.get("DBGV") == "s"          # (DBGV=s: the shopkeepers' speeds too)
LTIME0 = int(os.environ.get("SPL_LTIME") or 0)   # (the k field: the level's own steps)
# the extended stats (scrWriteStats' globals) in the cart's STB order, but for its deaths by level
# and kills; a step's line to <out>.stats whenever one changes
STATS = ["totalCrates", "totalChests", "idolsGrabbed", "idolsConverted", "damselsGrabbed", "kissesBought",
         "damselsBought", "damselsSavedTotal", "damselsKilledTotal", "itemsBought", "itemsStolen",
         "diceGamesPlayed", "diceGamesWon", "diceGamesLost"]
COUNTERS = ['gold', 'nuggets', 'goldbar', 'goldbars', 'emeralds', 'bigemeralds', 'sapphires', 'bigsapphires', 'rubies', 'bigrubies', 'xdamsels', 'scarabs', 'idols', 'bats', 'snakes', 'spiders', 'skeletons', 'cavemen', 'giantspiders', 'shopkeepers', 'damselsKilled']   # (the c field: the cart's CNT order)
N_ENEMIES = {"oSnake", "oBat", "oSpiderHang", "oSpider", "oCaveman", "oGiantSpiderHang",
             "oGiantSpider", "oScarab", "oShopkeeper", "oSkeleton"}   # (the n field: the cart's ported types)
KEYS = {"l": "left", "r": "right", "u": "up", "d": "down", "j": "jump", "a": "attack",
        "n": "run", "b": "bomb", "o": "rope"}
FIELDS = ["left", "right", "up", "down", "jump", "attack", "run", "start"]
# the logs' o field: the items the cart has (src/items.asm), by letter
import g1kinds  # noqa: E402
SHOP_SPR = ["sShopLeft", "sShopRunLeft", "sShopStunL", "sShopBounceL", "sShopFallL", "sShopDieLL",  # (area.py's
            "sShopDieLR", "sShopDieL", "sShopHeldL", "sShopDHeldL", "sShopThrowL"]            #   SHOP_SPRITES)
ITEM_LETTER = g1kinds.letters_by_object()      # (tools/g1kinds.py: G1's kinds too)
# the logs' d field: the damsel's sprites in the cart's order (src/damsel.asm DS_*)
DAMSEL_SPR = ["sDamselLeft", "sDamselYellL", "sDamselRunL", "sDamselStunL", "sDamselDieLL",
              "sDamselDieLR", "sDamselBounceL", "sDamselFallL", "sDamselDieL", "sDamselHoldL",
              "sDamselExit", "sDamselExit2", "sDamselKissL"]
# the port's pay key in the messages (the original names its keyboard key: scrGetKey)
PAYTXT = "PRESS UP + BUTTON 2 TO"
PRESSED = ["left", "right", "up", "down", "jump", "attack", "bomb", "rope", "start", "item",
           "pay", "flare"]
RELEASED = ["left", "right", "jump", "attack"]


def kiss_pay(R, G, pl):
    """The port's pay key with nothing held (up + button 2): the kissing parlour's, as
    oPlayer1 line 1695 takes it: not dead or stunned, no crime, the player in the shop
    with a Kissing shopkeeper, the nearest damsel for sale and within 16."""
    if getattr(pl, "dead", 0) or getattr(pl, "stunned", 0):
        return False
    if getattr(G, "thiefLevel", 0) > 0 or getattr(G, "murderer", 0):
        return False
    sk = [i for i in R.alive(R.res["oShopkeeper"]) if i._alive]
    if not sk or getattr(sk[0], "style", "") != "Kissing":
        return False
    if not R.script("isInShop", pl, pl, [pl.x, pl.y]):
        return False
    if R.b_distance_to_object(pl, pl, R.res["oDamsel"]) >= 16:
        return False
    dm = R.inst.get(R.b_instance_nearest(pl, pl, pl.x, pl.y, R.res["oDamsel"]))
    return dm is not None and bool(getattr(dm, "forSale", 0))


def dice_pay(R, G, pl):
    """The port's pay key with nothing held (up + button 2) in a dice house: the bet
    (oPlayer1 lines 1664-1692 take it from there): not dead or stunned, no crime, the
    player in the shop, the first shopkeeper's style Craps. The original's key works with
    an item held too; the user's decision (2026-12-20) is empty hands only, since up +
    button 2 holding something throws it up (docs/PLAN.md section 4)."""
    if getattr(pl, "dead", 0) or getattr(pl, "stunned", 0):
        return False
    if getattr(G, "thiefLevel", 0) > 0 or getattr(G, "murderer", 0):
        return False
    sk = [i for i in R.alive(R.res["oShopkeeper"]) if i._alive]
    if not sk or getattr(sk[0], "style", "") != "Craps":
        return False
    return bool(R.script("isInShop", pl, pl, [pl.x, pl.y]))


def item_letter(R, o):
    """the o field's letter: a die adds its value, rolled and rolling (D<v><r><g>)"""
    name = R.objs[o.object_index]["name"]
    if name == "oDice":
        return "D%d%d%d" % (getattr(o, "value", 0), int(bool(getattr(o, "rolled", 0))),
                            int(bool(getattr(o, "rolling", 0))))
    return ITEM_LETTER[name]


def parse(script):
    steps = []
    for part in script.split(";"):
        if not part.strip():
            continue
        n, keys = part.split(":")
        held = {KEYS[c] for c in keys if c in KEYS}
        steps += [held] * int(n)
    return steps


PASTE_OR = "abs(xVel) > 2 or abs(yVel) > 2 and"


def eq_bits(G):
    """the equipment had, as the cart's EQF2 EQF (tools/g1kinds.py's EQUIP)"""
    v = 0
    for g, (r, b) in g1kinds.EQUIP.items():
        if getattr(G, g, 0):
            v |= 1 << (8 * r + b)
    return v


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dump", default="build/gmk")
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=int, default=79191)
    ap.add_argument("--cartseed", type=lambda v: int(v, 0), default=None,
                    help="the level the cart's generator makes from this seed")
    ap.add_argument("--script", default="30:-;60:r;8:rj;40:r;60:l;10:lj;30:-")
    ap.add_argument("-o", "--out", default="build/twin/player.log")
    ap.add_argument("--png", default="")
    ap.add_argument("--start", default="", help="x,y: the player starts here, not at the entrance")
    a = ap.parse_args()
    if a.cartseed is not None:         # the cart's own generator's level (its numbers)
        R = levelgen.generate(a.dump, a.level, 0, cart_seed=a.cartseed,
                              no_dark=not os.environ.get("SPL_DARK"))
    else:
        R = levelgen.generate(a.dump, a.level, a.seed)
    G = R.G
    if os.environ.get("SPL_MONEY"):              # (a test's money, the cart's too)
        G.money = int(os.environ["SPL_MONEY"])
    if os.environ.get("SPL_ARROWS"):             # (a test's arrows)
        G.arrows = int(os.environ["SPL_ARROWS"])
    if os.environ.get("SPL_ROPES"):              # (a test's ropes)
        G.rope = int(os.environ["SPL_ROPES"])
    R.RV.room_speed = 30                         # (oGame's step: global.time, xtime + 30)
    if os.environ.get("SPL_COUNT"):              # (a test's counters, xmoney: the cart's too)
        for n, v in zip(COUNTERS, os.environ["SPL_COUNT"].split(",")):
            setattr(G, n, int(v))
    if os.environ.get("SPL_XMONEY"):
        G.xmoney = int(os.environ["SPL_XMONEY"])
    G.testLevel = ""                             # (no level editor: the exit's end isn't
                                                 #   scrClearGlobals' and rLevelEditor)
    if os.environ.get("SPL_LTIME"):              # (a test's level time in steps: the cart's too)
        G.xtime = 30 * int(os.environ["SPL_LTIME"])
    if os.environ.get("SPL_FAVOR"):              # (a test's favour, kaliGift: the cart's too)
        G.favor, G.kaliGift = (int(v) for v in os.environ["SPL_FAVOR"].split(","))
    pad = R.ref(R.create(0, 0, R.res["oGamepad"]))
    G.gamepad = pad.id
    game = R.ref(R.res["oGame"])
    player = R.ref(R.res["oPlayer1"])
    if a.start:
        player.x, player.y = (float(v) for v in a.start.split(","))
        it = R.inst.get(getattr(player, "holdItem", 0))     # (SPL_CARRY: with him, or oLevel
        if it is not None:                                  #   deactivates it at the entrance)
            it.x, it.y = player.x, player.y
            R.reindex(it)
        for it in list(R.inst.values()) + list(R.inactive.values()):    # (Kali's ball and chain, made with him)
            if R.objs[it.object_index]["name"] in ("oBall", "oChain"):
                it.x, it.y = player.x, player.y
                R.reindex(it)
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
        vb = 96                            # (view_vborder: oLevel's shake sets 0 near the
        if isinstance(R.RV.__dict__.get("view_vborder"), dict):   # room's top and foot)
            vb = R.aget(R.RV, "view_vborder", 0)
        if player.y < vy + vb:
            vy = player.y - vb
        if player.y > vy + 240 - vb:
            vy = player.y - (240 - vb)
        vx = max(0, min(R.RV.room_width - 320, vx))
        vy = max(0, min(R.RV.room_height - 240, vy))
        for n, v in (("view_xview", vx), ("view_yview", vy), ("view_wview", 320),
                     ("view_hview", 240)):
            R.aset(R.RV, n, (0, 0), v)
    follow()
    # rLevel's view is enabled in the original: oLevel's step deactivates what is outside
    # the view +-96 (solids, traps, bombs too) and shakes the view after a blast (docs/
    # FINDINGS.md "The twin never deactivated anything", "Off-screen, as the original").
    # SPL_VIEWOFF=1: the old twin, which never deactivated anything
    if not os.environ.get("SPL_VIEWOFF"):
        R.RV.view_enabled = 1
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    lines = ["step x y xVel yVel state sprite"]
    stats = []

    def arr(name, n):
        return R.aget(G, name, n) if isinstance(G.__dict__.get(name), dict) else 0
    prev = set()
    snaps, dump = {int(v) for v in a.png.split(",") if v}, a.dump   # (a: used again below)
    # the enemies: a slot each and their own random stream, in creation order (the
    # cart's table); deactivated instances count too
    import gmrun

    def every():
        return sorted(list(R.inst.values()) + list(R.inactive.values()), key=lambda o: o.id)
    enemies = [o for o in every() if R.res["oEnemy"] in R.anc[o.object_index]]
    for kk, e in enumerate(enemies):
        e.__dict__["_k"] = kk
        e.__dict__["_rng"] = gmrun.Lfsr(gmrun.lfsr_seed(kk))
        # the scarab's counter = rand(10,30) (its create event): from its slot's stream at
        # the level's start, as the cart has it (made, it drew from the generator's)
        if R.objs[e.object_index]["name"] == "oScarab":
            e.counter = 10 + ((e._rng.next() * 21) >> 16)
    nslots = len(enemies)
    # the level stream (the cart's too): the player, bombs, explosions, solids
    R.level_rng = gmrun.Lfsr(int(os.environ.get("SPL_LRSEED", "%04X" % gmrun.LEVEL_SEED), 16))
    R.level_objs = {k for k, o in R.objs.items()
                    if o["name"] in ("oPlayer1", "oBomb", "oExplosion")
                    or R.res["oSolid"] in R.anc.get(k, ())
                    or R.res["oItem"] in R.anc.get(k, ())    # (jars, skulls: the cart's too)
                    or o["name"] in ("oKaliHead", "oGhost", "oMattockHit")}   # (the head's spiders' speeds
                                               #   (G3-6), the ghost's skull (G3-8), the mattock's break (G5-10): the cart's too)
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
                for j in sorted(R.near(bb[0], bb[1], bb[2] - 1e-9, bb[3] - 1e-9),
                                key=lambda j: j.id):          # GM8: instance order
                    if j is o or not R.matches(j, target) or not o._alive:
                        continue
                    b2 = R.bbox(j)
                    if b2 and bb[0] < b2[2] and b2[0] < bb[2] and bb[1] < b2[3] and b2[1] < bb[3]:
                        R.event(o, 4, target, other=j)

    def shop_log():                   # the crime (thiefLevel, murderer), then each shopkeeper
        out = [f"{getattr(G, 'thiefLevel', 0):g},{int(bool(getattr(G, 'murderer', 0)))}"]   # (G4):
        for o in every():             #   sprite.frame, facing right, hasGun, angered
            if o._alive and R.objs[o.object_index]["name"] == "oShopkeeper":
                sn = R.spr[o.sprite_index]["name"]
                sid = SHOP_SPR.index(sn) if sn in SHOP_SPR else sn
                out.append(f"{sid}.{math.floor(o.image_index) % R.spr[o.sprite_index]['frames']},"
                           f"{int(o.facing == o.RIGHT)},{int(bool(o.hasGun))},{int(bool(o.angered))}")
        return ";".join(out)

    def para_log():                   # the parachute (G5-5): P x, y, sprite.frame while open;
        out = ""                      #   U x, y (floored) the used one
        for o in every():
            if o._alive and R.objs[o.object_index]["name"] == "oParachute":
                fr = 5 if R.spr[o.sprite_index]["name"] == "sParachute" else int(math.floor(o.image_index)) % 5
                out += f",P{math.floor(o.x)},{math.floor(o.y)},{fr}"
            elif o._alive and R.objs[o.object_index]["name"] == "oParaUsed":
                out += f",U{math.floor(o.x)},{math.floor(o.y)}"
        return out

    def damsel_log():                 # the damsel: status, x, y, facing, sprite.frame,
        out = []                      #   counter, hp; "HELP!": h x, y (drawn: floored)
        for o in every():
            if not o._alive:
                continue
            nm = R.objs[o.object_index]["name"]
            if nm == "oDamsel":
                sn = R.spr[o.sprite_index]["name"] if o.sprite_index >= 0 else "-"
                nfr = max(1, R.spr[o.sprite_index]["frames"]) if o.sprite_index >= 0 else 1
                sid = DAMSEL_SPR.index(sn) if sn in DAMSEL_SPR else sn
                out.append(f"{o.status:g},{o.x:g},{o.y:g},{int(o.facing == 19)},{sid}.{int(math.floor(o.image_index)) % nfr},"
                           f"{o.counter:g},{o.hp:g}"
                           + (f",held{getattr(o, 'held', '?')},act{getattr(o, 'active', '?')},yv{o.yVel!r},t{R.G.__dict__.get('time', getattr(R, 'time', '?'))}"
                              if os.environ.get("DBGD") else ""))
            elif nm == "oYellHelp":
                out.append(f"h{o.x:g},{math.floor(o.y):d}")
        return ";".join(sorted(out))

    def enemy_log():
        slot = ["-"] * nslots
        for o in every():
            kk = o.__dict__.get("_k")
            if kk is not None and o._alive:
                name = R.objs[o.object_index]["name"][1:]
                slot[kk] = f"{name},{o.x:g},{o.y:g},{getattr(o, 'status', 0):g}"
                if os.environ.get("SPL_EDBG"):      # (debugging: counter, stream state)
                    rs = o.__dict__.get("_rng")
                    slot[kk] += f",c{getattr(o, 'counter', 0):g},r{rs.s if rs else 0:04x}"
        return "e" + ";".join(slot)

    # the port's controls: button 2 with down is the bomb (thrown; dropped if down was
    # held 4 steps before), with up the rope (oPlayer1's bomb code reads global.bombDrop
    # for kDown)
    # paste (oItem, "a or b and c"): read from left to right, as the lines are written (G5's
    # plan: GameMaker 8 is taken to give "or" and "and" the same rank)
    npaste = 0
    for o in R.objs.values():
        if o["name"] == "oItem":
            for e in o["events"]:
                for n, act in enumerate(e[2]):
                    if act[0] == "code" and PASTE_OR in act[1]:
                        npaste += act[1].count(PASTE_OR)
                        e[2][n] = type(act)([act[0], act[1].replace(PASTE_OR, "(" + PASTE_OR[:-4] + ") and")]
                                            + list(act[2:]))
    assert npaste == 2, npaste
    patched = 0
    for o in R.objs.values():
        if o["name"] != "oPlayer1":
            continue
        for e in o["events"]:
            acts = e[2]
            for n, act in enumerate(acts):
                if act[0] == "code" and "obj.yVel = -9;" in act[1]:
                    t = act[1]
                    b = t.index("obj.xVel *= 0.1")         # the bomb's down: its last
                    a = t.rindex("if (kDown)", 0, b)       #   "if (kDown)" before it
                    t = t[:a] + "if (global.bombDrop)" + t[a + len("if (kDown)"):]
                    acts[n] = type(act)([act[0], t] + list(act[2:]))
                    patched += 1
    assert patched == 1, patched
    G.bombDrop = 0
    down_held = 0
    for k, held in enumerate(steps):
        for f in FIELDS + [p + "Pressed" for p in PRESSED] + [r + "Released" for r in RELEASED]:
            setattr(pad, f, 0)
        for f in held:
            setattr(pad, f, 1)
        pl = player
        on_chest = any(R.b_collision_point(pl, pl, pl.x, pl.y, R.res[n], 0, 0) > 0
                       for n in ("oChest", "oCrate", "oFlareCrate"))
        holding = bool(getattr(pl, "holdItem", 0))
        got = R.b_collision_rectangle(pl, pl, pl.x - 8, pl.y, pl.x + 8, pl.y + 8,
                                      R.res["oItem"], 0, 0)
        reach = got > 0 and bool(getattr(R.inst.get(got), "canPickUp", 1))  # (not her, once she leaves)
        if not reach and R.b_collision_rectangle(pl, pl, pl.x - 8, pl.y, pl.x + 8, pl.y + 8,
                                                 R.res["oEnemy"], 0, 0) > 0:
            near = R.inst.get(R.b_instance_nearest(pl, pl, pl.x, pl.y, R.res["oEnemy"]))
            reach = near is not None and getattr(near, "status", 0) >= 98   # (a body to lift)
        for f in held - prev:
            if f == "down" and getattr(pl, "bowArmed", 0) and not getattr(pl, "dead", 0):
                pad.bombPressed = 1               # down with the bow drawn: the bomb key
            if f == "jump" and "down" in held and getattr(pl, "state", 0) == 12 and \
                    (holding or reach):
                pad.attackPressed = 1             # ducking + button 1: pick up, put down
            elif f == "attack" and "up" in held and holding and                     getattr(R.inst.get(pl.holdItem), "cost", 0) > 0:
                pad.payPressed = 1                # up + button 2 holding goods for sale: pay
            elif f == "attack" and "up" in held and not holding and (
                    kiss_pay(R, G, pl) or dice_pay(R, G, pl)):
                pad.payPressed = 1                # up + button 2 by the parlour's damsel, or
                                                  #   in a dice house: pay, bet
            elif f == "attack" and "up" in held and (holding or on_chest):
                pad.attackPressed = 1             # up + button 2: throw up, open a chest
            elif f == "attack" and "down" in held:
                pad.bombPressed = 1
                G.bombDrop = 1 if down_held >= 4 else 0
            elif f == "attack" and "up" in held:
                pad.ropePressed = 1
            else:
                setattr(pad, f + "Pressed", 1)
        down_held = down_held + 1 if "down" in held else 0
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
            for n in range(12):                # GM8: 0-11 in order, each as it is now
                key = (0, n)
                if al.get(key, 0) > 0:
                    al[key] -= 1
                    if al[key] == 0 and o._alive:
                        R.event(o, 2, n)
        phase(3, 0)                            # step: oGame (gameStepEvent), the player,
                                               #   oLevel (deactivation), the rest
        for iid in order():                    # GM8 then moves what has a speed (the
            o = R.inst.get(iid)                #   cavemen's sight), then the collisions
            sp = getattr(o, "speed", 0) if o is not None else 0
            if sp:
                d = math.radians(getattr(o, "direction", 0))
                o.x += sp * math.cos(d)
                o.y -= sp * math.sin(d)
                o.x, o.y = round(o.x, 9), round(o.y, 9)
                R.reindex(o)
        collisions()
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
        if getattr(G, "messageTimer", 0) > 0:   # (oLevel's draw, oScreen's in the dark:
            G.messageTimer -= 1               #   drawn, then one less)
        spr = R.spr[i.sprite_index]["name"] if i.sprite_index >= 0 else "-"
        lines.append(f"{k} {i.x:g} {i.y:g} {getattr(i, 'xVel', 0):g} {getattr(i, 'yVel', 0):g} "
                     f"{getattr(i, 'state', 0):g} {spr} {i.image_index:.2f} {i.image_speed:.2f} "
                     + "b" + ";".join(f"{o.x:g},{o.y:g}" for o in every()
                                      if R.objs[o.object_index]["name"] == "oPushBlock")
                     + " " + enemy_log()
                     + f" p{getattr(R.G, 'plife', 0):g},{getattr(i, 'invincible', 0):g},"
                       f"{int(bool(getattr(i, 'stunned', 0)))},{int(bool(getattr(i, 'dead', 0)))},"
                       f"{getattr(i, 'fallTimer', 0):g}"
                     + f" m{getattr(R.G, 'money', 0):g},{getattr(R.G, 'collect', 0):g},"
                       f"{getattr(R.G, 'bombs', 0):g},{getattr(R.G, 'rope', 0):g},"
                       + "%04X" % eq_bits(R.G)
                     + " i" + ";".join({"oRopeThrow": "r", "oArrow": "a"}.get(
                                            R.objs[o.object_index]["name"], "")
                                        + f"{o.x:g},{o.y:g}" for o in every()
                                        if R.objs[o.object_index]["name"] in ("oBomb", "oRopeThrow", "oArrow")
                                        and o._alive)
                     + " q" + ";".join(
                         f"{t.x:g},{t.y:g}" for t in every() if t._alive
                         and R.objs[t.object_index]["name"] == "oRopeTop")
                     + "/" + str(sum(1 for s in every() if s._alive
                                     and R.objs[s.object_index]["name"] == "oRope"))
                     + f" k{sum(1 for o in every() if o._alive and R.res['oSolid'] in R.anc[o.object_index])}"
                     + " v" + ";".join(f"{o.xVel:.3f},{o.yVel:.3f}" for o in every()
                                       if R.objs[o.object_index]["name"] in ("oBomb", "oArrow")
                                       and o._alive)
                     + " g" + (f"{G.messageTimer:g}:{str(G.message).replace(' ', '_')}|"
                              f"{str(G.message2).replace('PRESS UP ARR TO', PAYTXT).replace('PRESS UP ARR.', 'PRESS UP + BUTTON 2.').replace(' ', '_')}"
                              if getattr(G, "messageTimer", 0) > 0 else "0")
                     + " o" + ";".join(sorted(
                         ("H" if getattr(i, "holdItem", 0) == o.id else "")
                         + ("t" if o.sprite_index == R.res["sChestOpen"] else item_letter(
                             R, o)) + f"{o.x:g},{o.y:g}"
                         for o in every() if o._alive
                         and R.objs[o.object_index]["name"] in ITEM_LETTER))
                     + " t" + ";".join(f"{x:g},{y:g}" for x, y in sorted(
                         (o.x, o.y) for o in every() if o._alive
                         and R.res["oTreasure"] in R.anc[o.object_index]))
                     + " d" + damsel_log()
                     + " u" + ";".join(f"{x},{y}" for x, y in sorted(
                         (math.floor(o.x), math.floor(o.y)) for o in every() if o._alive
                         and R.objs[o.object_index]["name"] == "oBullet"))
                     + f" r{getattr(i, 'bet', 0):g}"          # the dice house's bet (G2)
                     + f" f{getattr(G, 'favor', 0):g},{getattr(G, 'kaliGift', 0):g}"  # (G3-5)
                     + " c" + ",".join(f"{getattr(G, n, 0):g}" for n in COUNTERS)  # (G3-9)
                     + f" l{getattr(G, 'xmoney', 0):g},{getattr(G, 'time', 0) / 30:g},"
                     + f"{getattr(G, 'xtime', 0) / 30 - LTIME0:g}"   # (G3-9b: steps)
                     + (" a-" if spr in ("sPExit", "sDamselExit", "sTunnelExit")  # (G3-9b2:
                        else f" a{math.floor(i.image_index * 1e4) / 1e4:.4f},{i.image_speed:.4f},"
                             f"{max(1, R.spr[i.sprite_index]['frames'])}")  #   image_index (cut,
                                       #   not rounded: 0.1 ten times is 0.9999...), speed, frames
                     + " j" + shop_log()
                     + " h" + ";".join(                       # the ghost (G3-8): x, y, status
                         f"{math.floor(o.x)},{math.floor(o.y)},{getattr(o, 'status', 0):g}"
                         for o in every() if o._alive and R.objs[o.object_index]["name"] == "oGhost")
                     + ((f" y{getattr(i, 'jetpackFuel', 0):g},{int(bool(getattr(i, 'kJumped', 0)) and bool(getattr(G, 'hasJetpack', 0) or getattr(G, 'hasCape', 0)))},"
                         + f"{int(any(bool(getattr(o, 'open', 0)) for o in every() if o._alive and R.objs[o.object_index]['name'] == 'oCape'))},"
                         + f"{int(any(o._alive and R.objs[o.object_index]['name'] == 'oParachute' for o in every()))}"
                         + para_log()
                         + (f",E{G.exitX:g},{G.exitY:g}" if getattr(G, "hasCompass", 0) else ""))
                        if any(getattr(G, n, 0) for n in ("hasJetpack", "hasCape", "hasParachute",
                                                          "hasCompass")) or para_log()
                        else " y")                            # (G5: fuel, kJumped, cape, parachute)
                     + " n" + ";".join(sorted(                # every live ported enemy (G3-6)
                         f"{R.objs[o.object_index]['name'][1:]},{o.x:g},{o.y:g},{getattr(o, 'status', 0):g}"
                         for o in every() if o._alive
                         and R.objs[o.object_index]["name"] in N_ENEMIES))
                     + " z" + ";".join(                      # the boulders, the tiki heads
                         [f"{o.x:g},{o.y:g}" for o in every() if o._alive      # (G3): x, y;
                          and R.objs[o.object_index]["name"] == "oBoulder"]     #   a: armed
                         + [("h" if o.sprite_index == R.res["sGTHHole"] else "a")  # h: its
                            + f"{o.x:g},{o.y:g}" for o in every() if o._alive      #   hole
                            and R.objs[o.object_index]["name"] == "oGiantTikiHead"
                            and (o.sprite_index == R.res["sGTHHole"]
                                 or o.__dict__.get("alarm", {}).get((0, 0), 0) > 0)]))
        if os.environ.get("SPL_HPLOG"):        # (G5: the enemies' hp, sorted)
            lines[-1] += " H" + ";".join(sorted(
                f"{R.objs[o.object_index]['name'][1:]},{o.x:g},{getattr(o, 'hp', 0):g}" for o in every()
                if o._alive and R.objs[o.object_index]["name"] in N_ENEMIES))
        if os.environ.get("SPL_WLOG"):         # (G5-9: the whips, the slash and its frame)
            WL = {"oWhip": "w", "oSlash": "s", "oWhipPre": "p", "oMachetePre": "m",
                  "oMattockHit": "h", "oMattockPre": "n"}
            ws = []
            for o in every():
                n = R.objs[o.object_index]["name"]
                if o._alive and n in WL:
                    sn = R.spr[o.sprite_index]["name"]
                    ws.append(WL[n] + ("L" if sn.endswith("L") or "Left" in sn else "R")
                              + (f"{int(o.image_index)}" if n in ("oSlash", "oMattockHit") else ""))
            lines[-1] += (" W" + ";".join(sorted(ws)) + "/"      # ; the webs left
                          + str(sum(1 for o in every() if o._alive and R.objs[o.object_index]["name"] == "oWeb"
                                and not getattr(o, "dying", 0))))
        if os.environ.get("SPL_BLOG"):         # (G6-3: the web balls, b x, y or c frame x, y
            bl = []                            #   opening; the webs off the grid, w x, y)
            for o in every():
                n = R.objs[o.object_index]["name"]
                if o._alive and n == "oWebBall":
                    s = (f"c{int(o.image_index)}," if R.spr[o.sprite_index]["name"] == "sWebCreate"
                         else "b")
                    bl.append(f"{s}{math.floor(o.x)},{math.floor(o.y)}")
                elif o._alive and n == "oWeb" and getattr(o, "dying", 0):
                    bl.append(f"w{math.floor(o.x)},{math.floor(o.y)}")
            lines[-1] += " V" + ";".join(sorted(bl))
        if os.environ.get("SPL_BALLLOG"):     # (Kali's ball: x, y, speeds; the links, floored)
            lines[-1] += " B" + ";".join(
                (f"{o.x:.3f},{o.y:.3f},{o.xVel:.3f},{o.yVel:.3f}" if n == "oBall" else
                 f"{o.linkVal:g}:{math.floor(o.x)},{math.floor(o.y)}")
                for o in every() for n in [R.objs[o.object_index]["name"]]
                if o._alive and n in ("oBall", "oChain"))
        if os.environ.get("SPL_DARKLOG"):      # (W2, tools/darkcmp.py: oLevel.darkness, dead,
            LR = {"oFlare": (0, 0, 96), "oFlareCrate": (0, 0, 96), "oLamp": (8, 8, 96),   # then
                  "oLampRed": (8, 8, 96), "oLampItem": (0, -4, 96),   # (not oLampRedItem)
                  "oArrowTrapLeftLit": (8, 8, 32), "oArrowTrapRightLit": (8, 8, 32),    # oScreen's
                  "oExplosion": (0, 0, 96), "oScarab": (8, 8, 16), "oGhost": (16, 16, 64)}   # circles)
            lev = R.ref(R.res["oLevel"])
            dk = float(getattr(lev, "darkness", 0))
            cs = [(i.x, i.y, 96 - 64 * dk)] + [
                (o.x + LR[n][0], o.y + LR[n][1], LR[n][2]) for o in list(R.inst.values()) if o._alive
                for n in [R.objs[o.object_index]["name"]] if n in LR]
            lines[-1] += f" D{dk:.4f},{int(bool(getattr(i, 'dead', 0)))};" + ";".join(
                f"{x:g},{y:g},{r:g}" for x, y, r in cs)
        if os.environ.get("SPL_UDBG"):         # (debugging: the bullets' exact x, y, speeds)
            def solids_at(o):
                bb = R.bbox(o)
                return "/".join(sorted(f"{R.objs[j.object_index]['name']}@{j.x:g},{j.y:g}"
                                       for j in R.near(bb[0] - 2, bb[1] - 2, bb[2] + 2, bb[3] + 2)
                                       if R.matches(j, R.res["oSolid"])))
            lines[-1] += " U" + ";".join(f"{o.x:.5f},{o.y:.5f},{o.xVel:.5f},{o.yVel:.5f},{solids_at(o)}"
                                         for o in every() if o._alive
                                         and R.objs[o.object_index]["name"] == "oBullet")
        if os.environ.get("SPL_GDBG"):         # (debugging: the solids in cells c0..c1, r0..r1)
            c0, c1, r0, r1 = (int(v) for v in os.environ["SPL_GDBG"].split(","))
            gl = sorted(f"{int(o.x) // 16},{int(o.y) // 16}" for o in every() if o._alive
                        and R.matches(o, R.res["oSolid"]) and R.objs[o.object_index]["name"] not in ("oPushBlock", "oBoulder")
                        and c0 <= int(o.x) // 16 <= c1 and r0 <= int(o.y) // 16 <= r1)
            lines[-1] += " G" + ";".join(gl)
        if os.environ.get("SPL_DDBG"):         # (debugging: the dice's, the boulder's exact x, y, speeds;
                                               #   X: the treasure's and the arrows')
            lines[-1] += f" T{getattr(game, 'time', 0):g}"
            lines[-1] += " Q" + ";".join(f"{o.x:.5f},{o.y:.5f},{o.xVel:.5f},{o.yVel:.5f}"
                                         for o in every() if o._alive
                                         and R.objs[o.object_index]["name"] in ("oDice", "oBoulder"))
            lines[-1] += " X" + ";".join(f"{o.x:.5f},{o.y:.5f},{o.xVel:.5f},{o.yVel:.5f}"
                                         for o in every() if o._alive
                                         and (R.matches(o, R.res["oTreasure"]) or R.objs[o.object_index]["name"] == "oArrow"))
        if DBGV:                               # (DBGV=1: the cavemen's speeds, for debugging)
            lines[-1] += " w" + ";".join(f"{o.xVel:.4f},{o.yVel:.4f}" for o in every()
                                         if o._alive and R.objs[o.object_index]["name"] in (
                                             ("oCaveman", "oShopkeeper") if DBGV_S else ("oCaveman",)))
        st = ([getattr(G, n, 0) for n in STATS] + [arr("enemyDeaths", n) for n in (0, 1, 2, 3, 4, 5, 19, 23)]
              + [arr("miscDeaths", n) for n in range(7)] + [arr("enemyKills", n) for n in (0, 1, 2, 3, 4, 5, 19)])
        if not stats or st != stats[-1][1]:
            stats.append((k, st))
        if k in snaps:
            levelgen.render(R, str(out.with_name(f"player_{k}.png")), dump)
    out.write_text("\n".join(lines) + "\n")
    out.with_suffix(".stats").write_text("".join(f"{k} " + ",".join(f"{v:g}" for v in s) + "\n" for k, s in stats))
    print(f"{len(lines) - 1} steps -> {out}")
    print("unknown builtins:", dict(R.unknown.most_common(25)))
    print("other actions:", dict(R.actions.most_common(10)))
    print("missing variables:", dict(Bag.missing.most_common(20)))


if __name__ == "__main__":
    main()
