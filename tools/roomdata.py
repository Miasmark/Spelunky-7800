"""The rooms' data for the cart's level generator, from the original's scrRoomGen*.gml.

  python -I tools/roomdata.py [build/gmk/scripts/scrRoomGen.gml]   (prints a summary)

roomdata(path) returns the templates (80 characters each, in source order), each room
type's case table (n -> one template, or a rand(1,2) pair of two), the shops' templates
and the obstacle chunks; asm_tables() writes them as the generator's tables:

  TPLLO/TPLHI   the templates' addresses; TPL0.. the templates, 80 symbols each packed by
                runs: a byte is the symbol's number in TPSYM * 8 + how many more (0-7)
  TPSYM         the symbols (ASCII)
  RT_START, RT_END, RT_SIDE, RT_MAIN1, RT_MAIN3, RT_DROP: a byte a case (n = 1 first):
                the template's number, + $80 for a pair (the second is the next one)
  RT_SHOP4/5    the shop's template, Craps' and Kissing's (3 bytes)
  RT_SNAKE8/9   the snake pit's middle and bottom
  OBS8, OBS5, OBS6: the obstacle chunks, 15 bytes each (three rows of five)
"""
import re
import sys
from pathlib import Path

BRANCHES = [  # (name, the text that opens the branch)
    ("START", "if (scrGetRoomX(x) == global.startRoomX and scrGetRoomY(y) == global.startRoomY)"),
    ("END", "else if (scrGetRoomX(x) == global.endRoomX and scrGetRoomY(y) == global.endRoomY)"),
    ("SIDE", "else if (roomPath == 0) // side room"),
    ("MAIN1", "else if (roomPath == 0 or roomPath == 1) // main room"),
    ("MAIN3", "else if (roomPath == 3) // main room"),
    ("SHOP4", "else if (roomPath == 4) // shop"),
    ("SHOP5", "else if (roomPath == 5) // shop"),
    ("SNAKE8", "else if (roomPath == 8) // snake pit"),
    ("SNAKE9", "else if (roomPath == 9) // snake pit bottom"),
    ("DROP", "else // drop"),
]
END_MARK = "// Add obstacles"
TPL = re.compile(r'strTemp = "([^"]{80})"')


def roomdata(path):
    src = Path(path).read_text(errors="replace")
    templates = []

    def tpl(s):
        templates.append(s)
        return len(templates) - 1
    starts = [src.index(open_) for _, open_ in BRANCHES] + [src.index(END_MARK)]
    assert starts == sorted(starts)
    tables, shops, snakes = {}, {}, {}
    for k, (name, _) in enumerate(BRANCHES):
        seg = src[starts[k]:starts[k + 1]]
        if name.startswith("SHOP"):
            base = TPL.search(seg)
            cases = dict((int(n), body) for n, body in re.findall(r"case (\d+):\s*\{([^{}]*)\}", seg))
            craps, kiss = TPL.search(cases[6]), TPL.search(cases[7])
            shops[name] = (tpl(base.group(1)), tpl(craps.group(1)), tpl(kiss.group(1)))
            continue
        if name.startswith("SNAKE"):
            m = TPL.findall(seg)
            assert len(m) == 1
            snakes[name] = tpl(m[0])
            continue
        cases = re.findall(r"case (\d+):\s*\{([^{}]*)\}", seg)
        if not cases:   # a case without braces around a pair: case 8: { if ... else ...; break; }
            raise SystemExit(f"{name}: no cases found")
        table = []
        for n, body in cases:
            assert int(n) == len(table) + 1, (name, n)
            ts = TPL.findall(body)
            if len(ts) == 1:
                table.append(tpl(ts[0]))
            elif len(ts) == 2:
                assert "rand(1,2) == 1" in body, (name, n)
                i = tpl(ts[0])
                tpl(ts[1])
                table.append(i | 0x80)
            else:
                raise SystemExit(f"{name} case {n}: {len(ts)} templates")
        tables[name] = table
    # the obstacles: three switches in order (8, 5, 6), each case three 5-wide rows
    obs_seg = src[src.index(END_MARK):]
    obs = {}
    for sym in ("8", "5", "6"):
        i = obs_seg.index(f'tile == "{sym}"')
        j = obs_seg.find("tile ==", i + 8)
        j = len(obs_seg) if j < 0 else j
        rows = re.findall(r'strObs1 = "(\d{5})"; strObs2 = "(\d{5})"; strObs3 = "(\d{5})"',
                          obs_seg[i:j])
        obs[sym] = ["".join(r) for r in rows]
    return dict(templates=templates, tables=tables, shops=shops, snakes=snakes, obs=obs)


def asm_tables(d):
    out = []

    def byte_lines(vals):
        return [f"    .byte {','.join(f'${v & 0xFF:02X}' for v in vals[i:i + 16])}"
                for i in range(0, len(vals), 16)]
    for name, table in d["tables"].items():
        out += [f"RT_{name}:"] + byte_lines(table)
    for name, (a, b, c) in d["shops"].items():
        out += [f"RT_{name}:"] + byte_lines([a, b, c])
    for name, v in d["snakes"].items():
        out += [f"RT_{name}:"] + byte_lines([v])
    for sym, chunks in d["obs"].items():
        out += [f"OBS{sym}:"] + byte_lines([ord(c) for c in "".join(chunks)])
    n = len(d["templates"])
    out += ["TPLLO:"] + byte_lines([0] * n) + ["TPLHI:"] + byte_lines([0] * n)
    syms = sorted(set("".join(d["templates"])))
    assert len(syms) <= 32
    out += ["TPSYM:"] + byte_lines([ord(c) for c in syms])
    for k, t in enumerate(d["templates"]):
        runs = []
        for c in t:
            if runs and runs[-1] >> 3 == syms.index(c) and runs[-1] & 7 < 7:
                runs[-1] += 1
            else:
                runs.append(syms.index(c) << 3)
        assert "".join(syms[r >> 3] * ((r & 7) + 1) for r in runs) == t and len(t) == 80
        out += [f"TPL{k}:"] + byte_lines(runs)
    # the address tables, filled by name (the assembler takes <label and >label)
    lo = [f"    .byte <TPL{k}" for k in range(n)]
    hi = [f"    .byte >TPL{k}" for k in range(n)]
    i = out.index("TPLLO:")
    out[i + 1:i + 1 + len(byte_lines([0] * n))] = lo
    i = out.index("TPLHI:")
    out[i + 1:i + 1 + len(byte_lines([0] * n))] = hi
    return out


if __name__ == "__main__":
    p = sys.argv[1] if len(sys.argv) > 1 else "build/gmk/scripts/scrRoomGen.gml"
    d = roomdata(p)
    print(len(d["templates"]), "templates")
    for k, v in d["tables"].items():
        print(f"  {k:6s} {len(v):2d} cases, pairs at {[i + 1 for i, e in enumerate(v) if e & 0x80]}")
    print("  shops", d["shops"], "snakes", d["snakes"])
    print("  obstacles", {k: len(v) for k, v in d["obs"].items()})
    print("  symbols", "".join(sorted(set("".join(d["templates"])))))
    print("  table bytes", sum(1 for ln in asm_tables(d) for _ in ln.split(",") if ".byte" in ln))
