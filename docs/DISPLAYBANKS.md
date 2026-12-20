# Display banks and a landing pad (design, parked 2026-12-20)

**Status: parked until the Mines cart is finished.** Measured on KEEP_g1look (b88e3f8).
Nothing here is built. Rerun the measurements (see the last section) before you build any
of it: they depend on which bank each piece of code lives in.

**The short answer:**
- **The design works if it is built in its cheap form.** That form holds the CPU only in frames that draw per-level art, and only over the zones that draw it.
- **The Mines cart doesn't need it.**
- **The four-cart plan (PLAN 3.2 C) doesn't need it either.** One area per cart means every bank's window can already hold that area's art.
- **It earns its keep in two cases:**
  - one cart holding several areas, on a bigger BankSet;
  - one cart needing more than one window's worth of art, with the rarely seen art kept apart.

## 1. The problem

BankSet has one bank register for the CPU and MARIA. Whatever bank the code has in, MARIA
reads her half of that same bank for any window art (`$8000-$BFFF`). Today the build makes
MARIA's half of banks 0-6 identical (stbuild's assert "MARIA's bank k differs"). So the
window holds **one art set for the whole cart**:
- block $80, columns 0-213 (straddles below it read MARIA RAM);
- block $A0;
- the hole pages $90 and $B0, for non-straddlers.

The idea is to let the window differ between banks. The **display banks** carry the art for
what is on screen now. Code in any other bank is kept out of the CPU while MARIA draws from
the window.

What it buys, and what it doesn't:
- **It buys:** a choice of window art per area (or per kind of level), from the MARIA halves
  of banks that today hold copies of the same bytes.
- **It doesn't buy CPU bytes.** The other banks' MARIA halves were never CPU room.
- **It doesn't buy more art per frame.** One frame still draws from one window's worth of
  art, plus MARIA's RAM and the fixed bank.

## 2. Measured (2026-12-20)

`build/harness/bankprobe.lua` takes one sample per line, at MARIA's first display-list
fetch, while the CPU is halted. It records:
- the bank in, from a write tap on CURBANK;
- the PC;
- whether fixed code was called from banked code, found from the stack.

`build/harness/bankroutines.py` maps the samples to routines in each bank. Each call tree's
bytes are counted by name, and tables count too. The runs: five input seeds, 6,000 frames
each, random play, 25,294 play frames. Reports are in `build/bankprobe/`; the full output is
`routines_14.txt`.

**Where the drawn lines' time goes** (rasters 41-232):

| | Share of drawn lines |
|---|---|
| Banked code (window PC) | 38.7% |
| Fixed code, the main loop's own (camera, the list builder, player) | 27.3% |
| The idle wait for the flip | 20.2% |
| Fixed code called from banked code | 12.8% |
| The NMI | 1.1% |

**The bank in** during drawn lines:

| Bank | Share |
|---|---|
| 1 | 67.4% |
| 4 | 18.0% |
| 2 | 12.6% |
| 0 | 1.4% |
| 3 | 0.6% |

**Display banks {1,4}:** 14.6% of drawn lines have another bank in. The biggest holders, all in bank 2:

| Routine | Share of drawn lines |
|---|---|
| `snd_fill` | 2.2% |
| `MU_TICK` | 1.6% |
| `tr_pick` | 1.2% |
| `tr_loose` | 0.8% |
| `sfx_play` | 0.7% |
| `im_bags` | 0.7% |

**Bank 2's per-step trees.** These are the code and tables each entry reaches:

| Tree | Bytes | Share of drawn lines |
|---|---|---|
| Sound fill (`snd_fill`) | 3,480, mostly data: the cave song, drums, effects | 5.0% |
| Treasure step (`tr_step`) | 2,585 | 5.2% |
| Both | 6,065 | 10.2% |

**Room** (CPU half):

| Bank | Free |
|---|---|
| 1 | 2,234 |
| 2 | 3,762 |
| 3 | 4,126 |
| 4 | 2,189 |
| 5 | 1,174 |
| 6 | 0 |
| 0 | 15,355 (most of it below the test level block) |
| Fixed | 1,925 (code ends at $F7FB) |

So the two trees don't fit in banks 1, 4 or the fixed bank today.

**The free lines** (rasters 16-40 and 233-258): fixed code 52.4%, banked code 27.8%, idle 19.8%.

Idle per 30 Hz step:
- the free lines: about 3,100 cycles (at 113 a free line);
- the drawn lines: about 3,800 (at 49 a drawn line).

**What a pad would hold.** The CPU waits from the first held line, so the cost is how early
that line comes, not how long the held code runs:

| Case | Frames held | Lines held a frame | Cycles a step |
|---|---|---|---|
| Display {1,4}, hold to the free lines | 79.0% | 110.5 | about 10,800 |
| ... with the two bank-2 trees moved | 55.5% | 79.2 | about 7,800 |
| ... and the HUD moved too | 48.6% | 69.1 | about 6,800 |
| Display {1,2,4} | 50.3% | 70.5 | about 6,900 |
| **Display {1,4}, hold only over the art lines** | **6.8%** | **3.1** | **about 300** |
| ... with the two bank-2 trees moved | 3.5% | 1.7 | about 160 |

The first held line comes from many short calls. Today the most common are the wrappers
with bank 2 in (`area2`, `dm_call`: 27%), then `snd_fill`, then bank 3's per-step checks
(`sk_theft`, `kz_hsale`) and bank 0's `hud`. Holding to the free lines would cost more than
a step's whole idle time (about 6,900 cycles), so steps would run late all the time.

The last row of the first group uses **today's window art as a stand-in** for display-only
art. Window art is on 22.4% of play frames today, about 39 lines when it is there. Art seen
on more of the screen pushes the cost toward the first row.

## 3. The design

### 3.1 Two kinds of window block

- **Common blocks:** the same bytes in every bank, as today. They're safe at any time. Put
  here what is on screen often: the player, the items, the area's main enemies.
- **Display-only blocks:** different bytes per area (or per kind of level), present only
  in that area's display banks. Put here what is on screen rarely: specials, bosses,
  rare enemies.

The display set is chosen per level. On a several-area cart, it is the area's code banks
(the Mines: 1 and 4). Those banks run most of the drawn lines anyway.

### 3.2 The builder marks the frame

When it builds a set, the list builder notes two things:
- whether any header points into a display-only block;
- the first and last zones that do.

A frame with none needs nothing: no hold, no checks. That covers 78% of frames on today's
stand-in.

### 3.3 The gate and the pad

For marked frames:

1. **Two DLIs, placed by the builder.** One goes on the first art zone's DLL entry, the
   other on the entry after the last art zone. The first sets `DRAWING`, the second clears
   it. They have to fit the NMI's existing chain: the HUD's DLI, the message's way back and
   the bottom zone's DLI.
2. **The check, at the first DLI.** If CURBANK isn't a display bank (a table `DISPT`,
   indexed by bank), the NMI saves the stacked return address and P to `PADPC`/`PADP`. It
   rewrites the return address to `pad` and returns.
   - **The NMI never writes the bank register.** The rule "interrupts never switch banks"
     holds: it only edits its own stack frame.
3. **`pad`** (fixed bank, main thread):
   - it saves A, then puts a display bank in (`STA BANKSEL` only: CURBANK keeps the
     interrupted bank);
   - it spins until `DRAWING` clears;
   - then it puts CURBANK's bank back, pushes `PADPC` and `PADP`, restores A and does an
     `RTI`.
   - The held code resumes with its registers, flags and decimal mode as they were.
4. **The gate, in every bank write that can run while drawing:**
   - `a2_in` and its restore (`area2`, `th_call`, `dm_call` and `b0_call` all pass through it);
   - `sh_go`;
   - `cell_fix` ([src/enemies.asm:384](../src/enemies.asm#L384): bank 6 in during play, with no CURBANK write).

   With `DRAWING` set and the target outside `DISPT`, the gate waits until `DRAWING`
   clears, then switches. The level start's writes and `bank_copy` run with DMA off, so
   they're exempt.

**Rules the code must follow:**
- **CURBANK before BANKSEL, at every switch** (the wrappers already do this). The window
  between the two stores is a few cycles. A switch caught there is fixed when the pad
  resumes, because the pad writes BANKSEL from CURBANK.
  - `cell_fix` breaks the rule: it writes BANKSEL without CURBANK. That also hides bank 6
    from the probe; its time counts under the caller's bank.
- **No pad work.** The pad only waits, so nothing reads half-stepped game state. Doing
  useful work in the pad, such as building the next frame's lists, would need a snapshot of
  the draw inputs and a pipelined main loop (logic a step ahead of the build). That is a
  much bigger change, and it isn't part of this design.

**Estimated cost:**
- fixed bank about 150-200 bytes: the check about 25, `pad` about 30, the end DLI about 10,
  gates about 12 per site at five sites, `DISPT` 8, the builder's marks about 30-40;
- RAM about 8 bytes;
- cycles: one compare per wrapper call in marked frames, plus the holds (table above).

### 3.4 Variants looked at and not taken

- **Hold to the free lines every frame (no builder marks):** about 10,800 cycles a step
  today (section 2). Not viable.
- **An art-only display bank** (no code bank in while drawing, so every bank's window could
  be a different art set): 51.5% of the drawn lines' work is banked code, or fixed code
  called from it. That is about 9,700 cycles a step, which would have to move into the free
  lines, which have about 3,100 idle. Not viable without pipelining.
- **Moving bank 2's per-step trees into display banks first:** 6,065 bytes, and there's no
  room. In the cheap form it saves only about 140 cycles a step. Not worth it.
  - **Correction:** the 2026-12-20 reply called this "the cheap step". It isn't cheap.
- **A scheduler instead of a pad** (running the calls into other banks only in the free
  lines): the calls are synchronous; callers use the results. Only fire-and-forget work
  could be queued: `snd_fill`, `hud`. Moving `snd_fill` to the step's start would put it in
  the free lines in most steps, but every effect would sound up to a step later, and the
  sound logs would move. Not needed in the cheap form.

## 4. When to build it

- **Not for the Mines cart.** Its art plan covers it: MARIA's RAM loaded per level, the hole
  pages, window $80 cut to fit (PLAN 2.4, 2.4b).
- **Not for the four-cart plan.** Each cart has one area, so every bank's window can hold
  that area's art. PLAN 3.4 question 6 (area art or shared art in window $80) is about what
  one window holds, and this design doesn't change that.
- **Build it if:**
  - one cart holds several areas (a 2x256K BankSet; the fork takes it, while the Pocket
    core and the flash cart are unknown, and the "no bigger cart" rule would have to
    change); or
  - an area's specials need art beyond its window, and that art is on screen rarely.
- **A bank-plan rule to keep from now on, cheap whatever happens:** put per-step code in
  the area's code banks or the fixed bank. Give the shared banks' per-step checks an early
  test in the caller, so the wrapper is called only when there is work. Section 6 has the
  measured candidates (`tr_bank`, `sk_theft`, `im_lock`, `im_keys`). This also saves wrapper
  time now.

## 5. When revisiting

1. Rerun the measurements on the current build (below). The numbers move with the bank map.
2. Choose the display-only blocks and the art for them. Count how often that art is on
   screen: the cost follows it.
3. Build in this order, checking each step with the fork's window check (branch
   `maria-bank-check`):
   1. `cell_fix` writes CURBANK.
   2. The builder's marks and the two DLIs, with no hold yet. Check that `DRAWING` brackets
      the art zones (a Lua tap).
   3. The gate and `pad`. Make a test cart whose non-display banks have the display-only
      blocks inverted, as `build/harness/bankcheck_mk.py` does. The fork must stay silent.
   4. Run `headroom.py` over the 91 runs for the time, and the full regression. The logic
      doesn't change, and playercmp compares by step, so it should come out identical.

**Measuring again:**

```sh
sh build/harness/bankprobe.sh build/game.a78 1 2 3 4 5     # about 2 minutes, in parallel
python -I build/harness/bankroutines.py --top 25 --free 'build/bankprobe/free?.txt' \
    --nd 'build/bankprobe/nd?.txt' build/bankprobe/pc?.txt
```

- `bankprobe.lua`'s DISP variable sets the display banks (default 1,4).
- `bankroutines.py` checks that its own build of the cart matches `KEEP_g1look`'s; change
  that path for a newer checkpoint.

## 6. Testing in the caller (measured and built 2026-12-20)

**What it is:** several banked calls run every step and usually find nothing to do. A test
in the caller would skip the wrapper in the usual case.

**How it was measured:**
- `build/harness/calltap.lua` (runner `calltap.sh`) times every call through `a2_in` and
  names its call site. It taps the two CURBANK writes `a2_in` makes, on the way in and on
  the way out.
- `build/harness/callsites.py` names each site's routine and each entry's target.
  `bankmap.py` is now shared with `bankroutines.py`.
- The runs: five seeds, 9,711 steps. Report: `build/calltap/sites.txt`.
- The cycles are machine time, so DMA's halts are included. The wrapper's own cost is about
  73 cycles a call; about 44 of them fall outside the measured span and are added.

**Totals:** 15.7 banked calls a step, about 1,150 cycles a step in wrappers alone.

**The four candidates:**

| Call site → target | Calls a step | Mean cycles | The callee's usual case | The test in the caller | Bytes |
|---|---|---|---|---|---|
| 2:`tr_step` (`tr_all`) → 0:`tr_bank` | 0.99 | 139 + 44 | adds a zero amount collected to MONEY | `LDA COLL1 / ORA COLL0 / BEQ` an RTS (COLL2 is 0 there) | bank 2, +6 |
| 2:`im_use` → 3:`sk_theft` | 1.00 | 97 + 44 | `kz_hsale`: nothing held | `LDA HOLD / BEQ imu_go` | bank 2, +5 |
| 1:`traps_coll` → 2:`im_lock` | 1.00 | 59 + 44 | nothing held, or not a key | `LDX HOLD / BEQ / LDA ETYP-1,X / CMP #ET_KEY / BNE` | bank 1, about +12 |
| fixed `pl_pad` → 2:`im_keys` | 1.00 | 130 + 44 | the bomb and rope caps, the WHOA timer, no K_J or K_A press | skip unless K_J or K_A was pressed, PSPR is WHOA, or bombs or ropes are 100+; otherwise `WHOAT = WHOAMAX` | fixed, about +27 (WHOAMAX defined there too) |

**What it gains:**
- About 550 cycles a step (machine time) in all; each test costs 5-30 cycles on its skip path.
- Bytes: bank 1 +12, bank 2 +11, fixed +27.
- Every test repeats the callee's own first test exactly, so the logic doesn't change. The
  twin comparisons and the full regression should come out identical.

**For the pad** (section 2's per-frame logs): `snd_fill`, `tr_step` and `im_use` stay in
bank 2 and do real work every step, so the tests help a pad mostly when bank 2 is a display
bank too:

| Case | Hold to the free lines | Hold over the art lines only |
|---|---|---|
| Display {1,2,4} | about 6,900 cycles a step | about 120 |
| ... with the `sk_theft` and `tr_bank` tests | 4,700 to 2,600 | 97 to 80 |

The lower figure in each range also drops the wrapper lines with banks 0 or 3 in, an upper
bound on the benefit. The flag-less form (holding to the free lines) is still too costly.
The cheap marked form was cheap already.

**Not a caller test, but close:**
- `an_look` (fixed `en_draw` → bank 4, 3.4 calls a step, mean 127 cycles) picks each
  snake's or bat's frame. It does real work, but wrappers make up about 250 cycles a step of
  it.
- Moving it into the fixed bank (89 bytes plus its tables ANGLO, ANPG, ANPW) would save
  that.
- Bank 4 is a display bank, so this is about speed only.

**Built (2026-12-20, KEEP_calltest)** by `build/harness/patch_calltest.py`, as the table
says. WHOAMAX moved from src/items.asm to src/player.asm (the fixed bank), and bank 2 sees
it there.
- **Room:** bank 1 +12 bytes (14,162 used), bank 2 +14 (12,636), fixed +33 (code to
  $F81C, 1,892 free below $FF80). Every build kind fits: game, --fixed, --verify,
  --measure, --prof, --fixed --prof.
- **The calls** (calltap on the new cart, five seeds, 9,822 steps):
  - `im_keys` 1.00 -> 0.06 a step (it runs only on a press it reads);
  - `sk_theft`, `im_lock` and `tr_bank` no longer show in the usual case;
  - banked calls 15.7 -> 9.6 a step. Part of that is different play: the input is per
    frame, so faster steps meet it at different steps. Report: `build/calltap/sites_ct.txt`.
- **The full regression:** identical to G1-10's. Its one new block, `g1_lookkey`, is a run
  added to the script after G1-10's results were saved. It matches every step.
  `build/harness/fullreg_ct.txt`.
- **Headroom** (`build/harness/hrset.sh`: the same 139 regression runs before and after;
  `build/o1/headroom_pre_ct.txt`, `headroom_ct.txt`):
  - median spare 5,603 -> 6,197 cycles a step (+594);
  - late steps 8,631 -> 8,266 of 25,544 (33.8% -> 32.4%);
  - every run's median spare rose: +506 at the median, +132 to +2,164;
  - 64 runs have fewer late steps, and none has more.
