"""Check the cart's level generator (src/gen.asm) against the original's generator on the
same random numbers (tools/gentwin.py).

  python -I tools/gencmp.py --level 1 --seed 0x12345678 [--seeds 20]

Builds a test cart (src/gentest.asm in the fixed bank, src/gen.asm in bank 5) for each
seed, runs it windowless on the fork until the generator is done, reads the CPU's bank
RAM, and compares at every stage the cart has: the random numbers (calls, state), then at
its last stage the room path, the grid (kind, sprite, invincible) and the solids' order.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "a7800-toolkit" / "tools"))
import asm  # noqa: E402
import gentwin  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
MAME = os.environ.get("MAME", os.path.expanduser("~/Documents/mame-fork/a78.exe"))
BANK = 0x4000
GW = 43
STAGES = ["init", "borders", "path", "rooms", "entities", "walls", "end"]
KINDS = {"oBrick": 1, "oBlock": 2, "oPushBlock": 3, "oLadderOrange": 4, "oLadderTop": 5,
         "oSpikes": 6, "oEntrance": 7, "oExit": 8, "oAltarLeft": 9, "oAltarRight": 10,
         "oSacAltarLeft": 11, "oSacAltarRight": 12, "oSolid": 13, "oBrickSmooth": 14, "oSign": 15,
         "oArrowTrapLeft": 16, "oArrowTrapRight": 17, "oArrowTrapLeftLit": 16 | 0x20,
         "oArrowTrapRightLit": 17 | 0x20}
SIGN_SPR = {"sSignGeneral": 0, "sSignBomb": 1, "sSignWeapon": 2, "sSignRare": 3,
            "sSignClothing": 4, "sSignCraps": 5, "sSignKissing": 6}
# the things (GO_* in src/gen.asm), by code
THINGS = ["", "oSnake", "oChest", "oGoldIdol", "oGiantTikiHead", "oKaliHead", "oLamp", "oLampRed",
          "oShopkeeper", "oDice", "oDamsel", "oRubyBig", "oSapphireBig", "oEmeraldBig", "oMattock",
          "oJetpack", "oCapePickup", "oShotgun", "oTeleporter", "oGloves", "oSpectacles",
          "oWebCannon", "oPistol", "oMitt", "oPaste", "oSpringShoes", "oSpikeShoes", "oMachete",
          "oBombBox", "oBow", "oCompass", "oParaPickup", "oRopePile", "oBombBag", "oRock", "oJar",
          "oWeb", "oCrate", "oLockedChest", "oFakeBones", "oBones", "oSkull", "oGoldBar",
          "oGoldBars", "oGiantSpiderHang", "oBat", "oSpiderHang", "oScarab", "oCaveman", "oKey",
          "oFlareCrate", "oRubble", "oRubbleSmall"]
TREASURE = {"oGoldBar", "oGoldBars", "oEmeraldBig", "oSapphireBig", "oRubyBig"}
ENEMY = {"oSnake", "oShopkeeper", "oGiantSpiderHang", "oBat", "oSpiderHang", "oScarab", "oCaveman"}


def gen_tables():
    """The generator's tables from the dump: rooms by cell, squares, the things' classes
    and boxes (their sprites' boxes less the origin, inclusive)."""
    import json
    info = json.load(open(ROOT / "build" / "gmk" / "index.json"))["sprite_info"]
    objs = {}
    for f in (ROOT / "build" / "gmk" / "objects").glob("*.txt"):
        m = re.search(r"^sprite (\S+)", f.read_text(errors="replace"), re.M)
        objs[f.stem] = m.group(1) if m else None
    rx = [0 if x * 16 < 176 else 1 if x * 16 < 336 else 2 if x * 16 < 496 else 3 for x in range(GW)]
    ry = [0 if y * 16 < 144 else 1 if y * 16 < 272 else 2 if y * 16 < 400 else 3 if y * 16 < 528
          else 4 for y in range(56)]
    cls, b = [0], [(0, 0, 0, 0)]
    for name in THINGS[1:]:
        cls.append((1 if name in TREASURE else 0) | (2 if name == "oChest" else 0)
                   | (4 if name in ENEMY else 0))
        si = info[objs[name]]
        (ox, oy), (l, r, bt, t) = si["origin"], si["bbox_lrbt"]
        b.append((l - ox, r - ox, t - oy, bt - oy))

    def tab(name, vals):
        return [f"{name}:"] + [f"    .byte {','.join(f'${v & 0xFF:02X}' for v in vals[i:i + 16])}"
                               for i in range(0, len(vals), 16)]
    th = [0, 0] + [-(-65536 // n) for n in range(2, 256)]    # ceil(65536 / n)
    tsym = [0x31, 0x32, 0x4C, 0x50, 0x37, 0x34, 0x39, 0x41, 0x78, 0x61, 0x49, 0x42, 0x71, 0x2B,
            0x2E, 0x62, 0x6C, 0x4B, 0x6B, 0x69, 0x64, 0x44, 0x73, 0x53, 0x54, 0x4D, 0x51,
            0x57]                        # (src/gen.asm's TJLO, in its order)
    symix = [0] * 128
    for k, c in enumerate(tsym):
        symix[c] = k + 1
    return (tab("SYMIX", symix) + tab("RTHL", [v & 0xFF for v in th]) + tab("RTHH", [v >> 8 for v in th])
            + tab("ROOMX", rx) + tab("ROOMY", ry)
            + tab("SQGL", [v * v for v in range(64)]) + tab("SQGH", [(v * v) >> 8 for v in range(64)])
            + tab("SQCL", [v * v for v in range(64)]) + tab("SQCH", [(v * v) >> 8 for v in range(64)])
            + tab("TCLS", cls) + tab("TBX0", [v[0] for v in b]) + tab("TBX1", [v[1] for v in b])
            + tab("TBY0", [v[2] for v in b]) + tab("TBY1", [v[3] for v in b]))
BRICK_SPR = {"sBrick": 0, "sBrick2": 1, "sBrickGold": 2, "sBrickGoldBig": 3, "sCaveUp": 4,
             "sCaveUp2": 5, "sBrickDown": 6}

LUA = r"""
local M = manager.machine
local mem = M.devices[":maincpu"].spaces["program"]
local cart
for tag, dev in pairs(M.devices) do
  if tag:find("^:cartslot:") and dev.items and dev.items["0/m_ram"] then cart = dev end
end
-- the CPU's bank RAM from the cart's item (offset = address - $4000): a read through the
-- window while the CPU's SYNC is up gets $FF (the fork's fetch check)
local ram = emu.item(cart.items["0/m_ram"])
local function cpu(a) return ram:read(a - 0x4000) end
local n = 0
local tr = io.open(os.getenv("O") .. ".trace", "w")
local mk = io.open(os.getenv("O") .. ".marks", "w")
TAP = mem:install_write_tap(0x7FF0, 0x7FF1, "trace", function(a, d)
  if a == 0x7FF0 then tr:write(d, " ")
  else mk:write(string.format("%d %.6f ", d, M.time:as_double())) end
  return d
end)
FD = emu.register_frame_done(function()
  n = n + 1
  local d = cpu(0x7EFF)
  if d == 0xA5 or d == 0xEE or n > 3000 then
    local f = io.open(os.getenv("O"), "wb")
    for a = 0x6000, 0x7FFF do f:write(string.char(cpu(a))) end
    f:close()
    tr:close()
    mk:close()
    local g = io.open(os.getenv("O") .. ".frames", "w")
    g:write(string.format("%d %.6f", n, M.time:as_double()))
    g:close()
    M:exit()
  end
end)
"""


def equates(path):
    out = []
    for ln in path.read_text().splitlines():
        if re.match(r"^[A-Z][A-Z0-9_]*\s*=", ln):
            out.append(ln)
    return out


def build(level, seed, out, no_dark=True, fixed_src="gentest.asm", banks=None):
    """A test cart: the generator in bank 5, `fixed_src` in the fixed bank (with the
    generator's equates and the seed), and `banks` ({bank: bytes}) besides."""
    gen, gsym = assemble_gen()
    fx = equates(ROOT / "src" / "gen.asm") + [
        f"GSEED{k} = ${(seed >> (8 * k)) & 0xFF:02X}" for k in range(4)] + [
        f"GLEV = ${level:02X}", f"GNOD = ${1 if no_dark else 0:02X}",
        f"GSEQ1 = ${__import__('g1kinds').equip(os.environ.get('SPL_EQUIP', ''))[0][1]:02X}",
        "GSCRM = $%02X" % ((0x80 if os.environ.get("SPL_CRIME", "").startswith("m") else 0)
                           | int(os.environ.get("SPL_CRIME", "").lstrip("m") or 0))]
    fx += (ROOT / "src" / fixed_src).read_text().splitlines()
    af = asm.Assembler()
    fixed = bytes(af.assemble(fx))
    assert len(fixed) == BANK
    cpu = bytearray(b"\xFF" * (8 * BANK))
    cpu[5 * BANK:5 * BANK + len(gen)] = gen
    for k, b in (banks or {}).items():
        cpu[k * BANK:k * BANK + len(b)] = b
    cpu[7 * BANK:8 * BANK] = fixed
    body = bytes(cpu) + bytes(8 * BANK)
    h = bytearray(128)
    h[0] = 3
    h[1:17] = b"ATARI7800".ljust(16, b"\0")
    h[17:49] = b"Spelunky 7800 gen test".ljust(32, b"\0")
    h[49:53] = len(body).to_bytes(4, "big")
    h[53:55] = (0xE002).to_bytes(2, "big")
    h[55] = 1
    h[100:128] = b"ACTUAL CART DATA STARTS HERE"
    out.write_bytes(bytes(h) + body)
    return gsym, len(gen)


def assemble_gen():
    """src/gen.asm with its tables: (bank 5's bytes, symbols)."""
    gen_src = (ROOT / "src" / "gen.asm").read_text().splitlines()
    rows = ([f"GROWL:"] + [f"    .byte ${(0x6000 + y * GW) & 0xFF:02X}" for y in range(56)]
            + [f"GROWH:"] + [f"    .byte ${(0x6000 + y * GW) >> 8:02X}" for y in range(56)])
    import roomdata
    rooms = roomdata.asm_tables(roomdata.roomdata(ROOT / "build" / "gmk" / "scripts" / "scrRoomGen.gml"))
    lines = []
    for ln in gen_src:
        lines += rows + rooms + gen_tables() if ln.strip() == ";@GENTABLES" else [ln]
    ag = asm.Assembler()
    gen = bytes(ag.assemble(lines))
    assert len(gen) <= BANK, f"the generator's bank is {len(gen)} bytes"
    return gen, ag.sym


def run_cart(cart, rd):
    (rd / "ui.ini").write_text("skip_warnings 1\n")
    (rd / "gendump.lua").write_text(LUA)
    env = dict(os.environ, O=str(rd / "ram.bin"))
    r = subprocess.run([MAME, "a7800", "-cart", str(cart), "-bios", "skip", "-skip_gameinfo",
                        "-video", "none", "-sound", "none", "-nothrottle", "-inipath", ".",
                        "-cfg_directory", "cfg", "-nvram_directory", "nv",
                        "-autoboot_script", str(rd / "gendump.lua")],
                       cwd=rd, env=env, capture_output=True, text=True, timeout=600)
    warn = [ln for ln in (r.stdout + r.stderr).splitlines() if "bankset" in ln.lower()]
    return (rd / "ram.bin").read_bytes(), warn


def compare(level, seed, rd, quiet=False, no_dark=True):
    rd.mkdir(parents=True, exist_ok=True)
    snaps = gentwin.run(str(ROOT / "build" / "gmk"), level, seed, no_dark=no_dark)
    sym, size = build(level, seed, rd / "gentest.a78", no_dark=no_dark)
    ram, warn = run_cart(rd / "gentest.a78", rd)

    def rd8(a):
        return ram[a - 0x6000]
    out = []
    if warn:
        out.append(f"rules warnings: {warn}")
    done = rd8(sym["GDONE"])
    if done == 0xEE:
        out.append("the cart reached a part not ported yet (BRK)")
    elif done != 0xA5:
        out.append(f"the cart did not finish (GDONE {done:02X})")
    # the stages the cart marks: GSTG + 7 k
    nst = (sym.get("GSTGN") or 3)
    last = None
    for k in range(nst):
        a = sym["GSTG"] + 7 * k
        calls = rd8(a) | rd8(a + 1) << 8 | rd8(a + 2) << 16
        state = rd8(a + 3) | rd8(a + 4) << 8 | rd8(a + 5) << 16 | rd8(a + 6) << 24
        t = snaps[STAGES[k]]
        ok = calls == t["calls"] and state == t["state"]
        out.append(f"stage {STAGES[k]:8s} calls {calls:5d}/{t['calls']:5d} state "
                   f"{state:08X}/{t['state']:08X} {'ok' if ok else 'DIFFER'}")
        last = STAGES[k]
    t = snaps[last]
    # every call's range, in order (the cart's trace against the original's)
    trf = Path(str(rd / "ram.bin") + ".trace")
    ctr = [int(x) for x in trf.read_text().split()] if trf.exists() else []
    tcalls = snaps["calls"][:len(ctr)] if last != "end" else snaps["calls"]
    if snaps["from"]:                    # (a level left half made before it: the last one's)
        tcalls = snaps["calls"][snaps["from"]:]
        ctr = ctr[-len(tcalls):]
    k = next((i for i in range(min(len(ctr), len(tcalls))) if ctr[i] != tcalls[i][0]), None)
    if k is None and len(ctr) == len(tcalls):
        out.append(f"calls: all {len(ctr)} ranges the same")
    else:
        k = min(len(ctr), len(tcalls)) if k is None else k
        out.append(f"calls DIFFER at {k}: cart {ctr[k] if k < len(ctr) else '-'} original "
                   f"{tcalls[k] if k < len(tcalls) else '-'}")
    # the path
    cp = [[rd8(sym["GPATH"] + x + 4 * y) for x in range(4)] for y in range(5)]
    out.append("path " + ("ok" if cp == t["path"] else f"DIFFER cart {cp} original {t['path']}"))
    # the grid
    diffs = []
    rows = 34
    for y in range(rows):
        for x in range(GW):
            c = rd8(0x6000 + y * GW + x)
            f = rd8(sym["GFLG"] + y * GW + x) & 3
            objs = [o for o in t["grid"].get(f"{x},{y}", []) if o[0] in KINDS]
            if objs:
                o = objs[0]
                want = KINDS[o[0]] | (BRICK_SPR.get(o[1], 0) << 5 if o[0] == "oBrick" else 0)                     | (SIGN_SPR.get(o[1], 0) << 5 if o[0] == "oSign" else 0)
                wf = o[2]
            else:
                want, wf = 0, 0
            if c != want or (f & 3) != wf:
                diffs.append((x, y, c, f, want, wf, objs))
    other = sorted({o[0] for v in t["grid"].values() for o in v if o[0] not in KINDS})
    out.append(f"grid: {len(diffs)} cells differ" + (f"; first {diffs[:3]}" if diffs else "")
               + (f"; not compared: {other}" if other else ""))
    # the walls' overhangs (bgCaveTop: GFLG bits 5-6) and the extras (GEXT), by the stage
    if "tiles" in t and STAGES.index(last) >= STAGES.index("walls"):
        want = {}
        for bg, l, tp, x, y in t["tiles"]:
            if bg == "bgCaveTop":
                want[(int(x) // 16, int(y) // 16)] = 1 + int(l) // 16
            elif bg == "bgWanted":        # (a poster: bits 5-7)
                want[(int(x) // 16, int(y) // 16)] = 3
        bad = 0
        for y in range(rows):
            for x in range(GW):
                f = (rd8(sym["GFLG"] + y * GW + x) >> 5) & 3
                if f != want.get((x, y), 0):
                    bad += 1
        out.append(f"overhangs: {bad} cells differ")
    if "tiles" in t and STAGES.index(last) >= STAGES.index("end"):
        te = [(int(l) // 32, int(x) // 16, int(y) // 16) for bg, l, tp, x, y in t["tiles"] if bg == "bgExtras"]
        ce = [(rd8(sym["GEXT"] + 3 * k), rd8(sym["GEXT"] + 3 * k + 1), rd8(sym["GEXT"] + 3 * k + 2))
              for k in range(20)]
        out.append("extras " + ("ok" if te == ce else f"DIFFER cart {ce[:3]} original {te[:3]}"))
    # the things, in creation order
    nt = rd8(sym["GNOFF"])
    ct = []
    for k in range(nt):
        e = [rd8(sym["GOFF"] + 6 * k + j) for j in range(6)]
        if e[0] == 0:
            continue                  # (destroyed)
        sx = e[4] - 256 if e[4] > 127 else e[4]
        sy = e[5] - 256 if e[5] > 127 else e[5]
        name = THINGS[e[0]] if e[0] < len(THINGS) else f"?{e[0]}"
        extra = (f"sKaliHead{e[1] + 1}" if name == "oKaliHead" else
                 "forSale" if e[1] == 1 and name not in ("oShopkeeper", "oDice", "oGiantTikiHead") else "")
        ct.append((name, e[2] * 16 + sx, e[3] * 16 + sy, extra))
    tt = [(o[0], int(o[2]), int(o[3]), o[1] if o[0] == "oKaliHead" else
           "forSale" if len(o) > 4 and o[4] else "") for o in t["things"]
          if o[0] not in ("oRubble", "oRubbleSmall")]     # (the cart keeps only rubble's rolls)
    if os.environ.get("SPL_CRIME") and tt and tt[-1][0] == "oShopkeeper":
        tt.pop()                      # (the exit's, for a criminal: the level's start makes him)
    first = next((k for k in range(min(len(ct), len(tt))) if ct[k] != tt[k]), None)
    out.append(f"things: cart {len(ct)} original {len(tt)}"
               + ("" if first is None and len(ct) == len(tt) else
                  f"; first difference at {first}: cart {ct[first] if first is not None and first < len(ct) else '-'}"
                  f" original {tt[first] if first is not None and first < len(tt) else '-'}"
                  if first is not None else f"; first difference at {min(len(ct), len(tt))}"))
    # the solids' order
    n = rd8(sym["GNSOL"]) | rd8(sym["GNSOLH"]) << 8
    cs = []
    for k in range(n):
        cx, cy = rd8(sym["GSOL"] + 2 * k), rd8(sym["GSOL"] + 2 * k + 1)
        if cx != 0xFF:
            cs.append(f"{cx},{cy}")
    ts = t["sol"]
    first = next((k for k in range(min(len(cs), len(ts))) if cs[k] != ts[k]), None)
    out.append(f"solids: cart {len(cs)} original {len(ts)}"
               + ("" if first is None and len(cs) == len(ts) else f"; first difference at {first}"))
    # the level's cells built from the cart's output (levelbuild) against the original's
    if last == "end":
        import levelbuild
        cart = levelbuild.cells(levelbuild.from_ram(ram, sym))
        orig = levelbuild.cells(levelbuild.from_twin(snaps["_R"]))
        nd = sum(1 for c in set(cart) | set(orig) if cart.get(c) != orig.get(c))
        out.append(f"cells: {nd} cells differ")
    if not quiet:
        print(f"level {level} seed {seed:#010x} (bank 5: {size} bytes)")
        for ln in out:
            print("  " + ln)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=lambda v: int(v, 0), default=0x12345678)
    ap.add_argument("--seeds", type=int, default=1, help="this many seeds from --seed on")
    ap.add_argument("--dark", action="store_true", help="noDarkLevel false: dark levels can happen")
    ap.add_argument("--tag", default="", help="the run folder's prefix: one each for runs side by side")
    a = ap.parse_args()
    bad = 0
    for k in range(a.seeds):
        seed = (a.seed + k * 0x9E3779B9) & 0xFFFFFFFF or 1
        out = compare(a.level, seed, ROOT / "build" / "gen" / f"{a.tag}s{k}", quiet=a.seeds > 1,
                      no_dark=not a.dark)
        if any("DIFFER" in ln or "BRK" in ln or "not finish" in ln or "first difference" in ln
               or "rules warnings" in ln
               or (re.match(r"^(grid|overhangs|cells): \d+ cells differ", ln)
                   and not re.match(r"^(grid|overhangs|cells): 0 cells", ln)) for ln in out):
            bad += 1
            if a.seeds > 1:
                print(f"seed {seed:#010x}:")
                for ln in out:
                    print("  " + ln)
    if a.seeds > 1:
        print(f"{a.seeds - bad} of {a.seeds} seeds match")


if __name__ == "__main__":
    main()
