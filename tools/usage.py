"""What the game uses: reachability over the dumped project.

  usage.py build/gmk [--rooms rLevel,rLoadLevel,...] [--out build/usage.json]

Roots: the given rooms (default all), each room's instances, creation code and tiles.
Edges: an object reaches its sprite, mask, parent, children (GM's `with oParent` and
collisions reach children), and every resource named in its events' code or run by an
Execute Script action; a script reaches every resource named in its code. Names come from
gml.tokenize (comments and strings skipped). Strings are listed separately in case code
builds names at run time (execute_string, asset lookups).
"""
import argparse
import json
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import gml  # noqa: E402


def idents(src):
    try:
        toks = gml.tokenize(src)
    except gml.GmlError:
        return set(), set()
    return ({v for k, v in toks if k == "id"}, {v for k, v in toks if k == "str"})


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dump")
    ap.add_argument("--rooms")
    ap.add_argument("--out")
    a = ap.parse_args()
    root = Path(a.dump)
    idx = json.loads((root / "index.json").read_text())
    objs = json.loads((root / "objects.json").read_text())
    rooms = json.loads((root / "rooms.json").read_text())
    kind = {}
    for k in ("sprites", "backgrounds", "objects", "scripts", "rooms", "fonts", "sounds",
              "paths", "timelines"):
        for n in idx.get(k, []):
            if n:
                kind[n] = k
    by_index = {k: idx.get(k, []) for k in ("sprites", "backgrounds", "objects", "scripts")}
    children = {}
    for n, o in objs.items():
        if o["parent"] >= 0:
            children.setdefault(by_index["objects"][o["parent"]], []).append(n)

    code_names = {}
    strings_seen = Counter()
    for n in idx["scripts"]:
        if n:
            ids, strs = idents((root / "scripts" / f"{n}.gml").read_text(encoding="latin-1"))
            code_names[n] = ids
            strings_seen.update(strs)
    for n, o in objs.items():
        ids = set()
        for et, num, acts in o["events"]:
            if et == 4 and 0 <= num < len(by_index["objects"]):  # collision event
                ids.add(by_index["objects"][num])
            for act in acts:
                if act[0] == "code":
                    i2, s2 = idents(act[1])
                    ids |= i2
                    strings_seen.update(s2)
                elif act[0] == "action":
                    for arg in act[4]:
                        if arg.isdigit() and act[3] == "action_execute_script" and \
                                arg is act[4][0]:
                            ids.add(by_index["scripts"][int(arg)])
                        else:
                            i2, _ = idents(arg)
                            ids |= i2
        if o["sprite"] >= 0:
            ids.add(by_index["sprites"][o["sprite"]])
        if o["mask"] >= 0:
            ids.add(by_index["sprites"][o["mask"]])
        if o["parent"] >= 0:
            ids.add(by_index["objects"][o["parent"]])
        ids |= set(children.get(n, []))
        code_names[n] = ids

    wanted = a.rooms.split(",") if a.rooms else [r for r in idx["rooms"] if r]
    seen = set()
    todo = []
    for r in wanted:
        seen.add(r)
        rm = rooms[r]
        for x, y, oi, cc in rm["inst"]:
            todo.append(by_index["objects"][oi])
            ids, _ = idents(cc)
            todo.extend(ids)
        for t in rm["tiles"]:
            todo.append(by_index["backgrounds"][t[2]])
        for b in rm.get("bgs", []):
            todo.append(by_index["backgrounds"][b["bg"]])
        ids, _ = idents(rm["creation"])
        todo.extend(ids)
    while todo:
        n = todo.pop()
        if n in seen or n not in kind:
            continue
        seen.add(n)
        if a.rooms and kind[n] == "rooms" and n not in wanted:
            continue  # room_goto targets: not followed when rooms are given
        todo.extend(code_names.get(n, ()))

    report = {}
    for k in ("objects", "sprites", "backgrounds", "scripts", "rooms"):
        names = [n for n in idx[k] if n]
        unused = sorted(n for n in names if n not in seen)
        report[k] = dict(total=len(names), used=len(names) - len(unused), unused=unused)
    # sprite frames and bytes of what's unused
    si = idx["sprite_info"]
    uf = sum(si[n]["frames"] for n in report["sprites"]["unused"])
    report["sprites"]["unused_frames"] = uf
    report["sprites"]["used_frames"] = sum(v["frames"] for n, v in si.items()
                                           if n not in report["sprites"]["unused"])
    dyn = [s for s in strings_seen if s in kind]
    report["strings_that_name_resources"] = sorted(dyn)
    for k in ("objects", "sprites", "backgrounds", "scripts", "rooms"):
        r = report[k]
        print(f"{k}: {r['used']} of {r['total']} used; unused {len(r['unused'])}")
    print(f"sprite frames: used {report['sprites']['used_frames']}, "
          f"unused {report['sprites']['unused_frames']}")
    print("strings naming resources:", dyn[:40])
    if a.out:
        Path(a.out).write_text(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
