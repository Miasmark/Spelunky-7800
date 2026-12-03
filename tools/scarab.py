"""The scarab's speeds on the cart (src/mines2.asm), against the original's doubles.

The original sets xVel = 4 cos(dir), yVel = -4 sin(dir) (degrees through degtorad), with
dir = rand(0,360), or point_direction(x+8, y+8, player) + 180 when the player is within
64. Each step moveTo moves floor(|v|) pixels, one more when oGame.time mod round(1/frac)
is 0; then v goes 0.5 toward 0, and to 0 under 1. So what the cart must get right is
floor(|v|) and round(1/frac) at every v, v - 0.5, ... down to 0.

The cart keeps v as a signed 8.16 and works n = round(65536 / F) exactly from its 16-bit
fraction F. Its magnitudes:
- dir = rand(0,360): COS4[r] = floor(4 cos(r) 65536) for r = 0..90, by quadrant;
- the flee: floor(4 |a| 65536 / sqrt(s)) exactly (a = dx or dy, s = dx^2 + dy^2), plus 1
  when s is a square (the value is a fraction the double can't hold, and its rounding
  noise decides ties such as round(1/0.4)), except where the noise went down (FLEE_DOWN).
check() compares every case by the pixels moved each step for every time mod 2520 (each
n under 10 sees all its residues; larger n differ only at rare times: counted apart).
"""
import math

T_MOD = 2520


def orig_seq(v):
    out = []
    while True:
        a = abs(v)
        f = a - math.trunc(a)
        n = 0
        if f != 0 and round(1 / f) != 0:
            n = round(1 / f)
        out.append((math.floor(a), n))
        if v > 0:
            v -= 0.5
        elif v < 0:
            v += 0.5
        if abs(v) < 1:
            v = 0
        if v == 0:
            return out


def cart_seq(m):
    """m: |v| * 65536, as the cart keeps it."""
    out = []
    while True:
        f = m & 0xFFFF
        n = ((131072 // f) + 1) // 2 if f else 0
        out.append((m >> 16, min(n, 0xFFFF)))
        if m:
            m -= 32768
        if m < 65536:
            m = 0
        if m == 0:
            return out


def moves(seq, big=False):
    """Pixels each step for each time mod 2520; n of 10 or more left out unless big."""
    return [tuple(fl + (1 if n and (n < 10 or big) and t % n == 0 else 0)
                  for t in range(T_MOD)) for fl, n in seq]


COS4 = [math.floor(abs(4 * math.cos(r * math.pi / 180)) * 65536) for r in range(91)]


def angle_mags(d):
    """The cart's (|xVel|, xVel < 0, |yVel|, yVel < 0) for dir = d (0..360)."""
    q, r = divmod(d % 360, 90)
    c, s = COS4[r], COS4[90 - r]
    return [(c, False, s, True), (s, True, c, True),
            (c, True, s, False), (s, False, c, False)][q]


def flee_mag(a, s):
    m = math.isqrt((a * a << 36) // s) if a else 0
    if a and a * a != s and math.isqrt(s) ** 2 == s:
        m += 1
    return m


def orig_flee(dx, dy):
    d = math.degrees(math.atan2(-dy, dx)) % 360 + 180
    r = d * math.pi / 180
    return 4 * math.cos(r), -4 * math.sin(r)


def flee_down():
    """The square cases whose double fell below the fraction: no + 1 there."""
    out = []
    for dx in range(-63, 64):
        for dy in range(-63, 64):
            s = dx * dx + dy * dy
            if s == 0 or s >= 4096 or math.isqrt(s) ** 2 != s:
                continue
            for axis, v, a in ((0, *orig_flee(dx, dy)[:1], dx), (1, orig_flee(dx, dy)[1], dy)):
                if not a or a * a == s:
                    continue
                if moves(orig_seq(v), True) != moves(cart_seq(flee_mag(a, s)), True) and \
                        moves(orig_seq(v), True) == moves(cart_seq(flee_mag(a, s) - 1), True):
                    out.append((dx, dy, axis))
    return out


def check():
    bad, rare = [], 0
    for d in range(361):
        r = d * math.pi / 180
        mx, nx, my, ny = angle_mags(d)
        for v, m, neg in ((4 * math.cos(r), mx, nx), (-4 * math.sin(r), my, ny)):
            if abs(v) > 1e-9 and (v < 0) != neg:
                bad.append(("angle sign", d, v))
            if moves(orig_seq(v)) != moves(cart_seq(m)):
                bad.append(("angle", d, v, m / 65536))
            elif moves(orig_seq(v), True) != moves(cart_seq(m), True):
                rare += 1
    down = set(flee_down())
    n = 0
    for dx in range(-63, 64):
        for dy in range(-63, 64):
            s = dx * dx + dy * dy
            if s == 0 or s >= 4096:
                continue
            vx, vy = orig_flee(dx, dy)
            for axis, v, a in ((0, vx, dx), (1, vy, dy)):
                n += 1
                m = flee_mag(a, s) - ((dx, dy, axis) in down)
                if a and abs(v) > 1e-9 and (v < 0) != (a > 0):
                    bad.append(("flee sign", dx, dy, v))
                if moves(orig_seq(v)) != moves(cart_seq(m)):
                    bad.append(("flee", dx, dy, axis, v, m / 65536))
                elif moves(orig_seq(v), True) != moves(cart_seq(m), True):
                    rare += 1
    return bad, rare, n, sorted(down)


if __name__ == "__main__":
    bad, rare, n, down = check()
    print(f"flee cases {n}; the + 1's exceptions {len(down)}: {down}")
    print(f"differ (small n): {len(bad)}")
    for b in bad[:30]:
        print("  ", b)
    print(f"differ only where n >= 10 (rare times): {rare}")
