"""The items' kinds, one list for the cart's build (stbuild.py), the twin (playertwin.py,
levelgen.py) and the logs (playerlog.lua's maps are written from it). G1's plan:
build/team/g1/plan.md (the kind list), docs/PLAN.md G1.

A kind is the cart's item kind (src/items.asm's IK* tables, by index); its slot type is
the ET_ number its slot gets (src/enemies.asm). Kinds 0-13 are the cart's before G1;
14-31 are G1's (slot types 38-55, the original's THINGS order); 32 the dice (G2, slot type
56); 33 the idol (G3); 34, 35 the flare crate and the flare, 36, 37 the
lamps fallen (W2); 38 the mattock's head (G5); 39 Kali's ball.

Each row: object, slot type, log letter (the o field), the original's type string (what
scrHoldItem and scrStealItem test), its sprite's origin y (the slot keeps y less it),
held (1: held and used like a weapon: scrUseItem's branches) and the equipment flag it
gives when got (scrStealItem's global.has*), or None."""

# (object, slot type, letter, type string, origin y, weapon, equipment flag)
KINDS = [
    ("oRock", 24, "R", "Rock", 4, 0, None),
    ("oSkull", 25, "S", "Skull", 4, 0, None),
    ("oJar", 26, "J", "Jar", 8, 0, None),
    (None, 16, None, "Bomb", 4, 0, None),            # (a bomb: sBombArmed, made in play)
    (None, 19, None, "Arrow", 4, 0, None),           # (an arrow trap's arrow)
    ("oCrate", 27, "C", "Crate", 8, 0, None),
    ("oChest", 28, "T", "Chest", 8, 0, None),
    ("oLockedChest", 29, "L", "Locked Chest", 8, 0, None),
    ("oKey", 30, "K", "Key", 8, 0, None),
    ("oBombBag", 31, "B", "Bomb Bag", 6, 0, None),
    ("oRopePile", 32, "P", "Rope Pile", 5, 0, None),
    ("oBombBox", 33, "X", "Bomb Box", 8, 0, None),
    ("oDamsel", 34, None, "Damsel", 8, 0, None),
    ("oShotgun", 37, "G", "Shotgun", 4, 1, None),
    # G1's (build/team/g1/plan.md's kind list)
    ("oMattock", 38, "N", "Mattock", 6, 1, None),
    ("oJetpack", 39, "j", "Jetpack", 8, 0, "hasJetpack"),
    ("oCapePickup", 40, "c", "Cape", 8, 0, "hasCape"),
    ("oTeleporter", 41, "Y", "Teleporter", 12, 1, None),
    ("oGloves", 42, "g", "Gloves", 8, 0, "hasGloves"),
    ("oSpectacles", 43, "s", "Spectacles", 6, 0, "hasSpectacles"),
    ("oWebCannon", 44, "W", "Web Cannon", 4, 1, None),
    ("oPistol", 45, "F", "Pistol", 4, 1, None),
    ("oMitt", 46, "m", "Mitt", 8, 0, "hasMitt"),
    ("oPaste", 47, "p", "Paste", 6, 0, "hasStickyBombs"),
    ("oSpringShoes", 48, "b", "Spring Shoes", 6, 0, "hasSpringShoes"),
    ("oSpikeShoes", 49, "k", "Spike Shoes", 6, 0, "hasSpikeShoes"),
    ("oMachete", 50, "M", "Machete", 6, 1, None),
    ("oBow", 51, "A", "Bow", 8, 1, None),
    ("oCompass", 52, "o", "Compass", 6, 0, "hasCompass"),
    ("oParaPickup", 53, "a", "Parachute", 6, 0, "hasParachute"),
    ("oUdjatEye", 54, "U", "Udjat Eye", 6, 0, "hasUdjatEye"),
    ("oKapala", 55, "Z", "Kapala", 8, 0, "hasKapala"),   # (reserved: Kali's gift, G3)
    # G2's (build/team/g2/plan.md): the dice house's dice, logged D<value><rolled><rolling>
    ("oDice", 56, "D", "Dice", 8, 0, None),
    # G3's: the idol (EFACE bit 5 its trigger spent)
    ("oGoldIdol", 57, "I", "Gold Idol", 12, 0, None),
    # W2's: the flare crate and its flares (58: the boulder's slot type)
    ("oFlareCrate", 59, "q", "Flare Crate", 8, 0, None),
    ("oFlare", 60, "f", "Flare", 4, 0, None),
    # ... and a lamp whose block went (the red one, a kissing parlour's, gives no light)
    ("oLampItem", 61, "l", "Lamp", 12, 0, None),
    ("oLampRedItem", 62, "r", "Lamp", 12, 0, None),
    # G5's: the mattock's head, when it breaks
    ("oMattockHead", 63, "h", "Mattock Head", 4, 0, None),
    ("oBall", 64, "O", "Ball", 10, 0, None),
]
NEW_FIRST = 14                       # G1's first kind
# kinds the logs know before the cart builds them (the idol until G3-2; the dice joined
# KINDS in G2-5); stbuild.py doesn't see these
LATER = []

# the equipment flags (src: EQF $5FF8, EQF2 $5FF9; build/team/g1/plan.md G1-7): the
# original's global, then (register, bit)
EQUIP = {"hasSpectacles": (0, 0), "hasGloves": (0, 1), "hasMitt": (0, 2),
         "hasSpringShoes": (0, 3), "hasSpikeShoes": (0, 4), "hasCape": (0, 5),
         "hasJetpack": (0, 6), "hasCompass": (0, 7), "hasParachute": (1, 0),
         "hasStickyBombs": (1, 1), "hasUdjatEye": (1, 2), "hasKapala": (1, 3),
         "madeUdjatEye": (1, 4)}

BY_OBJECT = {k[0]: n for n, k in enumerate(KINDS) if k[0]}


def sprite_of(obj):
    """an object's sprite (its .txt in the dump's objects)."""
    import re
    from pathlib import Path
    t = (Path(__file__).resolve().parent.parent / "build" / "gmk" / "objects"
         / f"{obj}.txt").read_text(errors="replace")
    return re.search(r"^sprite (\S+)", t, re.M).group(1)


def letters_by_object():
    """object -> the o field's letter (the twin's ITEM_LETTER)."""
    return {k[0]: k[2] for k in KINDS + LATER if k[0] and k[2]}


def letters_by_type():
    """slot type -> letter (playerlog.lua's slot map)."""
    return {k[1]: k[2] for k in KINDS + LATER if k[2]}


def origin_y_by_type():
    """slot type -> its sprite's origin y (playerlog.lua's)."""
    return {k[1]: k[4] for k in KINDS}


def carry(spec):
    """SPL_CARRY: an object name (oPistol) or a number (the kind + 1, as before) ->
    (the cart's CARRY: kind + 1, the twin's global.pickupItem type string)."""
    if not spec:
        return 0, ""
    if spec.isdigit():
        n = int(spec)
        return n, (KINDS[n - 1][3] if n else "")
    n = BY_OBJECT[spec]
    return n + 1, KINDS[n][3]


def equip(spec):
    """SPL_EQUIP: names (hasCape,hasJetpack or cape,jetpack) or hex (EQF2EQF, 4 digits) ->
    ((EQF, EQF2), {global: 1})."""
    if not spec:
        return (0, 0), {}
    regs = [0, 0]
    if all(c in "0123456789abcdefABCDEF" for c in spec) and len(spec) == 4:
        v = int(spec, 16)
        regs = [v & 255, v >> 8]
    else:
        for w in spec.split(","):
            w = w.strip()
            name = w if w in EQUIP else next(g for g in EQUIP if g.lower() in ("has" + w.lower(), w.lower()))
            r, b = EQUIP[name]
            regs[r] |= 1 << b
    glob = {g: 1 for g, (r, b) in EQUIP.items() if regs[r] >> b & 1}
    return (regs[0], regs[1]), glob
