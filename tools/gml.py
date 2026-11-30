"""Translate Game Maker 8 GML into Python source, for tools/gmrun.py.

The generated function has the signature f(R, S, O, A):
  R  the runtime (gmrun.Runtime): builtins, resources, instances
  S  self (an instance or attribute bag), O  other, A  the argument list
Variables: unqualified names are self's (GML semantics), `var` names are a local bag
L, `global.x` is G.x. Arrays are dicts keyed (i, j); a[i] is a[0, i] as in GM.
Conditions use R.t(v), GM's truth (v >= 0.5). `=` inside an expression is equality.
switch: a one-pass loop so `break` leaves it, cases fall through by a match flag.
"""
import re

KEYWORDS = {"if", "else", "while", "for", "do", "until", "repeat", "switch", "case",
            "default", "break", "continue", "exit", "return", "with", "var",
            "globalvar", "and", "or", "not", "xor", "div", "mod", "begin", "end",
            "then"}

TOKEN_RE = re.compile(r"""
    (?P<ws>\s+)
  | (?P<lc>//[^\n]*)
  | (?P<bc>/\*.*?\*/)
  | (?P<hex>\$[0-9A-Fa-f]+)
  | (?P<num>\d+\.\d*|\.\d+|\d+)
  | (?P<str>"[^"]*"|'[^']*')
  | (?P<id>[A-Za-z_][A-Za-z_0-9]*)
  | (?P<op>==|!=|<=|>=|<>|&&|\|\||\^\^|\+=|-=|\*=|/=|\|=|&=|\^=|\+\+|--|<<|>>|:=|[{}()\[\],;.:=+\-*/<>!&|^~?])
""", re.S | re.X)


class GmlError(Exception):
    pass


def tokenize(src):
    toks = []
    pos = 0
    while pos < len(src):
        m = TOKEN_RE.match(src, pos)
        if not m:
            if src[pos] == "/" and src.startswith("/*", pos):  # unclosed comment
                break
            raise GmlError(f"bad character {src[pos]!r} at {pos}")
        pos = m.end()
        k = m.lastgroup
        v = m.group()
        if k in ("ws", "lc", "bc"):
            continue
        if k == "hex":
            toks.append(("num", int(v[1:], 16)))
        elif k == "num":
            toks.append(("num", float(v) if "." in v else int(v)))
        elif k == "str":
            toks.append(("str", v[1:-1]))
        elif k == "id":
            toks.append(("kw" if v in KEYWORDS else "id", v))
        else:
            toks.append(("op", v))
    toks.append(("eof", None))
    return toks


class Parser:
    def __init__(self, toks):
        self.t = toks
        self.p = 0

    def peek(self, k=0):
        return self.t[self.p + k]

    def next(self):
        tok = self.t[self.p]
        self.p += 1
        return tok

    def at(self, kind, val=None):
        k, v = self.t[self.p]
        return k == kind and (val is None or v == val)

    def at_op(self, *vals):
        k, v = self.t[self.p]
        return k == "op" and v in vals

    def at_kw(self, *vals):
        k, v = self.t[self.p]
        return k == "kw" and v in vals

    def expect_op(self, v):
        if not self.at_op(v):
            raise GmlError(f"expected {v!r}, got {self.peek()} at token {self.p}")
        self.next()

    def skip_semis(self):
        while self.at_op(";"):
            self.next()

    # ---------- statements ----------
    def program(self):
        out = []
        self.skip_semis()
        while not self.at("eof"):
            out.append(self.stmt())
            self.skip_semis()
        return ("block", out)

    def block_body(self, closer):
        out = []
        self.skip_semis()
        while not (self.at_op(closer) if closer == "}" else self.at_kw("end")):
            if self.at("eof"):
                raise GmlError("unexpected end in block")
            out.append(self.stmt())
            self.skip_semis()
        self.next()
        return ("block", out)

    def stmt(self):
        if self.at_op("{"):
            self.next()
            return self.block_body("}")
        if self.at_kw("begin"):
            self.next()
            return self.block_body("end")
        if self.at_kw("if"):
            self.next()
            cond = self.expr()
            if self.at_kw("then"):
                self.next()
            body = self.stmt()
            self.skip_semis()
            other = None
            if self.at_kw("else"):
                self.next()
                other = self.stmt()
            return ("if", cond, body, other)
        if self.at_kw("while"):
            self.next()
            cond = self.expr()
            if self.at_kw("do"):
                self.next()
            return ("while", cond, self.stmt())
        if self.at_kw("do"):
            self.next()
            body = self.stmt()
            self.skip_semis()
            if not self.at_kw("until"):
                raise GmlError("do without until")
            self.next()
            return ("dountil", body, self.expr())
        if self.at_kw("for"):
            self.next()
            self.expect_op("(")
            init = None if self.at_op(";") else self.simple_stmt()
            self.expect_op(";")
            cond = ("num", 1) if self.at_op(";") else self.expr()
            self.expect_op(";")
            step = None if self.at_op(")") else self.simple_stmt()
            self.expect_op(")")
            return ("for", init, cond, step, self.stmt())
        if self.at_kw("repeat"):
            self.next()
            return ("repeat", self.expr(), self.stmt())
        if self.at_kw("with"):
            self.next()
            return ("with", self.expr(), self.stmt())
        if self.at_kw("switch"):
            self.next()
            val = self.expr()
            closer = "}"
            if self.at_kw("begin"):
                self.next()
                closer = "end"
            else:
                self.expect_op("{")
            cases = []  # (value expr or None for default, [stmts])
            self.skip_semis()
            while not (self.at_op("}") if closer == "}" else self.at_kw("end")):
                if self.at_kw("case"):
                    self.next()
                    v = self.expr()
                    self.expect_op(":")
                    cases.append([v, []])
                elif self.at_kw("default"):
                    self.next()
                    self.expect_op(":")
                    cases.append([None, []])
                else:
                    if not cases:
                        raise GmlError("statement before first case")
                    cases[-1][1].append(self.stmt())
                self.skip_semis()
            self.next()
            return ("switch", val, cases)
        if self.at_kw("break"):
            self.next()
            return ("break",)
        if self.at_kw("continue"):
            self.next()
            return ("continue",)
        if self.at_kw("exit"):
            self.next()
            return ("return", None)
        if self.at_kw("return"):
            self.next()
            if self.at_op(";", "}") or self.at("eof"):
                return ("return", None)
            return ("return", self.expr())
        if self.at_kw("var", "globalvar"):
            kind = self.next()[1]
            names = []
            while self.at("id"):
                names.append(self.next()[1])
                if self.at_op(","):
                    self.next()
                else:
                    break
            return ("var" if kind == "var" else "globalvar", names)
        return self.simple_stmt()

    def simple_stmt(self):
        target = self.postfix()
        if self.at_op("=", ":=", "+=", "-=", "*=", "/=", "|=", "&=", "^="):
            op = self.next()[1]
            if op == ":=":
                op = "="
            return ("assign", target, op, self.expr())
        if self.at_op("++", "--"):
            op = self.next()[1]
            return ("assign", target, "+=" if op == "++" else "-=", ("num", 1))
        if target[0] == "call":
            return ("expr", target)
        raise GmlError(f"not a statement near token {self.p}: {self.peek()}")

    # ---------- expressions ----------
    def expr(self):
        return self.e_or()

    def binlevel(self, sub, ops):
        a = sub()
        while True:
            k, v = self.peek()
            if (k == "op" or k == "kw") and v in ops:
                self.next()
                a = ("bin", ops[v], a, sub())
            else:
                return a

    def e_or(self):
        return self.binlevel(self.e_xor, {"||": "or", "or": "or"})

    def e_xor(self):
        return self.binlevel(self.e_and, {"^^": "xor", "xor": "xor"})

    def e_and(self):
        return self.binlevel(self.e_cmp, {"&&": "and", "and": "and"})

    def e_cmp(self):
        return self.binlevel(self.e_bor, {"==": "==", "=": "==", "!=": "!=", "<>": "!=",
                                          "<": "<", ">": ">", "<=": "<=", ">=": ">="})

    def e_bor(self):
        return self.binlevel(self.e_bxor, {"|": "|"})

    def e_bxor(self):
        return self.binlevel(self.e_band, {"^": "^"})

    def e_band(self):
        return self.binlevel(self.e_shift, {"&": "&"})

    def e_shift(self):
        return self.binlevel(self.e_add, {"<<": "<<", ">>": ">>"})

    def e_add(self):
        return self.binlevel(self.e_mul, {"+": "+", "-": "-"})

    def e_mul(self):
        return self.binlevel(self.e_unary, {"*": "*", "/": "/", "div": "div", "mod": "mod"})

    def e_unary(self):
        if self.at_op("!") or self.at_kw("not"):
            self.next()
            return ("un", "not", self.e_unary())
        if self.at_op("-"):
            self.next()
            return ("un", "-", self.e_unary())
        if self.at_op("+"):
            self.next()
            return self.e_unary()
        if self.at_op("~"):
            self.next()
            return ("un", "~", self.e_unary())
        return self.postfix()

    def postfix(self):
        k, v = self.next()
        if k == "num":
            node = ("num", v)
        elif k == "str":
            node = ("str", v)
        elif k == "op" and v == "(":
            node = self.expr()
            self.expect_op(")")
        elif k == "id":
            if self.at_op("("):
                self.next()
                args = []
                while not self.at_op(")"):
                    args.append(self.expr())
                    if self.at_op(","):
                        self.next()
                self.next()
                node = ("call", v, args)
            else:
                node = ("name", v)
        else:
            raise GmlError(f"unexpected {k} {v!r} at token {self.p - 1}")
        while True:
            if self.at_op("."):
                self.next()
                k2, v2 = self.next()
                if k2 != "id":
                    raise GmlError(f"bad field {v2!r}")
                node = ("field", node, v2)
            elif self.at_op("["):
                self.next()
                idx = [self.expr()]
                while self.at_op(","):
                    self.next()
                    idx.append(self.expr())
                self.expect_op("]")
                node = ("index", node, idx)
            else:
                return node


class Emitter:
    """AST -> Python. names: callable(name) -> ('res', index) | ('script',) |
    ('builtin',) | ('const', value) | None (an instance variable)."""

    def __init__(self, classify):
        self.classify = classify
        self.lines = []
        self.n = 0
        self.locals = set()
        self.globals = set()
        self.loops = []  # stack of ('for', step_stmt) / ('loop',) / ('switch', id)

    def tmp(self, base):
        self.n += 1
        return f"_{base}{self.n}"

    def emit(self, ind, text):
        self.lines.append("    " * ind + text)

    # -- expressions --
    def container(self, node):
        """Python expression for the bag a field lives in."""
        if node[0] == "name":
            n = node[1]
            if n == "global":
                return "G"
            if n == "self":
                return "S"
            if n == "other":
                return "O"
        return f"R.ref({self.ex(node)})"

    def name_target(self, n):
        if n in self.locals:
            return "L"
        if n in self.globals:
            return "G"
        return "S"

    def ex(self, node):
        k = node[0]
        if k == "num":
            return repr(node[1])
        if k == "str":
            return repr(node[1])
        if k == "name":
            n = node[1]
            if n == "true":
                return "1"
            if n == "false":
                return "0"
            if n == "self":
                return "S.id"
            if n == "other":
                return "O.id"
            if n == "noone":
                return "-4"
            if n == "all":
                return "-3"
            if n == "argument":
                return "A"
            m = re.fullmatch(r"argument(\d+)", n)
            if m:
                return f"R.arg(A, {int(m.group(1))})"
            if n in self.locals:
                return f"L.{n}"
            if n in self.globals:
                return f"G.{n}"
            c = self.classify(n)
            if c and c[0] in ("res", "const"):
                return repr(c[1])
            if c and c[0] == "rvar":
                return f"R.rv({n!r}, S)"
            return f"S.{n}"
        if k == "field":
            return f"{self.container(node[1])}.{node[2]}"
        if k == "index":
            base = node[1]
            idx = ", ".join(self.ex(i) for i in node[2])
            if base[0] == "name" and base[1] == "argument":
                return f"R.arg(A, {idx})"
            cont, nm = self.split_target(base)
            return f"R.aget({cont}, {nm!r}, {idx})"
        if k == "call":
            n = node[1]
            args = ", ".join(self.ex(a) for a in node[2])
            c = self.classify(n)
            if c and c[0] == "script":
                return f"R.script({n!r}, S, O, [{args}])"
            return f"R.call({n!r}, S, O{', ' if args else ''}{args})"
        if k == "un":
            a = self.ex(node[2])
            if node[1] == "not":
                return f"(not R.t({a}))"
            if node[1] == "-":
                return f"(-{a})"
            return f"(~int({a}))"
        if k == "bin":
            op, a, b = node[1], self.ex(node[2]), self.ex(node[3])
            if op == "and":
                return f"(R.t({a}) and R.t({b}))"
            if op == "or":
                return f"(R.t({a}) or R.t({b}))"
            if op == "xor":
                return f"(R.t({a}) != R.t({b}))"
            if op == "div":
                return f"R.div({a}, {b})"
            if op == "mod":
                return f"R.mod({a}, {b})"
            if op in ("|", "&", "^", "<<", ">>"):
                return f"(int({a}) {op} int({b}))"
            if op == "/":
                return f"R.fdiv({a}, {b})"
            if op in ("==", "!="):
                return f"R.eq({a}, {b})" if op == "==" else f"(not R.eq({a}, {b}))"
            return f"({a} {op} {b})"
        raise GmlError(f"bad expression node {k}")

    def split_target(self, node):
        """(container expr, field name) for a name or field node."""
        if node[0] == "name":
            n = node[1]
            c = self.classify(n)
            if c and c[0] == "rvar":
                return "R.RV", n
            return self.name_target(n), n
        if node[0] == "field":
            return self.container(node[1]), node[2]
        raise GmlError(f"cannot index/assign {node}")

    # -- statements --
    def st(self, node, ind):
        k = node[0]
        if k == "block":
            if not node[1]:
                self.emit(ind, "pass")
            for s in node[1]:
                self.st(s, ind)
        elif k == "expr":
            self.emit(ind, self.ex(node[1]))
        elif k == "assign":
            tgt, op, val = node[1], node[2], self.ex(node[3])
            if tgt[0] == "index":
                cont, nm = self.split_target(tgt[1])
                key = self.tmp("k")
                self.emit(ind, f"{key} = R.key({', '.join(self.ex(i) for i in tgt[2])})")
                if op == "=":
                    self.emit(ind, f"R.aset({cont}, {nm!r}, {key}, {val})")
                else:
                    self.emit(ind, f"R.aset({cont}, {nm!r}, {key}, "
                                   f"{self.opval(f'R.aget({cont}, {nm!r}, *{key})', op, val)})")
            else:
                if tgt[0] == "name" and tgt[1] not in self.locals and \
                        tgt[1] not in self.globals:
                    c = self.classify(tgt[1])
                    if c and c[0] == "rvar":
                        self.emit(ind, f"R.setrv({tgt[1]!r}, S, "
                                       f"{self.opval(f'R.rv({tgt[1]!r}, S)', op, val)})")
                        return
                cont, nm = self.split_target(tgt)
                if cont.startswith("R.ref("):
                    c = self.tmp("c")
                    self.emit(ind, f"{c} = {cont}")
                    cont = c
                self.emit(ind, f"{cont}.{nm} = {self.opval(f'{cont}.{nm}', op, val)}")
        elif k == "if":
            self.emit(ind, f"if R.t({self.ex(node[1])}):")
            self.st(node[2], ind + 1)
            if node[3] is not None:
                self.emit(ind, "else:")
                self.st(node[3], ind + 1)
        elif k == "while":
            self.emit(ind, f"while R.t({self.ex(node[1])}):")
            self.loops.append(("loop",))
            self.st(node[2], ind + 1)
            self.loops.pop()
        elif k == "dountil":
            self.emit(ind, "while True:")
            self.loops.append(("loop",))
            self.st(node[1], ind + 1)
            self.loops.pop()
            self.emit(ind + 1, f"if R.t({self.ex(node[2])}): break")
        elif k == "for":
            if node[1]:
                self.st(node[1], ind)
            self.emit(ind, f"while R.t({self.ex(node[2])}):")
            self.loops.append(("for", node[3]))
            self.st(node[4], ind + 1)
            self.loops.pop()
            if node[3]:
                self.st(node[3], ind + 1)
        elif k == "repeat":
            r = self.tmp("r")
            self.emit(ind, f"for {r} in range(R.count({self.ex(node[1])})):")
            self.loops.append(("loop",))
            self.st(node[2], ind + 1)
            self.loops.pop()
        elif k == "with":
            sv = self.tmp("sv")
            self.emit(ind, f"{sv} = (S, O)")
            self.emit(ind, f"for S in R.with_iter({self.ex(node[1])}, S, O):")
            self.emit(ind + 1, f"O = {sv}[0]")
            self.loops.append(("loop",))
            self.st(node[2], ind + 1)
            self.loops.pop()
            self.emit(ind, f"S, O = {sv}")
        elif k == "switch":
            v, m, a = self.tmp("sw"), self.tmp("m"), self.tmp("any")
            self.emit(ind, f"{v} = {self.ex(node[1])}")
            vals = [self.ex(c[0]) for c in node[2] if c[0] is not None]
            self.emit(ind, f"{a} = any(R.eq({v}, x) for x in ({', '.join(vals)},))"
                      if vals else f"{a} = False")
            self.emit(ind, f"{m} = False")
            self.emit(ind, "for _once in (0,):")
            self.loops.append(("switch",))
            for cv, body in node[2]:
                cond = f"(not {a})" if cv is None else f"R.eq({v}, {self.ex(cv)})"
                self.emit(ind + 1, f"if {m} or {cond}:")
                self.emit(ind + 2, f"{m} = True")
                for s in body:
                    self.st(s, ind + 2)
            self.emit(ind + 1, "pass")
            self.loops.pop()
        elif k == "break":
            self.emit(ind, "break")
        elif k == "continue":
            for lp in reversed(self.loops):
                if lp[0] == "switch":
                    raise GmlError("continue inside switch not handled")
                if lp[0] == "for":
                    if lp[1]:
                        self.st(lp[1], ind)
                    break
                break
            self.emit(ind, "continue")
        elif k == "return":
            self.emit(ind, "return 0" if node[1] is None else f"return {self.ex(node[1])}")
        elif k == "var":
            self.locals.update(node[1])
        elif k == "globalvar":
            self.globals.update(node[1])
        else:
            raise GmlError(f"bad statement {k}")

    @staticmethod
    def opval(cur, op, val):
        if op == "=":
            return val
        if op in ("+=", "-=", "*="):
            return f"({cur} {op[0]} {val})"
        if op == "/=":
            return f"R.fdiv({cur}, {val})"
        return f"(int({cur}) {op[0]} int({val}))"


def collect_decls(node, locs, globs):
    """GML var declarations apply to the whole script: find them first."""
    if isinstance(node, tuple):
        if node and node[0] == "var":
            locs.update(node[1])
        elif node and node[0] == "globalvar":
            globs.update(node[1])
        for x in node:
            collect_decls(x, locs, globs)
    elif isinstance(node, list):
        for x in node:
            collect_decls(x, locs, globs)


def translate(src, fname, classify, globalvars=()):
    """globalvars: names declared `globalvar` anywhere in the project. GM makes such a
    name global in every script once declared, so they are G.name everywhere."""
    ast = Parser(tokenize(src)).program()
    em = Emitter(classify)
    em.globals.update(globalvars)
    collect_decls(ast, em.locals, em.globals)
    em.emit(0, f"def {fname}(R, S, O, A):")
    em.emit(1, "G = R.G")
    em.emit(1, "L = R.Bag()")
    em.st(ast, 1)
    em.emit(1, "return 0")
    return "\n".join(em.lines)
