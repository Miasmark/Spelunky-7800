"""Turn each out-of-range branch in a source the assembler rejects into an inverted branch
over a JMP, until it assembles.

  python -I tools/farbranch.py src/gen.asm      (gencmp.py's way of assembling gen.asm)

Only lines before the source's ;@GENTABLES are touched (the tables come after, so the
assembled line numbers there are the file's).
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "a7800-toolkit" / "tools"))
import asm  # noqa: E402

INV = {"BEQ": "BNE", "BNE": "BEQ", "BCC": "BCS", "BCS": "BCC", "BMI": "BPL", "BPL": "BMI",
       "BVC": "BVS", "BVS": "BVC"}


def main():
    path = Path(sys.argv[1])
    import gencmp
    fixed = 0
    for _ in range(200):
        try:
            gencmp.build(1, 1, path.parent.parent / "build" / "gen" / "farbranch.a78")
            break
        except asm.AsmError as e:
            m = re.search(r"line (\d+): branch out of range", str(e))
            if not m:
                raise
            n = int(m.group(1))
            lines = path.read_text().split("\n")
            ln = lines[n - 1]
            b = re.match(r"^(\s+)(B[A-Z]{2})\s+(\w+)(.*)$", ln)
            assert b and b.group(2) in INV, (n, ln)
            fixed += 1
            skip = f"fb_{fixed:03d}" if True else ""
            while any(l.startswith(skip + ":") for l in lines):
                fixed += 1
                skip = f"fb_{fixed:03d}"
            lines[n - 1:n] = [f"{b.group(1)}{INV[b.group(2)]} {skip}{b.group(4)}",
                              f"{b.group(1)}JMP {b.group(3)}",
                              f"{skip}:"]
            path.write_text("\n".join(lines))
    print(f"{fixed} branches made long")


if __name__ == "__main__":
    main()
