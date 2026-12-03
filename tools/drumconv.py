#!/usr/bin/env python3
"""The songs' drum tracks as row-timed streams for src/sound.asm's drum sequencer.

    python -I tools/drumconv.py [sound/music.json] [-o src/drums.asm]

A song in the arrangement (sound/music.json) may have
    "drums": {"file": "x.mid", "track": 5, "map": {"35": "kick", "38": "snare", ...}}
naming the MIDI drum notes' sounds (tools/sfxconv.py's DRUMS, TIA 1's lowest effects).
Each hit goes on the song's row grid (pokeymusic.py's: its `grid` rows a whole note, the
same rows the music player counts), one a row (two at once: the higher id, the kick
first). A song without drums gets an empty stream.

The stream: pairs (rows since the last hit, the hit's id; the first from the song's
start), then (rows to the loop's end, 0), then $FF: back to the start. A wait over 254
rows is split with (254, 0) pairs. The loop is the drum track's length rounded up to a
bar, as pokeymusic.py loops a voice.
"""
import argparse
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT.parent / "a7800-toolkit" / "tools"))
sys.path.insert(0, str(ROOT / "tools"))
import midi  # noqa: E402
import pokeymusic as PM  # noqa: E402
import sfxconv  # noqa: E402


def song_stream(song, doc_dir, compiled):
    d = song.get("drums")
    if not d:
        return [0, 0, 0xFF], 0
    root = Path(doc_dir) / song.get("root", ".")
    m = midi.read(str(root / d["file"]))
    notes = m["tracks"][d["track"]]["notes"]
    grid = compiled["grid"]
    per = 4.0 * m["division"] / grid               # ticks a row
    bar = compiled["bar"]
    hits = {}
    for n in notes:
        name = d["map"].get(str(n["note"]))
        if not name:
            continue
        r = int(round(n["tick"] / per))
        i = sfxconv.id_of(name)
        hits[r] = max(hits.get(r, 0), i)
    end = max(int(round(n["end_tick"] / per)) for n in notes)
    loop = int(math.ceil(end / bar)) * bar
    out, last = [], 0
    for r in sorted(hits):
        wait = r - last
        while wait > 254:
            out += [254, 0]
            wait -= 254
        out += [wait, hits[r]]
        last = r
    wait = loop - last
    while wait > 254:
        out += [254, 0]
        wait -= 254
    out += [wait, 0, 0xFF]
    return out, len(hits)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("music", nargs="?", default=str(ROOT / "sound" / "music.json"))
    ap.add_argument("-o", "--out", default=str(ROOT / "src" / "drums.asm"))
    a = ap.parse_args()
    doc = json.loads(Path(a.music).read_text())
    mus = PM.compile_music(PM.load(Path(a.music)))
    L = ["; the songs' drums (tools/drumconv.py): pairs (rows since the last hit, its id),",
         "; then (rows to the loop's end, 0), $FF; DRSL/DRSH by song", "DRSL:"]
    L.append("    .byte " + ",".join(f"<DR_{s['name']}" for s in doc["songs"]))
    L.append("DRSH:")
    L.append("    .byte " + ",".join(f">DR_{s['name']}" for s in doc["songs"]))
    for s, c in zip(doc["songs"], mus["songs"]):
        bts, n = song_stream(s, Path(a.music).parent, c)
        L.append(f"DR_{s['name']}:                ; {n} hits, {len(bts)} bytes")
        for i in range(0, len(bts), 16):
            L.append("    .byte " + ",".join(f"${b:02X}" for b in bts[i:i + 16]))
        print(f"{s['name']}: {n} hits, {len(bts)} bytes")
    Path(a.out).write_text("\n".join(L) + "\n")
    print("wrote", a.out)


if __name__ == "__main__":
    main()
