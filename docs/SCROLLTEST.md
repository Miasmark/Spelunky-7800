# The scroll test cart (2026-11-29)

One Mines level made by the original generator, drawn the way FEASIBILITY.md proposes and
scrolled by the stick. It measures what the picture costs on the fork, and checks the
two hardware questions: a character map in MARIA's RAM, and the short bottom zone's
CHARBASE DLI.

- Build: `python -I tools/stbuild.py [--level 1] [--seed 79191] [--preview] [--p0 KINDS]
  [--nodma]` writes `build/scrolltest.a78`, `-signed.a78` (Pocket, NTSC console), `.sym`,
  and with `--preview` `scrolltest-preview.png` (what the screen should show, 2 screen
  pixels a 160A pixel).
  - Seed 79191 is `budget.py`'s level 1, seed 10: the level with the busiest zone in
    the 200-level budget.
  - `--p0 KINDS` puts those kinds' cells in palette 0. The default is `sLadder`: the
    user's choice (2026-11-29), grey blocks and gold-wood ladders.
  - `--nodma` leaves MARIA's DMA off. The picture is blank, but the idle count is then
    the CPU's own work.
- Play: `Play Scroll Test.bat` (the fork, in a window). The stick scrolls 2 pixels a
  frame; with the button, 6.
- Measure: `python -I tools/stmeasure.py [CART] --tag NAME --end 18000` sweeps the whole
  level windowless. It prints:
  - flips and late flips;
  - spare CPU and frame work;
  - headers, runs, drops;
  - the build's phases (cycles, exact on a `--nodma` cart).

  `python -I tools/stcheck.py build/runs/NAME` compares the run's screenshots with the
  preview.

## What it is

- **Cart:** BankSet `$E002`, the same form as Triangulum.
  - Bank 0 of the CPU's half holds the level's characters and map, which reset copies
    into MARIA's RAM: the characters at `$4000` (16 pages, row 15-k in page k) and the
    map at `$6000` (42 x 34).
  - The fixed bank holds the code (about 2.8K) and the tables.
  - MARIA's fixed half holds the sprites: 63 16-line parts from 19 frames, 39 of the 256
    columns at `$C000`.
- **Colours:** palette 0 is two browns from the plain bricks plus the veins' gold
  (`$12 $23 $1A`); the ladders use it too. Palette 1 is the stone greys (`$03 $06 $0B`),
  for webs, blocks and doors. A cell takes palette 1 only when it draws clearly better that way.
  Sprites share six palettes (2-7), grouped by kind. The background colour is `$01`.
- **Level 1, seed 79191:** 78 distinct cells plus 16 hex digits, 95 of the 128
  characters.
- **The frame** (`src/scrolltest.asm`):
  - An MSTAT poll with two list sets and two DLLs, flipped at the vblank's start.
  - Each frame builds the hidden set: the HUD's header; for each of the 11 or 12
    playfield zones, one indirect header per palette run in the 21-column window; then
    a 4-byte header in every zone each sprite part touches; the ends; the DLL.
  - Then it counts idle loops (14 cycles each) until the next blank: the spare CPU,
    shown on the HUD.
  - A build that runs past the blank shows the old set one frame more. The idle count
    is then what was left of the last of those frames.
- **Vertical fine scroll:**
  - Z0 is 16 - FINE lines and Z11 FINE lines, with no Z11 when FINE is 0.
  - A DLI on the HUD's entry puts CHARBASE back to `$40`, and one on Z11's entry (or the
    blank below it) sets `$50 - FINE`, so Z11 reads its rows' top lines.
  - The handler stores CHARBASE 16 cycles after the NMI.
- **Sprites:** a part at D = y - 16R + 16 goes in zone D>>4 with page P + (D&15), and
  in the next zone with page P + (D&15) - 16; Z11 adds 16 - FINE.
  - The pages above and below a block are holes (`$B0`, `$D0`), so a straddle reads
    zeros.
- **HUD** (hex, every 8th frame): spare idle loops of the last frame, the lowest in 128
  frames, sprite headers, background runs, drops.

## Correct on the fork and on the Pocket

- **The fork:** 13 screenshots at fine offsets 2, 6, 10 and 14, and one at 0 (camera
  22,368: no Z11, the DLI on the blank below), match the preview pixel for pixel over all
  176 playfield lines (`stcheck.py`, the player's square left out). That covers the run
  headers, the sprite straddles, the fine scroll and the bottom zone's DLI. The map and
  characters in MARIA's RAM work. No rules warnings, no headers dropped.
- **The Pocket** (the user, 2026-11-29): `scrolltest-signed.a78` works.
  - At the start position, untouched, the HUD read `048F`/`0490`; the fork reads
    `048E`/`048D`.
  - That's 1-3 idle loops (14-42 cycles) in about 16,000: the fork's timing matches the
    Pocket, so measuring on the fork stands.

## The cost, and the savings

All sweeps cover the whole level (camera y 0-368), alternating fine offsets.
"Builder" is the work with DMA off (`--nodma`), in cycles a frame.

| | builder median | 99% | worst | runs a frame (mean / max) | late flips (DMA on) |
|---|---|---|---|---|---|
| first version | 24,250 | 27,386 | 28,058 | 43.5 / 60 | about half |
| + savings | 14,828 | 22,318 | 23,186 | 43.5 / 60 | 37.6% |
| + savings, ladders in palette 0 | 13,904 | 20,260 | 21,002 | 31.8 / 44 | 24.8% |
| + savings, blocks and ladders in palette 0 | 12,588 | 16,802 | 17,628 | 15.2 / 20 | 0.3% |
| + cheaper sprite lists, ladders in palette 0 (now the default) | 10,978 | 16,914 | 18,048 | 31.8 / 44 | 2.0% |

- **Correction (2026-11-29):**
  - The first report said the cart ran at 60 Hz with 3,934-16,744 cycles spare a frame,
    and that the Lua frame count ran double. Both wrong.
  - The builder alone took about 24,000 cycles. With DMA on, a frame couldn't hold both,
    so the cart flipped every other frame. The Lua count was right, and the "spare"
    figures were what was left of the second frame.
  - `stmeasure.py` now counts frames between flips.
- **The savings:**
  1. **Run headers kept:** each list set keeps its background run headers while the
     camera stays in the same column, row and zone count, and only moves their x by the
     change in fine x. Each set is built every other frame, so at 2 pixels a frame its
     cache holds for about half the builds.
  2. **Objects sorted by x:** the cart walks only the slice that can be in view from the
     camera's column (`XSTART`/`XEND`), reading the tables directly and copying an
     object's fields only once it's in view.
  3. **The DLL kept** per set while FINE is unchanged, and **the HUD** every 8th frame.
  4. **Fewer palette runs** (an art choice, not made yet): blocks and ladders in palette
     0 cut the runs to about a third. That's less to build and less DMA.
- **Where the frame goes now** (DMA off; mean / worst):
  - sprites 8,206 / 11,640: about 270 cycles a header written, two headers for a part
    that straddles;
  - runs 5,713 / 11,553 with today's palette, 2,874 / 4,997 with blocks and ladders in
    palette 0;
  - list ends 824; input 197; list start 238; DLL 90; HUD 63 (a frame's average).
- **With blocks and ladders in palette 0 and DMA on,** the cart holds 60 Hz in all but 11
  of 3,450 frames: median 5,418 cycles spare a frame.

### The sprites, cheaper (2026-11-29)

- **Zone pages once a frame:** `frame_build` fills `ZPH` (13 bytes) with each zone's list
  page in the set being built. `zptr`, the sprites and the list ends read it instead of
  adding the set's offset each time.
- **Headers written inline:** `se_place` does a part's one or two zones straight through.
  It checks the zone range once (`ZLIM` = KMAX + 2), adds Z11's page offset from `ADJ12`
  (16 - FINE), and stores the fill back with `STY ZFILL,X`. There's no subroutine per
  header.
- **Objects sorted by y, not x:** the cart walks the slice that can be in view from the
  camera's tile row (`YSTART`/`YEND`). Over every camera position that tests 23.5
  objects a frame instead of 40.8 (15 in view).
- **Result** (DMA off): the sprite phase went from 8,206 / 11,640 (mean / max) to
  5,077 / 8,175. The builder went from 13,904 / 21,002 (median / worst) to 10,978 /
  18,048. With DMA on, 2.0% of frames miss 60 Hz instead of 24.8%.
  - Six screenshots, fine offsets 0-10, pixel-exact (`build/runs/spr`).
- **Where the frame goes now** (DMA off, mean / max): sprites 5,077 / 8,175; runs
  4,466 / 8,778; list start 428; list ends 525; input 214; DLL 90; HUD 63.

### Column steps (2026-11-29)

The background runs kept by a list set used to be rebuilt whenever the camera had moved
to another column since that set's last build, which was about half the frames (each
set is built every other frame).
- **What it does now:** for a move of 1 or 2 columns with the same row and zone count,
  `bg_step` updates the kept headers one zone at a time in one pass:
  - stepping right, the first header gets one narrower, or goes if it was one column
    wide (the rest move down 5 bytes), and the last one gets wider, or a header is
    appended where a new run begins;
  - stepping left, the mirror;
  - then every header's x from its map address, and the zone's fill.
  - Each zone remembers its first and last runs (`FRT`/`LRT`, per set, in `$1EB0`).
    The order of headers in a zone is left to right.
- **The first version saved nothing.** It walked each step and the x pass separately,
  re-deriving each zone's pointers every time: stepped frames cost 6,000-9,000 cycles,
  as much as rebuilding (background phase mean 4,617 against 4,466). With only about 2.6
  runs a zone, the bookkeeping is the cost.
- **The one-pass version** (DMA off, background phase):

  | | kept frames | stepped / rebuilt frames | mean | max |
  |---|---|---|---|---|
  | before | 1,500-2,500 | 5,500-8,500 (rebuilt) | 4,466 | 8,778 |
  | one-pass steps | 1,500-2,500 | 4,500-7,000 (stepped) | 3,972 | 9,202 |

  Builder (DMA off): median 10,978 to 10,586, 99% 16,914 to 15,934, worst 18,048 to
  18,510 (a change of row still rebuilds everything). With DMA on, 0.2% of frames late
  at 60 Hz (6 of 3,535), from 2.0%.
- **Pixel-exact:**
  - 6 screenshots at 2 pixels a frame (`build/runs/cs2`);
  - 5 at 6 pixels a frame (`--fast`, two-column steps both ways; `build/runs/cs2f`).
  - `stcheck.py`'s camera search is now ±8: at 6 pixels a frame a screenshot can be a
    frame off the log.
- **The worst case comes from a change of tile row:** every zone is rebuilt. A row step
  could move each zone's headers to the zone above or below (the same row, now one zone
  over) and build only the new row. Not done yet.

### The headroom for logic

The two sweeps paired by camera position (3,166 positions; DMA = the DMA-on frame's
work less the DMA-off build there, frames after a late flip left out):
- **DMA a frame:** median 12,432 CPU cycles, 99% 17,290, max 18,200.
- **A 30 Hz tick** (two frames, less two frames' DMA and one build) leaves for logic:
  median 24,600 cycles, 1% 15,400, worst 13,400.
  - With the column steps (`build/runs/cs2`, `cs2_nodma`): median 24,964, 1% 17,600,
    worst 14,772.
- **At 60 Hz there's no room:** 2% of frames are late with no logic at all. The game
  ticks at 30 Hz, as the original does.

## What it means for the game

- **The original runs at 30 frames a second, camera included.** Building the lists on a
  30 Hz tick gives each logic step two frames.
  - With blocks and ladders in palette 0: about 2 x 29,850 - 2 x 11,800 (DMA) - 12,600
    (one build) ≈ 23,500 cycles a tick for logic at the median, roughly 17,000 at the
    worst.
  - With today's palette, a few thousand less.
- **What's left to win, if needed:**
  - sprite headers: a zone pointer table per frame instead of `zptr` per header;
  - objects that sit still: keep their headers like the runs;
  - the list ends: written only for zones whose fill changed.
- **Still to check:** the DLI's deadline when the zone above Z11 is very busy. Not seen
  here, and not measured on hardware.
