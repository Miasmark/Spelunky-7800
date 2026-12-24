#!/usr/bin/env python3
"""The original's sound effects (SFXR WAVs) measured into POKEY frames, one a video frame.

    python -I tools/sfxconv.py [--src build/source/game_1_1/sound] [--out build/sound]
                               [--asm build/sound/sfx.asm] [name ...]

Each effect is cut into NTSC frames (1/59.92 s). In each frame:
- the level: its RMS, as a POKEY volume, the loudest frame of all the effects at 15 (so
  the effects keep their loudness against each other);
- tone or noise: the normalised autocorrelation's best peak (lags for 60 Hz-8 kHz) over
  0.5 is a tone, at that period; else noise;
- a tone: POKEY's pure tone (distortion 5) at the nearest AUDF (the 64 kHz clock);
- noise: POKEY's 17-bit noise (distortion 4) at the AUDF whose rendered noise has the
  same zero-crossing rate (a table made by rendering each AUDF through the toolkit's
  POKEY model, tracker.render).

Then the POKEY version is rendered through the same model and measured the same way
(the report: frames, tone frames, the median pitch error in cents, the level's
correlation), and build/sound/cmp_NAME.wav holds the original, a gap, the POKEY version.
--asm writes the data: SFXN effects; SFXL/SFXH pointers; each effect a frame count, then
AUDF, AUDC a frame.

The SFXR originals are the game's (the Spelunky User License); only the converted frames
go into the repository (the "converted music only" rule).
"""
import argparse
import math
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT.parent / "a7800-toolkit" / "tools"))
import tracker as T  # noqa: E402

FPS = 1789772.5 / 29850.5          # NTSC frames a second (263 lines of 113.5 cycles)
CLOCK = 63921.0                    # POKEY's 64 kHz clock (NTSC)

# the Mines' effects by voice, each voice's in priority order (a later one cuts an
# earlier one on its voice): POKEY channel 4 the pitched sweeps, TIA 0 the short
# impacts, TIA 1 the big ones. Ids: 1-15 POKEY, 16-31 TIA 0, 32-47 TIA 1.
VOICES = {"p": ["bowpull", "climb1", "climb2", "throw", "pickup", "coin", "gem", "jump", "chestopen", "die",
               "damsel", "kiss", "teleport"],
          "t0": ["steps", "push", "jetpack", "whip", "break", "arrowtrap", "hit", "hurt", "crunch",
                 "mattockbreak"],
          "t1": ["hat", "ohat", "snare", "kick", "kicksnare", "thud", "thump", "cavemandie",
                 "explosion", "shotgun", "smallexplode", "ghost"]}
# effects added after the first set (the shopkeeper's, 2026-12-03): left out of the
# loudness reference
LATE = {"push", "thud", "bowpull", "teleport", "shotgun", "kiss", "crunch", "smallexplode", "ghost",   # (G3: the boulder's, the
        "jetpack", "mattockbreak", "climb2"}                    #   sacrifice's, the ghost's;
                                                                #   G5: the jetpack's, the mattock's)
# the drums: made for the TIA, not measured (AUDC, AUDF, AUDV a frame); the music's drum
# tracks play them on TIA 1 (src/sound.asm), under that voice's effects
DRUMS = {
    "hat": [(8, 0, 6), (8, 0, 3), (8, 0, 1)],
    "ohat": [(8, 0, 6), (8, 0, 5), (8, 0, 4), (8, 0, 3), (8, 0, 2), (8, 0, 1)],
    "snare": [(6, 5, 10), (8, 6, 11), (8, 7, 9), (8, 8, 7), (8, 9, 5), (8, 10, 3), (8, 11, 1)],
    "kick": [(6, 6, 14), (6, 7, 13), (6, 8, 12), (6, 10, 10), (6, 12, 8), (6, 13, 6),
             (6, 14, 4), (6, 14, 2)],
    # the two on one row (one TIA voice): the kick's thump, then the snare's noise
    "kicksnare": [(6, 6, 14), (6, 8, 12), (8, 6, 11), (8, 7, 9), (8, 8, 7), (8, 9, 5),
                  (8, 10, 3), (8, 11, 1)],
}
# stored a pair for every two frames (src/sound.asm sfx_play)
HALF = {"bowpull", "push"}
# silent frames after it: it is asked for again when it ends, and that cuts the frames queued
PAD = {"push": 10}
BASE = {"p": 1, "t0": 16, "t1": 32}
MINES = [n for v in ("p", "t0", "t1") for n in VOICES[v]]


def voice_of(name):
    return next(v for v, ns in VOICES.items() if name in ns)


def id_of(name):
    v = voice_of(name)
    return BASE[v] + VOICES[v].index(name)


def read_wav(path):
    w = wave.open(str(path))
    n, sw, ch, sr = w.getnframes(), w.getsampwidth(), w.getnchannels(), w.getframerate()
    raw = w.readframes(n)
    if sw == 1:
        x = (np.frombuffer(raw, dtype=np.uint8).astype(np.float64) - 128) / 128
    else:
        x = np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    return x, sr


def frames_of(x, sr):
    per = sr / FPS
    n = int(math.ceil(len(x) / per))
    return [x[int(round(k * per)):int(round((k + 1) * per))] for k in range(n)]


def zcr(f, sr):
    s = np.signbit(f)
    return np.count_nonzero(s[1:] != s[:-1]) * sr / max(1, len(f) - 1) / 2


def pitch(f, sr, lo=60, hi=8000):
    """(frequency, strength): the normalised autocorrelation's best peak."""
    f = f - f.mean()
    e = float(np.dot(f, f))
    if e <= 1e-9 or len(f) < 64:
        return 0.0, 0.0
    mn, mx = max(2, int(sr / hi)), min(len(f) - 16, int(sr / lo))
    if mx <= mn:
        return 0.0, 0.0
    ac = np.correlate(f, f, mode="full")[len(f) - 1:]
    rs = np.array([ac[L] / math.sqrt(float(np.dot(f[:len(f) - L], f[:len(f) - L]))
                                     * float(np.dot(f[L:], f[L:])) + 1e-12)
                   for L in range(mn, mx)])
    # past the first decorrelation (a smooth wave correlates at short lags whatever its
    # pitch), then the shortest lag within 3% of the best (a period's multiples all
    # score about as well), at its local peak, refined by a parabola
    low = np.nonzero(rs < 0.3)[0]
    if not len(low):
        return 0.0, 0.0
    k0 = int(low[0])
    best = float(rs[k0:].max())
    if best <= 0.3:
        return 0.0, 0.0
    k = k0 + int(np.argmax(rs[k0:] >= best * 0.97))
    while k + 1 < len(rs) and rs[k + 1] > rs[k]:
        k += 1
    lag = float(mn + k)
    if 0 < k < len(rs) - 1:
        a_, b_, c_ = rs[k - 1], rs[k], rs[k + 1]
        d = a_ - 2 * b_ + c_
        if d < 0:
            lag += 0.5 * (a_ - c_) / d
    return sr / lag, float(rs[k])


def tone_audf(freq):
    return max(0, min(255, int(round(CLOCK / (2 * freq) - 1))))


def render_rows(rows, path, tia=False):
    """rows: (dist, audf, vol) for POKEY channel 4, or (audc, audf, vol) for TIA 0, one a
    frame -> a WAV through the model."""
    if tia:
        s = T.Song(title="sfx", region="ntsc", chip="tia")
        for r in rows:
            s.add([r, (0, 0, 0)])
    else:
        s = T.Song(title="sfx", region="ntsc", chip="pokey")
        for r in rows:
            s.add([(0, 0, 0), (0, 0, 0), (0, 0, 0), r], audctl=0)
    T.render(s, str(path), gain=0.8)


_TIANOISE = None


def tia_noise_table(tmp):
    """AUDF -> the zero-crossing rate of the TIA's white noise (AUDC $8), rendered."""
    global _TIANOISE
    if _TIANOISE is None:
        _TIANOISE = {}
        for a in range(32):
            p = tmp / f"tnoise_{a}.wav"
            render_rows([(8, a, 12)] * 6, p, tia=True)
            x, sr = read_wav(p)
            _TIANOISE[a] = zcr(x[len(x) // 3:], sr)
            p.unlink()
    return _TIANOISE


def tia_tone(hz):
    """(audc, audf) of the TIA's tones ($4, $C, $6, $E) nearest hz."""
    best = None
    for c in (4, 12, 6, 14):
        for f in range(32):
            got = T.frequency(c, f)
            if got:
                e = abs(math.log2(got / hz))
                if best is None or e < best[0]:
                    best = (e, c, f)
    return best[1], best[2]


_NOISE = None


def noise_table(tmp):
    """AUDF -> the zero-crossing rate of POKEY's distortion-4 noise, rendered."""
    global _NOISE
    if _NOISE is None:
        _NOISE = {}
        for a in range(0, 256, 3):
            p = tmp / f"noise_{a}.wav"
            render_rows([(4, a, 12)] * 6, p)
            x, sr = read_wav(p)
            _NOISE[a] = zcr(x[len(x) // 3:], sr)
            p.unlink()
    return _NOISE


def noise_audf(rate, table):
    return min(table, key=lambda a: abs(math.log((table[a] + 1) / (rate + 1))))


def convert(name, src, out, ref, table, ttable=None):
    x, sr = read_wav(src / f"{name}.wav")
    fr = frames_of(x, sr)
    rows, kinds = [], []
    tia = voice_of(name) != "p"
    for f in fr:
        rms = float(np.sqrt(np.mean(f * f))) if len(f) else 0.0
        vol = int(round(15 * rms / ref))
        vol = max(0, min(15, vol))
        hz, strength = pitch(f, sr)
        if tia:
            if vol == 0:
                rows.append((0, 0, 0))
                kinds.append(("-", 0))
            elif strength > 0.5 and hz >= 11:
                c, a = tia_tone(hz)
                rows.append((c, a, vol))
                kinds.append(("t", hz))
            else:
                z = zcr(f, sr)
                a = min(ttable, key=lambda k: abs(math.log((ttable[k] + 1) / (z + 1))))
                rows.append((8, a, vol))
                kinds.append(("n", z))
            continue
        if vol == 0:
            rows.append((0, 0, 0))
            kinds.append(("-", 0))
        elif strength > 0.5 and hz >= 126:
            rows.append((5, tone_audf(hz), vol))
            kinds.append(("t", hz))
        elif strength > 0.5 and hz >= 20:        # under the pure tone's reach: the bass
            midi = 69 + 12 * math.log2(hz / 440.0)
            a6, _ = T.pokey_best_audf(4, midi, dist=6, period=15)
            if a6 is None:
                rows.append((4, noise_audf(zcr(f, sr), table), vol))
                kinds.append(("n", zcr(f, sr)))
            else:
                rows.append((6, a6, vol))
                kinds.append(("b", hz))
        else:
            rows.append((4, noise_audf(zcr(f, sr), table), vol))
            kinds.append(("n", zcr(f, sr)))
    while rows and rows[-1][2] == 0:
        rows.pop()
    # the POKEY version, measured the same way
    p = out / f"pokey_{name}.wav"
    render_rows(rows + [(0, 0, 0)] * 4, p, tia=tia)
    y, sry = read_wav(p)
    fy = frames_of(y, sry)
    cents, lv0, lv1 = [], [], []
    for k, r in enumerate(rows):
        if k >= len(fy):
            break
        lv0.append(float(np.sqrt(np.mean(fr[k] * fr[k]))) if len(fr[k]) else 0.0)
        lv1.append(float(np.sqrt(np.mean(fy[k] * fy[k]))) if len(fy[k]) else 0.0)
        if kinds[k][0] == "t":
            hz, st = pitch(fy[k], sry)
            if kinds[k][1] > 1000:               # (high: a period of a fraction of a
                hz = zcr(fy[k], sry)             #   sample fools the autocorrelation)
            if hz > 0:
                cents.append(abs(1200 * math.log2(hz / kinds[k][1])))
    corr = float(np.corrcoef(lv0, lv1)[0, 1]) if len(lv0) > 2 and np.std(lv1) > 0 else 1.0
    # the comparison: the original, a quarter second, the POKEY version
    gap = np.zeros(int(sr / 4))
    yy = np.interp(np.arange(0, len(y), sry / sr), np.arange(len(y)), y) if sry != sr else y
    both = np.concatenate([x, gap, yy * (np.max(np.abs(x)) / (np.max(np.abs(yy)) + 1e-9))])
    w = wave.open(str(out / f"cmp_{name}.wav"), "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes((np.clip(both, -1, 1) * 32000).astype(np.int16).tobytes())
    w.close()
    nt = sum(1 for k in kinds[:len(rows)] if k[0] in "tb")
    nn = sum(1 for k in kinds[:len(rows)] if k[0] == "n")
    med = sorted(cents)[len(cents) // 2] if cents else 0
    return rows, (len(rows), nt, nn, med, corr)


def asm_lines(effects):
    """SFXL/SFXH by id - 1 (47 entries: 1-15 POKEY, 16-31 TIA 0, 32-47 TIA 1; none: 0)."""
    by = {id_of(n): n for n, _ in effects}
    L = ["SFXL:"]
    L.append("    .byte " + ",".join(f"<SFX_{by[i]}" if i in by else "0" for i in range(1, 48)))
    L.append("SFXH:")
    L.append("    .byte " + ",".join(f">SFX_{by[i]}" if i in by else "0" for i in range(1, 48)))
    for n, rows in effects:
        tia = voice_of(n) != "p"
        L.append(f"SFX_{n}:                ; {len(rows)} frames: AUDF, "
                 + ("AUDC << 4 | AUDV (TIA)" if tia else "AUDC (POKEY)"))
        if n in HALF:
            rows = rows[:len(rows) // 2 * 2] + [(0, 0, 0)] * PAD.get(n, 0)
        bts = [len(rows)]
        if n in HALF:
            rows = rows[::2]
        for d, a, v in rows:
            bts += [a, (d << 4) | v] if tia else [a, (d << 5) | v]
        for i in range(0, len(bts), 16):
            L.append("    .byte " + ",".join(f"${b:02X}" for b in bts[i:i + 16]))
    return L


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--src", default=str(ROOT / "build" / "source" / "game_1_1" / "sound"))
    ap.add_argument("--out", default=str(ROOT / "build" / "sound"))
    ap.add_argument("--asm")
    ap.add_argument("--ids", help="the ids' equates (SN_NAME = id, by priority) for every bank")
    a = ap.parse_args()
    src, out = Path(a.src), Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    names = a.names or MINES
    ref = 0.0                        # the loudest frame of all (of the first effects:
    for n in names:                  #   one added later is held under it, clipped at
        if n in DRUMS or n in LATE:  #   15, so the others keep their levels)
            continue
        x, sr = read_wav(src / f"{n}.wav")
        for f in frames_of(x, sr):
            if len(f):
                ref = max(ref, float(np.sqrt(np.mean(f * f))))
    table = noise_table(out)
    ttable = tia_noise_table(out)
    effects = []
    print(f"{'effect':12} {'voice':>5} {'frames':>6} {'tone':>5} {'noise':>5} {'cents':>6} {'level r':>8}  bytes")
    for n in names:
        if n in DRUMS:
            effects.append((n, DRUMS[n]))
            print(f"{n:12} {voice_of(n):>5} {len(DRUMS[n]):6}  (a drum, made)")
            continue
        rows, (nf, nt, nn, med, corr) = convert(n, src, out, ref, table, ttable)
        effects.append((n, rows))
        print(f"{n:12} {voice_of(n):>5} {nf:6} {nt:5} {nn:5} {med:6.0f} {corr:8.2f}  {1 + 2 * nf}")
    print(f"all: {sum(1 + 2 * len(r) for _, r in effects)} bytes of frames")
    if a.asm:
        Path(a.asm).write_text("; the effects' POKEY frames (tools/sfxconv.py; bank 2)\n"
                               + "\n".join(asm_lines(effects)) + "\n")
        print("wrote", a.asm)
    if a.ids:
        Path(a.ids).write_text(
            "; the effects' ids (tools/sfxconv.py): LDA #SN_X / JSR sfx_req; a later id\n"
            "; cuts an earlier one's effect, not the other way\n"
            + "".join(f"SN_{n.upper():10s} = {id_of(n)}\n" for n, _ in effects))
        print("wrote", a.ids)


if __name__ == "__main__":
    main()
