"""A minimal Game Maker 8 runtime: enough to run Spelunky's level generation as written.

Loads the dump from gmk_dump.py (index.json, objects.json, rooms.json, scripts/),
translates GML on demand with gml.py, and keeps instances with GM's rules:
parents (collision and `with` include children), bounding boxes from each sprite's
mask and origin (precise masks are treated as their box), create/destroy/room-start
events with Call Parent Event, `with` over a snapshot that skips the destroyed.

Builtins it doesn't know return 0 and are counted in R.unknown, so a run says what
it skipped. Drawing, sound and files are stubs.
"""
import json
import math
import random
import sys
from collections import Counter, defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import gml  # noqa: E402

GEOM = {"x", "y", "sprite_index", "mask_index", "image_xscale", "image_yscale"}
NOONE = -4


class Bag:
    """GM variables: a missing one reads 0 (GM would stop with an error)."""

    def __getattr__(self, n):
        if n.startswith("__"):
            raise AttributeError(n)
        Bag.missing[n] += 1
        return 0


Bag.missing = Counter()


class Inst(Bag):
    def __init__(self, R, iid, obj, x, y):
        d = self.__dict__
        d["_R"] = R
        d["_alive"] = True
        d["_cells"] = ()
        d["id"] = iid
        d["object_index"] = obj
        o = R.objs[obj]
        d.update(x=x, y=y, xstart=x, ystart=y, xprevious=x, yprevious=y,
                 sprite_index=o["sprite"], mask_index=o["mask"], image_index=0,
                 image_speed=1, image_xscale=1, image_yscale=1, image_angle=0,
                 image_alpha=1, image_blend=0xFFFFFF, depth=o["depth"],
                 visible=int(o["visible"]), solid=int(o["solid"]), persistent=0,
                 speed=0, direction=0, hspeed=0, vspeed=0, gravity=0,
                 gravity_direction=270, friction=0, alarm={})

    def __getattr__(self, n):
        # GM8's built-ins from the sprite: its size times the scale (the caveman's
        # collision bounds come from them)
        if n in ("sprite_width", "sprite_height", "sprite_xoffset", "sprite_yoffset"):
            d = self.__dict__
            sp = d["_R"].spr.get(d["sprite_index"]) if d["sprite_index"] >= 0 else None
            if sp is None:
                return 0
            if n == "sprite_width":
                return sp["size"][0] * d["image_xscale"]
            if n == "sprite_height":
                return sp["size"][1] * d["image_yscale"]
            return sp["origin"][0 if n == "sprite_xoffset" else 1]
        return Bag.__getattr__(self, n)

    def __setattr__(self, n, v):
        self.__dict__[n] = v
        if n in GEOM and self.__dict__["_alive"]:
            self.__dict__["_R"].reindex(self)


class CartRng:
    """The cart's level generator's random numbers (docs/LEVELGEN.md): a 32-bit xorshift
    (8, 9, 23: full period, byte-friendly on a 6502), each call the top 16 bits s; random() is s / 65536, so GM's
    floor(random(n)) is (s * n) >> 16 exactly, as the cart works it out. Seeded from
    POKEY's RANDOM on the cart, from a number here."""

    def __init__(self, seed):
        self.x = (seed & 0xFFFFFFFF) or 1
        self.calls = 0

    def step(self):
        x = self.x
        x ^= (x << 8) & 0xFFFFFFFF
        x ^= x >> 9
        x ^= (x << 23) & 0xFFFFFFFF
        self.x = x
        self.calls += 1
        return x >> 16

    def random(self):
        return self.step() / 65536

    def choice(self, a):
        return a[(self.step() * len(a)) >> 16]


class Lfsr:
    """A 16-bit Galois LFSR (taps $B400): the cart's random numbers. random(n) is
    state / 65536 * n, so rand(a, b) = a + (state * (b - a + 1)) >> 16 on both sides."""

    def __init__(self, seed):
        self.s = (seed & 0xFFFF) or 1

    def next(self):
        lsb = self.s & 1
        self.s >>= 1
        if lsb:
            self.s ^= 0xB400
        return self.s


def lfsr_seed(k):
    """Enemy k's stream (the k-th oEnemy made, in creation order)."""
    return ((k + 1) * 0x9E37) & 0xFFFF or 1


LEVEL_SEED = 0xACE1           # the level stream's seed (each level's start)


class Runtime:
    def __init__(self, dump, seed=None):
        self.root = Path(dump)
        idx = json.loads((self.root / "index.json").read_text())
        self.idx = idx
        objs = json.loads((self.root / "objects.json").read_text())
        self.rooms = json.loads((self.root / "rooms.json").read_text())
        self.obj_names = idx["objects"]
        self.objs = {}
        for name, o in objs.items():
            o["name"] = name
            self.objs[o["index"]] = o
        self.scripts = {n for n in idx["scripts"] if n}
        self.res = {}
        for kind in ("sprites", "backgrounds", "objects", "sounds", "rooms", "fonts",
                     "paths", "timelines"):
            for i, n in enumerate(idx.get(kind, [])):
                if n:
                    self.res[n] = i
        self.spr = {}
        for name, s in idx["sprite_info"].items():
            self.spr[s["index"]] = dict(name=name, **s)
        # ancestors: object -> set of itself and its parents
        self.anc = {}
        for i, o in self.objs.items():
            a, p = {i}, o["parent"]
            while p >= 0:
                a.add(p)
                p = self.objs[p]["parent"]
            self.anc[i] = a
        # names declared `globalvar` anywhere: global in every script (GM8)
        import re as _re
        self.globalvars = set()
        texts = [(self.root / "scripts" / f"{n}.gml").read_text(encoding="latin-1")
                 for n in self.scripts]
        for o in self.objs.values():
            for e in o["events"]:
                texts += [a[1] for a in e[2] if a[0] == "code"]
        for t in texts:
            for m in _re.finditer(r"\bglobalvar\s+([A-Za-z_][\w\s,]*);?", t):
                self.globalvars.update(v.strip() for v in m.group(1).split(",") if v.strip())
        self.rng = random.Random(seed)
        self.G = Bag()
        self.RV = Bag()
        self.compiled = {}
        self.unknown = Counter()
        self.actions = Counter()
        self.reset_room()

    # ---------- room and instances ----------
    def reset_room(self):
        self.inst = {}          # id -> Inst, creation order (active ones)
        self.inactive = {}      # deactivated: out of every query, as in GM8
        self.grid = defaultdict(set)
        self.tiles = []
        self.next_id = 100001
        self.evstack = []

    def setup_room(self, name):
        r = self.rooms[name]
        self.RV.room = r["index"]
        self.RV.room_width, self.RV.room_height = r["size"]
        self.room_name = name

    def bbox(self, i):
        d = i.__dict__
        s = d["mask_index"] if d["mask_index"] >= 0 else d["sprite_index"]
        if s < 0 or s not in self.spr:
            return None
        sp = self.spr[s]
        ox, oy = sp["origin"]
        l, r, b, t = sp["bbox_lrbt"]
        xs, ys = d["image_xscale"], d["image_yscale"]
        x1, x2 = d["x"] + (l - ox) * xs, d["x"] + (r + 1 - ox) * xs
        y1, y2 = d["y"] + (t - oy) * ys, d["y"] + (b + 1 - oy) * ys
        if x1 > x2:
            x1, x2 = x2, x1
        if y1 > y2:
            y1, y2 = y2, y1
        return (x1, y1, x2, y2)

    def reindex(self, i):
        d = i.__dict__
        for c in d["_cells"]:
            self.grid[c].discard(d["id"])
        bb = self.bbox(i)
        if bb is None:
            d["_cells"] = ()
            return
        cells = [(cx, cy)
                 for cx in range(math.floor(bb[0] / 16), math.floor((bb[2] - 1e-9) / 16) + 1)
                 for cy in range(math.floor(bb[1] / 16), math.floor((bb[3] - 1e-9) / 16) + 1)]
        for c in cells:
            self.grid[c].add(d["id"])
        d["_cells"] = tuple(cells)

    def matches(self, i, target):
        if target >= 100000:
            return i.id == target
        if target == -3:
            return True
        return target in self.anc[i.object_index]

    def near(self, x1, y1, x2, y2):
        seen = set()
        for cx in range(math.floor(x1 / 16), math.floor(x2 / 16) + 1):
            for cy in range(math.floor(y1 / 16), math.floor(y2 / 16) + 1):
                for iid in self.grid.get((cx, cy), ()):
                    if iid not in seen:
                        seen.add(iid)
                        yield self.inst[iid]

    def first_sorted(self, cands):
        best = None
        for c in cands:
            if best is None or c.id < best.id:
                best = c
        return best

    def create(self, x, y, obj, creator=None):
        iid = self.next_id
        self.next_id += 1
        i = Inst(self, iid, obj, x, y)
        self.inst[iid] = i
        self.reindex(i)
        # an enemy made by an enemy (oSpiderHang -> oSpider) takes over its slot and
        # random stream (the cart reuses the slot)
        if isinstance(creator, Inst) and "_k" in creator.__dict__ and \
                self.res.get("oEnemy") in self.anc[obj]:
            i.__dict__["_k"] = creator.__dict__["_k"]
            if "_rng" in creator.__dict__:
                i.__dict__["_rng"] = creator.__dict__["_rng"]
        elif self.res.get("oEnemy") in self.anc[obj] and \
                self.__dict__.get("level_rng") is not None:
            # an enemy made in play by something else (a jar's spider or snake): its own
            # stream, from the level stream's state then (the cart's en_new does the same)
            i.__dict__["_rng"] = Lfsr(self.level_rng.s)
        elif obj == self.res.get("oWebBall") and self.__dict__.get("level_rng") is not None:
            # a web ball (G6-3): its create event's numbers from its maker's stream (the giant
            # spider's own; the player's web cannon: the level stream)
            st = creator.__dict__.get("_rng") if isinstance(creator, Inst) else None
            i.__dict__["_rng"] = st if st is not None else self.level_rng
        self.event(i, 0, 0, other=creator if creator is not None else i)
        return iid

    def destroy(self, i, run_event=True):
        if not i._alive:
            return
        if run_event:
            self.event(i, 1, 0, other=i)
        i.__dict__["_alive"] = False
        for c in i._cells:
            self.grid[c].discard(i.id)
        self.inst.pop(i.id, None)
        self.inactive.pop(i.id, None)

    def alive(self, target):
        return [i for i in self.inst.values() if self.matches(i, target)]

    # ---------- events ----------
    def find_event(self, obj, et, num):
        while obj >= 0:
            for e in self.objs[obj]["events"]:
                if e[0] == et and e[1] == num:
                    return obj, e[2]
            obj = self.objs[obj]["parent"]
        return None, None

    def event(self, i, et, num, other=None, start_obj=None):
        owner, acts = self.find_event(i.object_index if start_obj is None else start_obj,
                                      et, num)
        if acts is None:
            return
        self.evstack.append((et, num, owner))
        try:
            for k, a in enumerate(acts):
                if not i._alive and et != 1:
                    break
                if a[0] == "code":
                    f = self.compile(f"ev_{self.objs[owner]['name']}_{et}_{num}_{k}", a[1])
                    f(self, i, other if other is not None else i, [])
                elif a[0] == "inherited":
                    p = self.objs[owner]["parent"]
                    if p >= 0:
                        self.event(i, et, num, other, start_obj=p)
                else:
                    self.actions[a[3] or f"lib{a[1]}:{a[2]}"] += 1
                    if a[3] == "action_kill_object":
                        self.destroy(i)
                    elif a[2] == 611:          # set variable (every use: image_speed, a
                        n, v = a[4][0], float(a[4][1])          # number; arg 3 relative)
                        setattr(i, n, getattr(i, n) + v if a[4][2] == "1" else v)
                    elif a[3] == "action_execute_script":
                        args = [float(v) if v.lstrip("-").replace(".", "", 1).isdigit()
                                else v for v in a[4][1:6]]
                        self.script(self.idx["scripts"][int(a[4][0])], i,
                                    other if other is not None else i, args)
        finally:
            self.evstack.pop()

    # ---------- code ----------
    def classify(self, n):
        if n in self.scripts:
            return ("script",)
        if n in self.res:
            return ("res", self.res[n])
        if n in CONSTS:
            return ("const", CONSTS[n])
        if n in RVARS or n.startswith("view_") or n.startswith("background_"):
            return ("rvar",)
        return None

    def compile(self, key, src):
        f = self.compiled.get(key)
        if f is None:
            py = gml.translate(src, "f", self.classify, self.globalvars)
            ns = {}
            exec(compile(py, key, "exec"), ns)
            f = self.compiled[key] = ns["f"]
        return f

    def script(self, name, S, O, args):
        key = "scr_" + name
        f = self.compiled.get(key)
        if f is None:
            src = (self.root / "scripts" / f"{name}.gml").read_text(encoding="latin-1")
            f = self.compile(key, src)
        return f(self, S, O, args)

    def call(self, name, S, O, *args):
        f = getattr(self, "b_" + name, None)
        if f is None:
            self.unknown[name] += 1
            return 0
        return f(S, O, *args)

    # ---------- helpers the translation uses ----------
    Bag = Bag

    @staticmethod
    def t(v):
        if isinstance(v, str):
            return False
        return v >= 0.5

    @staticmethod
    def eq(a, b):
        if isinstance(a, str) != isinstance(b, str):
            return False
        return a == b

    @staticmethod
    def div(a, b):
        return int(a / b) if b else 0

    @staticmethod
    def mod(a, b):
        return math.fmod(a, b) if b else 0

    @staticmethod
    def fdiv(a, b):
        return a / b if b else 0

    @staticmethod
    def count(n):
        return max(0, int(round(n)))

    @staticmethod
    def arg(A, i):
        i = int(i)
        return A[i] if i < len(A) else 0

    @staticmethod
    def key(*idx):
        if len(idx) == 1:
            return (0, int(idx[0]))
        return (int(idx[0]), int(idx[1]))

    def aget(self, cont, nm, *idx):
        arr = cont.__dict__.get(nm)
        if not isinstance(arr, dict):
            if not isinstance(arr, dict) and arr is not None and len(idx) == 1 and idx[0] == 0:
                return arr
            return 0
        k = idx if len(idx) == 2 else (0, idx[0])
        return arr.get((int(k[0]), int(k[1])), 0)

    def aset(self, cont, nm, k, v):
        arr = cont.__dict__.get(nm)
        if not isinstance(arr, dict):
            arr = {}
            cont.__dict__[nm] = arr
        arr[k] = v

    def ref(self, v):
        if isinstance(v, Bag):
            return v
        v = int(v)
        if v >= 100000:
            i = self.inst.get(v)
            if i is not None:
                return i
        elif v >= 0:
            for i in self.inst.values():
                if v in self.anc[i.object_index]:
                    return i
        self.unknown[f"ref to missing {v}"] += 1
        return Bag()

    def with_iter(self, v, S, O):
        v = int(v)
        if v == -1:
            lst = [S]
        elif v == -2:
            lst = [O]
        elif v >= 100000:
            lst = [self.inst[v]] if v in self.inst else []
        else:
            lst = self.alive(v)
        for i in lst:
            if isinstance(i, Inst) and i._alive:
                yield i

    def rv(self, n, S):
        v = getattr(self.RV, n)
        if isinstance(v, dict):            # an array's bare name: its element 0 (GML's
            return v.get((0, 0), 0)        #   view_yview += 3, oLevel's shake)
        return v

    def setrv(self, n, S, v):
        old = self.RV.__dict__.get(n)
        if isinstance(old, dict):
            old[(0, 0)] = v
        else:
            setattr(self.RV, n, v)

    # ---------- builtins ----------
    def b_random(self, S, O, n):
        st = S.__dict__.get("_rng") if isinstance(S, Inst) else None
        if st is not None:
            return st.next() / 65536 * n
        lv = self.__dict__.get("level_rng")
        if lv is not None and isinstance(S, Inst) and S.object_index in self.level_objs:
            return lv.next() / 65536 * n
        return self.rng.random() * n

    # ---- activation: deactivated instances leave inst and the grid ----
    def deactivate(self, i):
        if i.id in self.inst:
            for c in i._cells:
                self.grid[c].discard(i.id)
            i.__dict__["_cells"] = ()
            del self.inst[i.id]
            self.inactive[i.id] = i

    def activate(self, i):
        if i.id in self.inactive:
            del self.inactive[i.id]
            self.inst[i.id] = i
            self.reindex(i)

    def in_region(self, i, l, t, w, h):
        """The instance's box (or its point) partly inside the region."""
        bb = self.bbox(i)
        if bb is None:
            return l <= i.x < l + w and t <= i.y < t + h
        return bb[0] < l + w and l < bb[2] and bb[1] < t + h and t < bb[3]

    def b_instance_deactivate_region(self, S, O, l, t, w, h, inside, notme=0):
        for i in list(self.inst.values()):
            if notme and i is S:
                continue
            if bool(self.in_region(i, l, t, w, h)) == bool(self.t(inside)):
                self.deactivate(i)
        return 0

    def b_instance_activate_region(self, S, O, l, t, w, h, inside):
        for i in list(self.inactive.values()):
            if bool(self.in_region(i, l, t, w, h)) == bool(self.t(inside)):
                self.activate(i)
        return 0

    def b_instance_activate_object(self, S, O, obj):
        obj = int(obj)
        for i in list(self.inactive.values()):
            if self.matches(i, obj):
                self.activate(i)
        return 0

    def b_instance_deactivate_object(self, S, O, obj):
        obj = int(obj)
        for i in list(self.inst.values()):
            if self.matches(i, obj):
                self.deactivate(i)
        return 0

    def b_floor(self, S, O, v):
        return math.floor(v)

    def b_ceil(self, S, O, v):
        return math.ceil(v)

    def b_round(self, S, O, v):
        return round(v)

    def b_abs(self, S, O, v):
        return abs(v)

    def b_sign(self, S, O, v):
        return (v > 0) - (v < 0)

    def b_min(self, S, O, *a):
        return min(a)

    def b_max(self, S, O, *a):
        return max(a)

    def b_sqrt(self, S, O, v):
        return math.sqrt(v)

    def b_sqr(self, S, O, v):
        return v * v

    def b_choose(self, S, O, *a):
        return self.rng.choice(a)

    def b_point_distance(self, S, O, x1, y1, x2, y2):
        return math.hypot(x2 - x1, y2 - y1)

    def b_point_direction(self, S, O, x1, y1, x2, y2):
        return math.degrees(math.atan2(-(y2 - y1), x2 - x1)) % 360

    def b_lengthdir_x(self, S, O, l, d):
        return l * math.cos(math.radians(d))

    def b_lengthdir_y(self, S, O, l, d):
        return -l * math.sin(math.radians(d))

    # GM8's maths (radians, as the runner's: degtorad(x) = x * pi / 180)
    def b_degtorad(self, S, O, d):
        return d * math.pi / 180

    def b_radtodeg(self, S, O, r):
        return r * 180 / math.pi

    def b_cos(self, S, O, r):
        return math.cos(r)

    def b_sin(self, S, O, r):
        return math.sin(r)

    def b_tan(self, S, O, r):
        return math.tan(r)

    def b_arctan(self, S, O, v):
        return math.atan(v)

    def b_arctan2(self, S, O, y, x):
        return math.atan2(y, x)

    def b_arccos(self, S, O, v):
        return math.acos(v)

    def b_arcsin(self, S, O, v):
        return math.asin(v)

    def b_string(self, S, O, v):
        if isinstance(v, str):
            return v
        return str(int(v)) if float(v).is_integer() else f"{v:.2f}"

    def b_real(self, S, O, v):
        try:
            return float(v)
        except ValueError:
            return 0

    def b_string_length(self, S, O, s):
        return len(s)

    def b_string_char_at(self, S, O, s, i):
        i = int(i)
        return s[i - 1] if 1 <= i <= len(s) else ""

    def b_string_copy(self, S, O, s, i, n):
        i = max(1, int(i))
        return s[i - 1:i - 1 + int(n)]

    def b_string_delete(self, S, O, s, i, n):
        i = int(i)
        return s[:i - 1] + s[i - 1 + int(n):]

    def b_string_insert(self, S, O, sub, s, i):
        i = int(i)
        return s[:i - 1] + sub + s[i - 1:]

    def b_string_upper(self, S, O, s):
        return s.upper()

    def b_string_lower(self, S, O, s):
        return s.lower()

    def b_room_get_name(self, S, O, r):
        return self.idx["rooms"][int(r)]

    def b_instance_create(self, S, O, x, y, obj):
        return self.create(x, y, int(obj), creator=S)

    def b_instance_destroy(self, S, O, *a):
        if isinstance(S, Inst):
            self.destroy(S)
        return 0

    def b_instance_exists(self, S, O, v):
        v = int(v)
        if v >= 100000:
            return int(v in self.inst)
        return int(any(self.matches(i, v) for i in self.inst.values()))

    def b_instance_number(self, S, O, v):
        return len(self.alive(int(v)))

    def b_instance_find(self, S, O, v, n):
        lst = self.alive(int(v))
        return lst[int(n)].id if int(n) < len(lst) else NOONE

    def b_instance_nearest(self, S, O, x, y, obj):
        best, bd = NOONE, None
        for i in self.alive(int(obj)):
            d = math.hypot(i.x - x, i.y - y)
            if bd is None or d < bd:
                best, bd = i.id, d
        return best

    def b_collision_point(self, S, O, x, y, obj, prec=0, notme=0):
        obj = int(obj)
        hits = []
        for i in self.near(x, y, x, y):
            if notme and i is S:
                continue
            if not self.matches(i, obj):
                continue
            bb = self.bbox(i)
            if bb and bb[0] <= x < bb[2] and bb[1] <= y < bb[3]:
                hits.append(i)
        h = self.first_sorted(hits)
        return h.id if h else NOONE

    b_instance_position = None  # set below (needs no notme)

    def b_collision_rectangle(self, S, O, x1, y1, x2, y2, obj, prec=0, notme=0):
        obj = int(obj)
        if x1 > x2:
            x1, x2 = x2, x1
        if y1 > y2:
            y1, y2 = y2, y1
        hits = []
        for i in self.near(x1, y1, x2, y2):
            if notme and i is S:
                continue
            if not self.matches(i, obj):
                continue
            bb = self.bbox(i)
            if bb and bb[0] <= x2 and x1 < bb[2] and bb[1] <= y2 and y1 < bb[3]:
                hits.append(i)
        h = self.first_sorted(hits)
        return h.id if h else NOONE

    def place_hits(self, S, x, y, obj):
        if not isinstance(S, Inst):
            return []
        d = S.__dict__
        ox, oy = d["x"], d["y"]
        d["x"], d["y"] = x, y
        bb = self.bbox(S)
        d["x"], d["y"] = ox, oy
        if bb is None:
            return []
        hits = []
        for i in self.near(bb[0], bb[1], bb[2] - 1e-9, bb[3] - 1e-9):
            if i is S or not self.matches(i, int(obj)):
                continue
            b2 = self.bbox(i)
            if b2 and bb[0] < b2[2] and b2[0] < bb[2] and bb[1] < b2[3] and b2[1] < bb[3]:
                hits.append(i)
        return hits

    def b_instance_place(self, S, O, x, y, obj):
        h = self.first_sorted(self.place_hits(S, x, y, obj))
        return h.id if h else NOONE

    def b_collision_line(self, S, O, x1, y1, x2, y2, obj, prec=0, notme=0):
        """The first instance of obj (lowest id) whose box the segment touches
        (Liang-Barsky against each box; GM8 tests the segment against the bounding box
        when precise is off)."""
        obj = int(obj)
        hits = []
        for i in self.near(min(x1, x2), min(y1, y2), max(x1, x2), max(y1, y2)):
            if notme and i is S:
                continue
            if not self.matches(i, obj):
                continue
            bb = self.bbox(i)
            if bb is None:
                continue
            t0, t1 = 0.0, 1.0
            dx, dy = x2 - x1, y2 - y1
            ok = True
            for p, q in ((-dx, x1 - bb[0]), (dx, bb[2] - 1e-9 - x1),
                         (-dy, y1 - bb[1]), (dy, bb[3] - 1e-9 - y1)):
                if p == 0:
                    if q < 0:
                        ok = False
                        break
                else:
                    r = q / p
                    if p < 0:
                        t0 = max(t0, r)
                    else:
                        t1 = min(t1, r)
                    if t0 > t1:
                        ok = False
                        break
            if ok:
                hits.append(i)
        h = self.first_sorted(hits)
        return h.id if h else NOONE

    def b_move_snap(self, S, O, hs, vs):
        """To the nearest grid point (GM8 rounds halves to even, as Python's round)."""
        if hs > 0:
            S.x = round(S.x / hs) * hs
        if vs > 0:
            S.y = round(S.y / vs) * vs
        return 0

    def b_frac(self, S, O, v):
        return v - math.trunc(v)

    def b_object_get_parent(self, S, O, obj):
        obj = int(obj)
        return self.objs[obj]["parent"] if obj in self.objs else -1

    def b_is_real(self, S, O, v):
        return int(not isinstance(v, str))

    def b_is_string(self, S, O, v):
        return int(isinstance(v, str))

    def b_external_call(self, S, O, *a):
        return 0

    def b_place_meeting(self, S, O, x, y, obj):
        return int(bool(self.place_hits(S, x, y, obj)))

    def b_place_free(self, S, O, x, y):
        return int(not any(i.solid for i in self.place_hits(S, x, y, -3)))

    def b_distance_to_object(self, S, O, obj):
        bb = self.bbox(S) if isinstance(S, Inst) else None
        best = 1000000
        for i in self.alive(int(obj)):
            if i is S:
                continue
            b2 = self.bbox(i)
            if bb is None or b2 is None:
                d = math.hypot(i.x - S.x, i.y - S.y)
            else:
                # GM8's bbox_right/bottom are inclusive (x2 - 1 here): side by side
                # boxes are 1 apart, overlapping ones 0
                dx = max(b2[0] - (bb[2] - 1), bb[0] - (b2[2] - 1), 0)
                dy = max(b2[1] - (bb[3] - 1), bb[1] - (b2[3] - 1), 0)
                d = math.hypot(dx, dy)
            best = min(best, d)
        return best

    def b_distance_to_point(self, S, O, x, y):
        return math.hypot(x - S.x, y - S.y)

    def b_tile_add(self, S, O, bg, left, top, w, h, x, y, depth):
        self.tiles.append((int(bg), left, top, w, h, x, y, depth))
        return len(self.tiles)

    def b_event_inherited(self, S, O):
        et, num, owner = self.evstack[-1]
        p = self.objs[owner]["parent"]
        if p >= 0:
            self.event(S, et, num, O, start_obj=p)
        return 0

    def b_file_exists(self, S, O, *a):
        return 0

    def b_file_text_eof(self, S, O, *a):
        return 1

    def b_variable_local_exists(self, S, O, n):
        return int(n in S.__dict__)

    def b_variable_global_exists(self, S, O, n):
        return int(n in self.G.__dict__)


Runtime.b_instance_position = lambda self, S, O, x, y, obj: \
    self.b_collision_point(S, O, x, y, obj)

RVARS = {"room", "room_width", "room_height", "room_speed", "room_caption",
         "current_time", "fps", "instance_count", "keyboard_key", "keyboard_lastkey",
         "mouse_x", "mouse_y", "transition_kind", "show_score", "score", "lives",
         "health", "working_directory", "program_directory", "temp_directory",
         "game_id", "error_occurred", "error_last", "keyboard_string",
         "argument_relative", "secure_mode", "debug_mode", "room_first", "room_last",
         "display_aa"}

CONSTS = {"c_white": 0xFFFFFF, "c_black": 0, "c_red": 0x0000FF, "c_yellow": 0x00FFFF,
          "c_blue": 0xFF0000, "c_green": 0x008000, "c_lime": 0x00FF00, "c_gray": 0x808080,
          "c_silver": 0xC0C0C0, "c_aqua": 0xFFFF00, "c_fuchsia": 0xFF00FF,
          "c_maroon": 0x000080, "c_navy": 0x800000, "c_olive": 0x008080,
          "c_purple": 0x800080, "c_teal": 0x808000, "c_orange": 0x40A0FF,
          "c_dkgray": 0x404040, "c_ltgray": 0xC0C0C0, "pi": math.pi,
          "fa_left": 0, "fa_center": 1, "fa_right": 2, "fa_top": 0, "fa_middle": 1,
          "fa_bottom": 2, "bm_normal": 0, "bm_add": 1, "bm_subtract": 3, "bm_max": 2}
