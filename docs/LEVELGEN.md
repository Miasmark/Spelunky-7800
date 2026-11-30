# Level generation on the cart: the scope (2026-11-30)

The user's direction: one of the banks for level generation, and POKEY's `RANDOM` is
there for randomness. This scopes what that bank would hold and do, from the original's
own generator run in the reference model.

**Sources:**
- `build/harness/genscope.py`: 600 levels, 40 seeds for each level 1-15.
- `build/harness/layerscope.py`: 300 levels.
- A count of where the random calls come from.
- The templates packed by a test codec.

**Caveat:** the census generates every area in `rLevel`'s size, so the Ice Caves'
numbers (`rLevel2`, 38 rows) are close but not exact.

## What the cart does now

The Python build generates one level and writes everything into the cart: the
characters (picked for that level), the char map, the logic map, the background runs,
the static sprite table, the push blocks' and enemies' start. On the cart, a level's load
must make all of that.

## What the original's generator is

1. **The path and the special rooms:** `scrLevelGen`, 250 lines, a 4 x 4 grid of rooms.
2. **The borders:** `scrInitLevel`.
3. **The rooms:** `scrRoomGen*`. An 80-character template (10 x 8 cells) is picked by the
   room's type, with 5 x 3 obstacle chunks dropped in. Each symbol becomes an object by a
   rule with a random roll (a "2" is a block half the time, a "7" spikes one time in 3, a
   "4" a push block one time in 4).
4. **The terrain's own create events:** `oBrick` and the other terrain objects pick their
   sprite variants, gold and gems, and sometimes a jewel or an item inside.
5. **The walls' decoration:** `scrSetupWalls`. The sprite comes from the neighbours above
   and below, with a random overhang tile on the cell above.
6. **The entities:** `scrEntityGen`, one section an area: enemies, traps, treasure.
   `scrTreasureGen`, `scrGenerateItem` and `scrShopItemsGen` add the treasure, items and
   shops.

On the cart, all of this works on a grid (a byte for each cell): no instances, where
the original makes 540-780 a level.

## The numbers

| | Mines | Jungle | Ice Caves | Temple |
|---|---|---|---|---|
| distinct cell looks, a level: mean / 90% / most | 72 / 84 / 105 | 101 / 120 / 132 | 80 / 100 / 118 | 91 / 110 / 125 |
| the same over all levels (still growing) | 564 | 1,219 | 861 | 905 |
| layer images those looks are made of | 87 | 116 | 93 | 91 |
| layer data (160A, empty rows left out) | 2.6K | 3.4K | 2.8K | 2.6K |
| levels over 111 character slots | 0% | 18% | 0% | 7% |
| random calls a level: mean / most | 5,200 / 6,000 | 5,200 / 6,000 | 3,200 / 4,000 | 5,600 / 6,400 |

Room templates, all areas, packed (a run-length code over each row): 9.3K against 28.6K
raw. By area:

| Mines | Jungle | Ice Caves | Temple | Olmec | Black Market | Yeti lair |
|---|---|---|---|---|---|---|
| 2.0K | 1.7K | 1.2K | 1.5K | 0.4K | 0.9K | 1.6K |

Where the random calls come from:

| source | share |
|---|---|
| `oBrick`'s create event | 28% |
| treasure | 21% |
| entities | 17% |
| room templates | 8% |
| walls | 8% |
| other terrain create events | about 12% |
| enemy create events | 0.04% |

## What follows

### Characters: built at each level's load, not fixed for an area

A cell's look is a stack of 1-4 layer images: a block variant, an overhang, a
background tile, a ladder. The combinations keep growing with every level generated
(564 looks in the Mines after 160 levels), so no fixed set of 111 covers an area. Each
look is built from fewer than 120 layers, though.

So the load **composites each look the level uses from the area's layers into the
character page** in MARIA's RAM:
- Each layer is stored once, in 2-bit pixels with colour 0 clear, and recoloured into
  the look's palette while compositing (the palette rule is the build's: stone layers
  palette 1, the rest palette 0).
- The cost is about 100 looks x 1.5 layers x 32 bytes, roughly 0.1M cycles.
- The CPU writes MARIA's RAM through $C000-$FFFF and can't read it back, so the work is
  done in the CPU's RAM.

**Slots:** 128 characters less 16 HUD digits and the blank leaves 111.
- 18% of Jungle levels and 7% of Temple levels need more, up to 126 (Jungle 132 in the
  larger census).
- **The HUD's digits on their own page** frees 16 slots (127). The HUD's DLI already sets
  `CHARBASE`.
- **A fallback for the rest:** a level still over drops the top decoration layer of its
  rarest looks until it fits.

### The random numbers: POKEY seeds, software generates

- **The seed from POKEY's `RANDOM`** ($080A; SKCTL at $080F must be set to 3, or it reads
  $FF): 4 reads for a 32-bit seed at each level. That's the original seeding from the
  clock: every game differs.
- **The level from a software generator seeded with it** (a 32-bit xorshift, about 150
  cycles a call, so about 1M cycles a level). The same seed builds the same level, so:
  - the reference model can run the original's generator with the cart's generator in
    place of GM's, and compare the cart's level cell by cell and object by object;
  - a level that shows a bug can be rebuilt from its seed;
  - seeds could be shown or entered later.
- `rand(a, b)` stays `a + (s (b - a + 1)) >> 16` with a 16-bit draw, as the enemies'.
  The reference model's `random()` returns s / 65536, so `floor` agrees exactly. Ranges
  go up to 1,200 (`oBrick`'s item roll), so the multiply is 16 x 16.
- `rand(1, n) == 1` is a compare, as `en_chance` does: most of the rolls are this kind.
- **The call order must be the original's.** The terrain's create events, treasure and
  entities, which the cart needs anyway, make nearly all the calls. The enemy create
  events make 0.04%, and each must still be mirrored.

### The banks

The load runs between levels: the area's bank and the generation bank take turns
through fixed-bank wrappers. That's safe because the transition screen draws nothing
from the window (blank, or from the fixed half and MARIA's RAM).

| bank | holds |
|---|---|
| generation (one of 2-6) | the shared driver: path and special rooms, borders, walls driver, entity driver, treasure, items, shops, the compositor, the frame tables' builder (runs, static sprites, logic map, char map), the random numbers; roughly 6-7K |
| each area's bank | its room templates (packed), its rules (room symbols, entities, wall sprites, terrain create events), its layers; roughly 6-7.5K, beside the area's enemies and objects |

- **The Jungle is the tight one:** its objects (about 9.8K raw estimate) plus its
  generation part (about 7.5K) don't fit one bank. Its layers or the Black Market's rooms
  go to the generation bank, which has room to spare.
- Specials (the Black Market, the Yeti lair, the alien craft, Olmec) ride with their
  area, or in the spare bank.

### The CPU's RAM during a load

`$6000-$7FFF` (8K, free) holds the load's work:
- the cell grid, a byte a cell (2,310 at most);
- the looks' table and its hash (about 1.3K);
- the objects not on the grid (about 1K).

The outputs go where the game reads them now:
- the logic map ($4000), the slots ($4B00);
- the level's tables ($5000): runs, static sprites, row pointers;
- the characters and the char map, in MARIA's RAM.

A few bytes carry over between levels: the specials' flags (`madeBlackMarket`,
`madeMoai`, the dark level, and so on).

### Time

About 2M cycles with DMA off:
- random numbers, about 1M;
- the grid's rules and entities, about 0.8M;
- the tables and the compositing, about 0.3M.

That's **about 1-1.5 seconds** behind the transition screen, which the original has
anyway.

## How it would be checked

1. The reference model, with the cart's random generator in place of GM's, runs the
   original's generator for a seed.
2. The cart generates the same seed.
3. A harness compares the cell grid, the objects, the logic map and the characters.

That is the method that matched the player and the enemies.

## Open questions and risks

- **Float positions:** places where the generator uses `random()` as a float, not
  through `rand()`, need a fixed-point rule both sides share.
- **Mirroring every random call:** the enemies' and items' create events must each be
  mirrored for the stream to stay in step. They're cheap, but the list must be complete.
- **The slots:** the 111 limit and its fallback need a census per area once the
  compositor exists.
- **Shared code:** items and shops are shared by every area. The open question from the
  sprite plan (fixed bank or a copy per area) comes back for their play code, though not
  for their generation.

## A first step

Mines only:
1. The software random generator, in the cart and the reference model.
2. The path and the Mines rooms and terrain on the grid.
3. The compositor.
4. The frame tables.

Checked level by level against the reference model. Enemies and treasure come after, and
the other areas later.

## Progress

### 1. The random numbers, the borders, the path (2026-11-30)

- **The random numbers:** `gmrun.CartRng` (Python) and `rng_step`/`rnd_n` (`src/gen.asm`)
  are the same 32-bit xorshift (13, 17, 5). A call is the top 16 bits s, and
  `rand(a, b)` = a + (s n) >> 16, with a short multiply for n < 256.
  `levelgen.generate(..., cart_seed=)` runs the original's generator on it.
- **The reference:** `tools/gentwin.py` snapshots the original's generator at its stages:
  `scrInitLevel` begins, the borders made, the path, the rooms, the entities, the walls,
  the end. Each snapshot holds the random numbers so far (calls, state), the path, every
  object on the grid (kind, sprite, invincible), the solids in creation order, and the
  objects off the grid.
- **The check:** `tools/gencmp.py` builds a test cart for a level and seed:
  - `src/gentest.asm` in the fixed bank, the generator in bank 5;
  - it runs windowless on the fork until `GDONE`, and reads the CPU's bank RAM;
  - it compares each stage's random numbers, then the path, the grid and the solids' order.
- **The generator so far** (`src/gen.asm`, bank 5, 1,412 bytes):
  - `scrInitLevel`'s side walls: each border brick's create event rolls, then its sprite
    goes back to `sBrick` and it becomes invincible;
  - `scrLevelGen` for the Mines: the path, the snake pit, the shop's roll and its room.
- **Checked:** 20 seeds on each of levels 1-4, all 80 matching. That covers the random
  numbers at every stage (300 calls after the borders, 316 after the path for the first
  seed), the path with its snake pits and shops, all 150 border cells, and the solids'
  order.

**Findings:**
- **The borders reach column 42:** `scrInitLevel` loops columns 0-42, so rows 0 and 33 get
  a brick at x = 672, outside the 42-cell room. They are instances like any other
  (`with oBrick` visits them later and draws random numbers for them), so the generator's
  grid is 43 wide.
- **GML's dangling else binds to the nearest `if`**, as C's does. The path's
  `if (roomX > 0) if (...) roomX -= 1; else if ...` falls through to the right only when
  the room to the left is taken, as the translation shows.
- **`(ptr),Y` needs a zero-page pointer:** the first build kept `GPTR` in bank RAM, and the
  assembler quietly used its low byte, so every brick went somewhere else. The generator
  now borrows the game's `PTR` and `PTR2` ($55, $57), scratch while a level loads; the
  frame builder doesn't run then.
- **The CPU's bank RAM starts as $FF on the fork,** so "done" is a marker ($A5; a `BRK`, a
  part not ported yet, sets $EE), not any non-zero byte.
- **A false rules warning:** the harness's Lua read of `GDONE` ($7EFF) while the CPU
  fetches its wait loop trips the fork's "instruction fetched from cart RAM" check
  (SYNC is up during the read). It is the same false alarm the bankset notes describe,
  and `gencmp.py` leaves that one address out of its warnings.

### 2. The rooms, the entities, the walls: a whole Mines level (2026-11-30)

The generator now makes a whole Mines level as the original does, and `gencmp.py`
compares seven stages:
- the random numbers at each stage (calls, state);
- the room path;
- the grid: kind, sprite (bricks' seven, the signs' seven), invincible, shop wall;
- every thing (not terrain) in creation order;
- the solids in creation order;
- the walls' overhang tiles and the 20 background extras.

**What it does** (`src/gen.asm`, bank 5, 14,159 bytes with the raw templates):
- **The rooms** (`scrRoomGen`): each room's type picks a template from tables that
  `tools/roomdata.py` extracts from the GML: 68 templates, the case tables with their
  `rand(1,2)` pairs, the shops' and the snake pit's. Then the 5 x 3 obstacles, and the
  31 symbols. That covers:
  - the terrain and its create events: `oBrick`'s sprite, gold, jewels and its
    1-in-1,200 underground item; `oKaliHead`'s and `oDice`'s rolls;
  - ladders, the entrance and exit, the altars and Kali's altar, chests, the idol, the
    tiki head;
  - the shops (walls, keeper, sign, lamps, dice, damsel) with `scrShopItemsGen` (each
    shop type's loop, its "not if one exists" checks) and `scrGenerateItem`'s high-end
    and underground sets;
  - then the dark level's and the Udjat eye's rolls.
- **The entities** (`scrEntityGen`):
  - every solid's treasure (`scrTreasureGen`: rock, jar, alcove, tunnel, normal) and its
    enemies below and above;
  - the Udjat eye's locked chest by the exit and the key in a treasure;
  - the arrow traps (the block's destroy event leaves rubble);
  - the dark level's flare crate.
- **The walls** (`scrSetupWalls`): every brick's sprite from its neighbours and the
  overhang's roll, then the blocks on bricks that become push blocks. After that, the 20
  background extras, and the treasure in invincible solids removed.
- **Geometry:**
  - every point test is on the grid or against the things' boxes, which the build makes
    from the sprites' boxes less their origins;
  - the cells a thing's box reaches carry its classes (treasure, chest, enemy) in GFLG
    bits 2-4, so most tests never scan the things;
  - the overhang tiles are GFLG bits 5-6;
  - the solids list holds cells (x, y; $FF x when destroyed).

**Checked:**
- 20 seeds on each of levels 1-4 through every stage, the whole level matching;
- the rooms on 150 more seeds (100 on level 4, 50 on level 3), which held every shop
  type, 41 Kali altars, 52 idols and tiki heads, the dice and kissing shops, and every
  item;
- with `--dark` (noDarkLevel false), dark levels too.

**What the comparisons found:**
- **`noDarkLevel` is an input:** the transition sets it from the last level's time. A
  speed run of 20 seconds or less gets no dark level, where 20 is tested against the
  seconds left after taking whole minutes away. `scrClearGlobals` leaves it true at a
  game's start, so no first level is dark. The generator takes it like the level number.
- **`if (distance_to_object(oGiantSpider < 100))`** tests the distance itself, not
  "under 100". The comparison gives 0, the distance to object 0 (there is none) is
  1,000,000, which is true. So the webs in alcoves are always 1 in 5 and in tunnels 1 in
  10, never the 1 in 60 the code seems to mean. I first read it as the 1 in 60, and the
  trace of every call's range found it.
- **A destroyed block leaves rubble even at a level's start:** `oBlock`'s destroy event
  ignores `cleanSolids` and makes three rubble pieces with four `rand(0,8)` each, for
  the arrow traps and for the push blocks `scrSetupWalls` makes. The pieces are kept as
  things for the comparison; the game will ignore them.
- **The giant spider's create event spins two webs below it.**
- **The sacrificial altar's type is "Altar"** (no treasure on it); the idol's altar
  keeps "None" and gets treasure.
- **`oSign` is a solid,** so a shop's sign counts for "no solid here" and in the
  creation order.
- **Debugging by trace:** `rnd_n` writes each call's range to `GTRACE` ($7FF0) and the
  harness's Lua logs those writes. A trace of the reference's `random()` ranges then
  gives the first call where the two differ, with the object that made it. That found
  the web odds and the rubble at once.
- **`tools/farbranch.py`** turns the branches the assembler finds out of range into an
  inverted branch over a `JMP` (24 in the generator so far).

**The cost:** 4.1-4.7 seconds a level with DMA off (246-281 frames on three seeds),
against the scope's 1-1.5. About half is the random numbers: the xorshift's bit shifts
and the multiply cost about 500 cycles a call. The fixes:
- `rand(1,N) == 1`, most of the rolls, as a table compare (s < ceil(65536/N));
- a full-period xorshift triple whose shifts are near multiples of 8 (both sides change
  together);
- the treasure clean-up's scan of the solids.

The bank's 14K is mostly the raw templates (6K): they go packed into the area's bank.

**The load runs on bare CPU time (the user's rule, 2026-11-30):** MARIA should have
nothing meaningful to do while a level loads, so the loading frames are as close to
pure CPU cycles as can be:
- DMA off (`CTRL` = $60): a blank screen in the background colour;
- no display lists, so no DLIs and no NMI work.
Something to look at during the load (a progress mark, the transition's text) only if
the load gets long, and then as little as can be. The test cart already runs that way,
so the times above are pure CPU time.

### 3. Faster: 4.1-4.7 s down to about 1.5 s (2026-11-30)

DMA off, three seeds on level 3, every call's range still matching:

| change | total |
|---|---|
| as built | 4.1-4.7 s |
| xorshift32 (8, 9, 23), `rand(1,N) == 1` from a table of ceil(65536 / N) | 2.8-3.1 s |
| the tiles' handler by a table of symbols; the clean-up's one-cell boxes | 2.53 s |
| the entities' tests read the solid's neighbourhood (one pointer two rows up, Y offsets); `oBrick`'s rolls as compares | 1.65 s |
| the walls the same way; the overhang's roll a compare | 1.46-1.55 s |

- **The random numbers:** (8, 9, 23) is one of 10 full-period xorshift32 triples
  whose shifts are near multiples of 8, found by checking the transform's order over
  GF(2) (`build/harness/xorsearch.py`). It costs about 100 cycles a call, against about
  250 for (13, 17, 5); `gmrun.CartRng` changed with it.
- **Rolls without a multiply:**
  - `rand(1,N) == 1` is s < ceil(65536 / N), from a 256-entry table;
  - `rand(1,N) < k` is s < ceil((k - 1) 65536 / N), as constants: `oBrick`'s gold under
    20 (s < 12452) and under 30 (19006), its 1-in-1,200 item (s < 55), the overhang's
    `rand(1,3) < 3` (43691).
- **The stages' times** come from `gstage` writing to `GMARK` ($7FF1), which the
  harness's Lua timestamps. One write tap covers both trace bytes: a second tap on the
  next address broke the run.
- Where it stands (level 3, seed 0x12345678):

  | stage | cycles |
  |---|---|
  | the borders | 143K |
  | the path | 16K |
  | the rooms | 934K |
  | the entities | 1,187K |
  | the walls | about 400K |
  | the extras and the clean-up | 56K |

**More the comparisons found:**
- **The stage marks can't see a wrong range:** the generator's state depends only on
  how many calls were made. A missing `oScarab` create-event roll (`rand(10,30)`) was
  hidden by an extra call elsewhere, with every state matching. `gencmp.py` now
  compares the whole trace of every call's range (`calls: all N ranges the same`).
  `gentwin.run` records the reference's trace, with the object that made each call.
- **A replaced solid starts with clear flags:** a push block or arrow trap made in
  place of a shop-wall block is a new instance, not a shop wall. The first version kept
  the block's flags (`gput_new` clears them).
- **Rubble only as rolls:** dark levels filled the things list (85) with rubble. The
  cart now makes only rubble's rolls, the comparison leaves rubble out, and the list
  holds 160 (the solids' list, 800 at most, gave the room).
- **The battery's own test was wrong:** "overhangs: 0 cells differ" contains "differ",
  so every seed was counted bad. It reads the counts now.

### Next

1. **Speed:** about 1.5 s now. More is there if wanted: `sol_get`'s 16-bit address per
   solid, the rooms' template copy, a per-cell creation index for the clean-up.
2. **Room:** the templates packed and moved to the Mines' bank.
3. **Into the game:** the generator's grid and things become the game's tables (logic
   map, push blocks, enemies' slots, static sprites, background runs) and the
   characters, composited from the area's layers.
