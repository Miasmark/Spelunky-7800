# Budget: the Mines (2026-11-29)

Measured on the original generator, run as written (`tools/levelgen.py`, see FINDINGS
"Running the original generator"): Mines levels 1-4, 50 seeds each, 200 levels.
Reproduce:

    python -I tools/budget.py build/gmk --levels 1-4 --seeds 50          (high detail)
    python -I tools/budget.py build/gmk --levels 1-4 --seeds 50 --low    (low detail)
    python -I tools/cellcolours.py build/gmk build/budget/cells_high.json --sheet build/look/cells_high.png

Reports: `build/budget/report_{high,low}.json`; cell lists `cells_{high,low}.json`.
"High" and "low" are the original's own `global.graphicsHigh` setting. Low drops the
overhangs over top bricks and the background blobs.

DMA costs come from the toolkit's measured table (`a7800-toolkit/docs/hardware.md`, "What
MARIA costs"); the fork's per-line limit is `DMALIMIT` 430 colour clocks. These are
**models** of the frame, not yet a frame measured on the fork; that's the scroll test
cart's job.

## Background characters

One 16 x 16 cell of the original becomes one 8 x 16 double-wide 160A character (32
bytes). One character set (one CHARBASE) holds 128 double-wide characters.

| | high detail | low detail |
|---|---|---|
| distinct cells in one level | 53-105, mean 72 | 13-54, mean 24 |
| distinct cells over all 200 levels | 638 | 74 |
| cells in at least 90% of levels | 22 | 13 |

- **Both fit one character set per level.** The set has to be composed per level at
  load: 638 cells over all levels don't fit one set. Its place is MARIA's RAM.
- **Where the variety comes from:** the background blobs and overhangs layered under
  other cells. Webs, ladders, blocks, the idol room's statue, the shop's dice signs.
- **Play adds cells:** a bomb reveals what was behind a brick, for example a blob.
  Compose new cells into free characters as they appear, or draw them without the blob
  when the set is full. Not measured yet.
- **Colours** (`cellcolours.py`, high detail): the composited cells use 3 to 15 opaque
  colours; 83% of cell appearances use more than 3.
  - Plain brick has 3, a gold-vein brick 8, a ladder 5, a ladder top 8.
  - A 160A header run gives 3 colours plus the background colour, so every cell gets
    redrawn for colour as well as for half width. It's one art pass, and palette choices
    come first.

## Objects on screen: DMA

Every 20 x 11-tile view, at every tile position, with the vertical fine offset 0 and 8
(half a zone). The count is per 16-line zone: the sprite objects in it, each zone an
object touches counting once. Sprites are what isn't on the grid: enemies, items,
treasure, push blocks, the player. Level-start rubble is left out (FINDINGS).

| objects in a zone | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8+ |
|---|---|---|---|---|---|---|---|---|---|
| share of zones (high) | 37.1% | 31.2% | 17.8% | 8.1% | 3.2% | 1.4% | 0.7% | 0.3% | 0.2% |

- **Most in one zone:** 11 (high detail), 12 (low).
- **DMA a line:** background 222 colour clocks (one 5-byte indirect header, 21 double-wide
  characters, the line's own 22.5). Each object adds a 4-byte header (8.3) plus 3 a
  graphics byte (2 bytes for an 8-pixel 160A object).
- **Zones over the 430 limit: none** of 2,428,800. The busiest is about 360. Mean 240,
  99th percentile 290.

### What it leaves the CPU

A frame of 11 playfield zones and a 16-line HUD (taken as 20 characters), at 4 colour
clocks a CPU cycle, out of 29,850.5 cycles a frame (NTSC):

| zone load | DMA (CPU cycles a frame) | CPU left a frame | a 30 Hz tick (2 frames) |
|---|---|---|---|
| mean (240) | 11,400 | 18,450 | 36,900 |
| 99th percentile (290) in every zone | 13,600 | 16,250 | 32,500 |
| the worst zone seen (370) in every zone | 17,130 | 12,720 | 25,440 |

- **The earlier guess was low:** FEASIBILITY.md assumed about 8 sprites a zone (13,700 a
  frame). The measured load is much lighter.
- **What the snapshot leaves out:** these are levels as generated. Play adds the player's
  effects: thrown items, bombs, ropes, gold from broken veins, blood, arrows.

## What a Mines level holds

Per level (mean / most seen):

| kind | mean | most |
|---|---|---|
| grid things (bricks, blocks, ladders, spikes, webs, doors, traps) | 678 | 810 |
| treasure (gold bars, gems) | 22.2 | 38 |
| items (jars, rocks, chests, crates, shop goods, key) | 12.5 | 21 |
| enemies | 8.3 | 17 |
| push blocks | 7.3 | 16 |
| bones, lamps | 1.8 | 6 |

- **Sprite objects by name** (mean a level): gold bar 7.3, push block 7.3, jar 4.7, gold
  bars 4.4, snake 4.1, big sapphire 3.9, big emerald 3.7, big ruby 2.8, rock 1.8, bat
  1.7, hanging spider 1.6, skull 1.2, bones 1.2, crate 0.7, damsel 0.5, chest 0.5,
  shopkeeper 0.5, locked chest and key 0.5, lamp 0.4, idol and tiki head 0.3, bomb bag
  0.3, caveman 0.3, giant spider 0.2, then shop goods.
- **Slots:** about 45 things a level wait somewhere (most 80+). Keep them all in CPU RAM,
  and run only those near the view, as the original does.

## RAM (first plan)

- **Console RAM** (`$1800-$27FF`, plus zero page and stack):
  - the DLL: about 16 entries x 3 bytes, two copies;
  - display lists for 12 zones, each a 5-byte background header, up to 16 objects of 4
    bytes, and the end: 71 bytes a zone, 852 a buffer, two buffers 1,704.
- **CPU bank RAM** (16K at `$4000`):
  - the logic map, 42 x 34 = 1,428 bytes;
  - about 100 object slots at 24 bytes, 2,400;
  - generator workspace.
- **MARIA bank RAM** (16K at `$4000`, written through `$C000-$FFFF`, never read back):
  - The level's character set, 16 pages x 256 bytes = 4K at `$4000`. With 16-line holey
    DMA the odd 4K blocks `$5000` and `$7000` read zero for graphics.
  - The character map, 1,428 bytes, in `$5000`: map fetches aren't graphics fetches.
    Check this in the fork.
  - The area's sprites, 4K at `$6000`: 128 8-pixel 160A frames.

## ROM: not costed yet

To cost once the art is drawn:
- the generator and its templates (about 333 x 40 bytes packed, all areas), in a load
  bank;
- the cell art to compose from;
- the sprite frames;
- the engine in the fixed bank.
