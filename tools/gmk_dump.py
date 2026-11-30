"""Dump a Game Maker 8 (.gmk, version 800) project into plain files.

Writes, under the output folder:
  scripts/<name>.gml            every script's code
  objects/<name>.txt            sprite, parent, depth, and each event's code actions
  sprites/<name>_<n>.png        every sprite's subimages (raw BGRA in the file)
  backgrounds/<name>.png        backgrounds and tilesets
  rooms/<name>.txt              size, views, creation code, instances, tiles
  sounds.txt                    sound names and file names
  index.json                    names by resource index

Format after LateralGM's GmFileReader. Each resource in a v800 file is its own
zlib block (int length + data). Usage: gmk_dump.py spelunky.gmk outdir
"""
import json
import os
import struct
import sys
import zlib
from pathlib import Path


class R:
    def __init__(self, data):
        self.d = data
        self.p = 0

    def i4(self):
        v = struct.unpack_from("<i", self.d, self.p)[0]
        self.p += 4
        return v

    def b(self):
        return self.i4() != 0

    def f8(self):
        v = struct.unpack_from("<d", self.d, self.p)[0]
        self.p += 8
        return v

    def s(self):
        n = self.i4()
        v = self.d[self.p:self.p + n].decode("latin-1")
        self.p += n
        return v

    def raw(self, n):
        v = self.d[self.p:self.p + n]
        self.p += n
        return v

    def block(self):
        n = self.i4()
        return R(zlib.decompress(self.raw(n)))


def png(path, w, h, bgra):
    """Write a 32-bit RGBA PNG from BGRA bytes."""
    rows = []
    for y in range(h):
        row = bytearray(b"\x00")
        line = bgra[y * w * 4:(y + 1) * w * 4]
        for x in range(w):
            bb, gg, rr, aa = line[x * 4:x * 4 + 4]
            row += bytes((rr, gg, bb, aa))
        rows.append(bytes(row))

    def chunk(t, c):
        return (struct.pack(">I", len(c)) + t + c +
                struct.pack(">I", zlib.crc32(t + c) & 0xFFFFFFFF))

    out = b"\x89PNG\r\n\x1a\n"
    out += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    out += chunk(b"IDAT", zlib.compress(b"".join(rows), 9))
    out += chunk(b"IEND", b"")
    Path(path).write_bytes(out)


def safe(name):
    return "".join(c if c.isalnum() or c in "_-" else "_" for c in name) or "_"


EVENT_TYPES = ["create", "destroy", "alarm", "step", "collision", "keyboard",
               "mouse", "other", "draw", "keypress", "keyrelease", "trigger"]


def read_actions(r):
    r.i4()  # version 400
    acts = []
    for _ in range(r.i4()):
        r.i4()  # version 440
        lib = r.i4()
        aid = r.i4()
        kind = r.i4()
        r.b(); r.b(); r.b()  # may be relative, question, applies to something
        exec_type = r.i4()
        fn = r.s()
        code = r.s()
        r.i4()  # argument count used
        kinds = [r.i4() for _ in range(r.i4())]
        applies = r.i4()
        rel = r.b()
        args = [r.s() for _ in range(r.i4())]
        neg = r.b()
        acts.append(dict(lib=lib, id=aid, kind=kind, exec=exec_type, fn=fn,
                         code=code, kinds=kinds, applies=applies, rel=rel,
                         args=args, neg=neg))
    return acts


def main(src, out):
    out = Path(out)
    for sub in ("scripts", "objects", "sprites", "backgrounds", "rooms"):
        (out / sub).mkdir(parents=True, exist_ok=True)
    r = R(Path(src).read_bytes())
    assert r.i4() == 1234321, "not a gmk"
    ver = r.i4()
    assert ver == 800, f"version {ver} not handled"
    r.i4()          # game id
    r.raw(16)       # guid
    r.i4(); r.block()  # settings
    # triggers
    r.i4()
    for _ in range(r.i4()):
        r.block()
    r.f8()
    # constants
    r.i4()
    consts = {}
    for _ in range(r.i4()):
        k = r.s()
        consts[k] = r.s()
    r.f8()

    index = {"constants": consts}

    def section(reader):
        r.i4()
        names = []
        for _ in range(r.i4()):
            br = r.block()
            if not br.b():
                names.append(None)
                continue
            name = br.s()
            br.f8()  # last changed
            names.append(name)
            reader(br, name, len(names) - 1)
        return names

    sounds = []

    def rd_sound(br, name, i):
        br.i4()
        kind = br.i4()
        ftype = br.s()
        fname = br.s()
        size = 0
        if br.b():
            size = br.i4()
        sounds.append(f"{i}\t{name}\tkind={kind}\t{ftype}\t{fname}\t{size} bytes")

    sprites_info = {}

    def rd_sprite(br, name, i):
        br.i4()
        ox, oy = br.i4(), br.i4()
        n = br.i4()
        dims = []
        for k in range(n):
            br.i4()
            w, h = br.i4(), br.i4()
            if w and h:
                data = br.raw(br.i4())
                png(out / "sprites" / f"{safe(name)}_{k}.png", w, h, data)
            dims.append((w, h))
        shape = br.i4(); tol = br.i4(); sep = br.b(); mode = br.i4()
        bb = [br.i4() for _ in range(4)]  # left right bottom top
        sprites_info[name] = dict(index=i, origin=(ox, oy), frames=len(dims),
                                  size=dims[0] if dims else (0, 0),
                                  bbox_lrbt=bb, shape=shape, tolerance=tol,
                                  separate=sep, bbox_mode=mode)

    bgs_info = {}

    def rd_bg(br, name, i):
        br.i4()
        tileset = br.b()
        tw, th, ho, vo, hs, vs = (br.i4() for _ in range(6))
        br.i4()
        w, h = br.i4(), br.i4()
        if w and h:
            png(out / "backgrounds" / f"{safe(name)}.png", w, h, br.raw(br.i4()))
        bgs_info[name] = dict(index=i, size=(w, h), tileset=tileset,
                              tile=(tw, th), offset=(ho, vo), sep=(hs, vs))

    def skip(br, name, i):
        pass

    code_bytes = {}

    def rd_script(br, name, i):
        br.i4()
        code = br.s()
        code_bytes[name] = len(code)
        (out / "scripts" / f"{safe(name)}.gml").write_text(code, encoding="latin-1")

    index["sounds"] = section(rd_sound)
    index["sprites"] = section(rd_sprite)
    index["backgrounds"] = section(rd_bg)
    index["paths"] = section(skip)
    index["scripts"] = section(rd_script)
    index["fonts"] = section(skip)
    index["timelines"] = section(skip)

    objects = {}

    def rd_object(br, name, i):
        br.i4()
        spr = br.i4(); solid = br.b(); vis = br.b(); depth = br.i4()
        pers = br.b(); parent = br.i4(); mask = br.i4()
        events = []
        for et in range(br.i4() + 1):
            while True:
                num = br.i4()
                if num == -1:
                    break
                events.append((et, num, read_actions(br)))
        objects[name] = dict(index=i, sprite=spr, solid=solid, visible=vis,
                             depth=depth, persistent=pers, parent=parent,
                             mask=mask, events=events)

    index["objects"] = section(rd_object)

    rooms = {}

    def rd_room(br, name, i):
        br.i4()
        cap = br.s()
        w, h = br.i4(), br.i4()
        br.i4(); br.i4(); br.b()  # snap y, snap x, isometric
        spd = br.i4()
        pers = br.b(); col = br.i4(); dcol = br.b()
        ccode = br.s()
        bgl = []
        for _ in range(br.i4()):
            bgl.append(dict(visible=br.b(), fg=br.b(), bg=br.i4(), x=br.i4(),
                            y=br.i4(), th=br.b(), tv=br.b(), hs=br.i4(),
                            vs=br.i4(), stretch=br.b()))
        views_on = br.b()
        views = []
        for _ in range(br.i4()):
            views.append([br.b()] + [br.i4() for _ in range(13)])  # ..., follow
        inst = []
        for _ in range(br.i4()):
            x, y, obj, iid = br.i4(), br.i4(), br.i4(), br.i4()
            cc = br.s(); br.b()
            inst.append((x, y, obj, cc))
        tiles = []
        for _ in range(br.i4()):
            x, y, bg, tx, ty, tw, th, dep, tid = (br.i4() for _ in range(9))
            br.b()
            tiles.append((x, y, bg, tx, ty, tw, th, dep))
        rooms[name] = dict(index=i, caption=cap, size=(w, h), speed=spd,
                           persistent=pers, creation=ccode, bgs=bgl,
                           views_on=views_on, views=views, inst=inst,
                           tiles=tiles)

    index["rooms"] = section(rd_room)

    # write objects with names resolved
    def nm(kind, k):
        lst = index[kind]
        return lst[k] if 0 <= k < len(lst) and lst[k] else str(k)

    obj_code = {}
    for name, o in objects.items():
        lines = [f"object {name}",
                 f"sprite {nm('sprites', o['sprite'])}  mask {nm('sprites', o['mask'])}",
                 f"parent {nm('objects', o['parent'])}  depth {o['depth']}  "
                 f"solid {o['solid']}  visible {o['visible']}  persistent {o['persistent']}",
                 ""]
        total = 0
        for et, num, acts in o["events"]:
            label = EVENT_TYPES[et] if et < len(EVENT_TYPES) else str(et)
            if et == 4:
                label += f" with {nm('objects', num)}"
            else:
                label += f" {num}"
            lines.append(f"== event {label}")
            for a in acts:
                if a["lib"] == 1 and a["id"] == 603:
                    code = a["args"][0] if a["args"] else ""
                    total += len(code)
                    lines.append(code)
                else:
                    args = [x for x in a["args"] if x]
                    lines.append(f"[action lib {a['lib']} id {a['id']} fn {a['fn']} "
                                 f"args {args} applies {a['applies']}]")
            lines.append("")
        obj_code[name] = total
        (out / "objects" / f"{safe(name)}.txt").write_text("\n".join(lines),
                                                          encoding="latin-1")

    for name, rm in rooms.items():
        lines = [f"room {name}  caption {rm['caption']!r}",
                 f"size {rm['size']}  speed {rm['speed']}  persistent {rm['persistent']}",
                 f"views on {rm['views_on']}"]
        for v in rm["views"]:
            if v[0]:
                lines.append(f"  view xywh {v[1:5]} port {v[5:9]} border {v[9:11]} "
                             f"spd {v[11:13]}")
        lines.append("== creation code")
        lines.append(rm["creation"])
        lines.append(f"== instances ({len(rm['inst'])})")
        for x, y, obj, cc in rm["inst"]:
            lines.append(f"{x}\t{y}\t{nm('objects', obj)}" + (f"\t{cc!r}" if cc else ""))
        lines.append(f"== tiles ({len(rm['tiles'])})")
        for t in rm["tiles"]:
            lines.append("\t".join(str(v) for v in t[:2]) + f"\t{nm('backgrounds', t[2])}\t"
                         + "\t".join(str(v) for v in t[3:]))
        (out / "rooms" / f"{safe(name)}.txt").write_text("\n".join(lines),
                                                        encoding="latin-1")

    # objects as data for the runtime (tools/gmrun.py): events -> list of actions,
    # each ("code", text) for an Execute Code action, ("inherited",) for Call Parent
    # Event, or ("action", lib, id, fn, args) for anything else
    objs_json = {}
    for name, o in objects.items():
        evs = []
        for et, num, acts in o["events"]:
            out_acts = []
            for a in acts:
                if a["lib"] == 1 and a["id"] == 603:
                    out_acts.append(["code", a["args"][0] if a["args"] else ""])
                elif a["lib"] == 1 and a["id"] == 604:
                    out_acts.append(["inherited"])
                else:
                    out_acts.append(["action", a["lib"], a["id"], a["fn"], a["args"],
                                     a["applies"]])
            evs.append([et, num, out_acts])
        objs_json[name] = dict(index=o["index"], sprite=o["sprite"], mask=o["mask"],
                               parent=o["parent"], depth=o["depth"], solid=o["solid"],
                               visible=o["visible"], events=evs)
    (out / "objects.json").write_text(json.dumps(objs_json))
    rooms_json = {n: dict(index=r["index"], size=r["size"], creation=r["creation"],
                          inst=r["inst"], tiles=r["tiles"],
                          bgs=[b for b in r["bgs"] if b["bg"] >= 0])
                  for n, r in rooms.items()}
    (out / "rooms.json").write_text(json.dumps(rooms_json))

    (out / "sounds.txt").write_text("\n".join(sounds), encoding="latin-1")
    index["sprite_info"] = sprites_info
    index["background_info"] = bgs_info
    index["script_bytes"] = code_bytes
    index["object_code_bytes"] = obj_code
    (out / "index.json").write_text(json.dumps(index, indent=1))
    print(f"sounds {len(sounds)} sprites {len(sprites_info)} backgrounds {len(bgs_info)} "
          f"scripts {len(code_bytes)} ({sum(code_bytes.values())} chars) "
          f"objects {len(objects)} ({sum(obj_code.values())} chars of code actions) "
          f"rooms {len(rooms)}")
    print(f"stopped at byte {r.p} of {len(r.d)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
