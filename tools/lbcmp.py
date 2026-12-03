"""Check the cart's level builder (src/levelbuild.asm, bank 6) against its model
(tools/levelbuild.py), byte for byte, on the cart generator's own output.

  python -I tools/lbcmp.py --level 1 --seed 0x12345678 [--seeds 20] [--dark]

Builds a test cart (src/lbtest.asm in the fixed bank: the generator in bank 5, then the
builder in bank 6), runs it windowless on the fork, and reads both chips' bank RAM: the
CPU's through the program space, MARIA's through the cart's RAM (its save item `m_ram`,
MARIA's half at $4000-$7FFF). The model builds the same level from the CPU's copy of the
generator's output (levelbuild.from_ram) and the two are compared:
- MARIA's characters ($4000-$4FFF) and map ($6000-$65FF);
- the CPU's logic map ($4000-$45FF) and the level's block (TABRAM, LVLEN bytes).
"""
import argparse
import os
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "a7800-toolkit" / "tools"))
import area  # noqa: E402
import gencmp  # noqa: E402
import levelbuild  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
MAME = gencmp.MAME

LUA = r"""
local M = manager.machine
local mem = M.devices[":maincpu"].spaces["program"]
local cart
for tag, dev in pairs(M.devices) do
  if tag:find("^:cartslot:") and dev.items and dev.items["0/m_ram"] then cart = dev end
end
local ram = emu.item(cart.items["0/m_ram"])
-- the CPU's half from the item too (offset = address - $4000): a read through the
-- window while the CPU's SYNC is up gets $FF (the fork's fetch check)
local function cpu(a) return ram:read(a - 0x4000) end
local n, tgen = 0, nil
FD = emu.register_frame_done(function()
  n = n + 1
  if cpu(0x7EFF) == 0xA5 and not tgen then tgen = M.time:as_double() end
  local d = cpu(0x7E3F)
  local g = cpu(0x7EFF)
  if d == 0xA5 or g == 0xEE or n > 4000 then
    local f = io.open(os.getenv("O"), "wb")
    for a = 0x4000, 0x7FFF do f:write(string.char(cpu(a))) end
    for a = 0x4000, 0x7FFF do f:write(string.char(ram:read(a))) end
    f:close()
    local g2 = io.open(os.getenv("O") .. ".times", "w")
    g2:write(string.format("%.6f %.6f", tgen or -1, M.time:as_double()))
    g2:close()
    M:exit()
  end
end)
"""


def run(level, seed, rd, A, no_dark=True):
    rd.mkdir(parents=True, exist_ok=True)
    code, bsym = levelbuild.assemble_builder(A, gencmp.equates(ROOT / "src" / "gen.asm"))
    sym, _ = gencmp.build(level, seed, rd / "lbtest.a78", no_dark=no_dark,
                          fixed_src="lbtest.asm", banks={6: code})
    (rd / "ui.ini").write_text("skip_warnings 1\n")
    (rd / "lbdump.lua").write_text(LUA)
    env = dict(os.environ, O=str(rd / "ram.bin"))
    r = subprocess.run([MAME, "a7800", "-cart", str(rd / "lbtest.a78"), "-bios", "skip",
                        "-skip_gameinfo", "-video", "none", "-sound", "none", "-nothrottle",
                        "-inipath", ".", "-cfg_directory", "cfg", "-nvram_directory", "nv",
                        "-autoboot_script", str(rd / "lbdump.lua")],
                       cwd=rd, env=env, capture_output=True, text=True, timeout=600)
    warn = [ln for ln in (r.stdout + r.stderr).splitlines() if "bankset" in ln.lower()]
    b = (rd / "ram.bin").read_bytes()
    t = [float(v) for v in (rd / "ram.bin.times").read_text().split()]
    return b[:0x4000], b[0x4000:], sym, bsym, warn, t


def compare(level, seed, rd, A, no_dark=True, quiet=False):
    cpu, maria, sym, bsym, warn, (tg, tb) = run(level, seed, rd, A, no_dark)
    out = []
    if warn:
        out.append(f"rules warnings: {warn}")
    if cpu[0x7EFF - 0x4000] == 0xEE:
        out.append("a BRK (the generator or the builder)")
    elif cpu[0x7E3F - 0x4000] != 0xA5:
        out.append("the builder did not finish")
    else:
        out.append(f"built in {(tb - tg) * 1000:.0f} ms after the generator "
                   f"({(tg) * 1000:.0f} ms)")
    G = levelbuild.from_ram(cpu[0x2000:], sym)
    LV = levelbuild.level(G, A)
    chars, mp, lm = levelbuild.image(LV)
    blk = levelbuild.block(LV)
    T = levelbuild.TABRAM

    def cmp(name, got, want, base):
        d = [i for i in range(len(want)) if got[i] != want[i]]
        out.append(f"{name}: " + ("same" if not d else
                                  f"{len(d)} bytes differ; first ${base + d[0]:04X}: cart "
                                  f"{got[d[0]]:02X} model {want[d[0]]:02X}"))
    cmp("characters", maria[0x0000:0x1000], chars, 0x4000)
    rows = b"".join(maria[0x10D6 + 256 * y:0x10D6 + 256 * y + levelbuild.W]
                    for y in range(levelbuild.H))
    cmp("map", rows, mp[:len(rows)], 0x50D6)
    cmp("logic map", cpu[0x0000:0x0600], lm, 0x4000)
    cmp("level block", cpu[T - 0x4000:T - 0x4000 + len(blk)], blk, T)
    # the play state the builder leaves (a preloaded level gets the model's: bank 3)
    gimg, oimg, dimg = levelbuild.runtime_image(G, LV, A)
    nov = gimg[0x1E00]
    cmp("overlays", cpu[0x0600:0x0600 + nov] + cpu[0x0700:0x0700 + nov] + cpu[0x0800:0x0800 + nov],
        oimg[0:nov] + oimg[0x100:0x100 + nov] + oimg[0x200:0x200 + nov], 0x4600)
    cmp("one-layer stacks, palettes", cpu[0x0A40:0x0B00], dimg[0x40:0x100], 0x4A40)
    cmp("counts (NOV, NCH)", cpu[0x3E00:0x3E02], gimg[0x1E00:0x1E02], 0x7E00)
    out.append(f"({LV.nchars} characters, {len(LV.table)} still parts, {len(LV.enemies)} "
               f"enemies, {len(LV.pblocks)} push blocks)")
    if not quiet:
        print(f"level {level} seed {seed:#010x} (bank 6: {bsym['lb_build']:#06x}..)")
        for ln in out:
            print("  " + ln)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--level", type=int, default=1)
    ap.add_argument("--seed", type=lambda v: int(v, 0), default=0x12345678)
    ap.add_argument("--seeds", type=int, default=1)
    ap.add_argument("--dark", action="store_true")
    a = ap.parse_args()
    A = area.Area()
    bad = 0
    times = []
    for k in range(a.seeds):
        seed = (a.seed + k * 0x9E3779B9) & 0xFFFFFFFF or 1
        out = compare(a.level, seed, ROOT / "build" / "lb" / f"s{k}", A, not a.dark,
                      quiet=a.seeds > 1)
        ok = all(not ln.endswith(("differ", "finish")) and "bytes differ" not in ln
                 and "BRK" not in ln and "rules" not in ln for ln in out)
        for ln in out:
            if ln.startswith("built in"):
                times.append(float(ln.split()[2]))
        if not ok:
            bad += 1
            if a.seeds > 1:
                print(f"seed {seed:#010x}:")
                for ln in out:
                    print("  " + ln)
    if a.seeds > 1:
        print(f"{a.seeds - bad} of {a.seeds} seeds the same"
              + (f"; built in {min(times):.0f}-{max(times):.0f} ms" if times else ""))


if __name__ == "__main__":
    main()
