# Spelunky's areas (scoped 2026-11-30)

How many areas the original has, what each one holds, and roughly how much code each
would need: the plan for the cart's area banks (GAME.md, "Banks").

Sources: `scrInitLevel` and `scrLevelGen` (which area a level is in, the special
levels), `oTransition` (the lake), the rooms in the dump, and a census of the
original's own generator (`build/harness/areascope.py`: 40 seeds for each level, 640
levels, none failed; the numbers below are the share of levels an object appears in).

## The areas

| levels | area (`levelType`) | room (cells) | border |
|---|---|---|---|
| 1-4 | the Mines (0) | `rLevel`, 42 x 34 | brick |
| 5-8 | the Jungle (1) | `rLevel`, 42 x 34; the lake `rLevel3`, 42 x 42 | lush |
| 9-12 | the Ice Caves (2) | `rLevel2`, 42 x 38 | dark (no floor: a fall) |
| 13-15 | the Temple (3) | `rLevel`, 42 x 34 | temple |
| 16 | Olmec's level (4) | `rOlmec`, 42 x 55, built in the room | temple |

So **four generated areas and a boss level**. Other rooms are not levels: the tutorial
(`rTutorial`, 42 x 19), the ending (`rEnd`, `rEnd2`, `rEnd3`), the title and its
challenge rooms (`rSun`, `rMoon`, `rStars`), the transitions between areas, the level
editor.

### Special levels (variants inside an area)

| variant | area | how it comes about |
|---|---|---|
| snake pit | Mines | 1 in 8, where three rooms off the path stack up (`probSnakePit`) |
| lake | Jungle | 1 in 10 a Jungle level (`probLake`, chosen in the transition) |
| Black Market | Jungle | the next Jungle level, once the player has found the entrance hidden in a block (`oXMarket`); the Udjat eye (from the Mines' locked chest) blinks faster near it |
| alien craft | Ice Caves | `probAlien`; the Alien Boss and its aliens |
| Yeti lair | Ice Caves | 1 in 6 if no alien craft (`probYetiLair`); the Yeti King |
| the Moai | Ice Caves | once, by level 12 at the latest |
| sacrifice pit | Temple | 1 in 8 (`probSacPit`) |
| City of Gold | Temple | the Sceptre (the tomb lord drops it) fits the gold door (`oGoldDoor`); past it, `oXGold` |
| dark level | any but the Ice Caves, from level 2 | 1 in 12 an area (`probDarkLevel`) |

The census saw only the snake pit and the sacrifice pit: the others depend on play
before the level (an item held, an earlier level's roll), which a single generated
level doesn't have.

## What each area holds

**In every area** (the shared set): the shopkeeper, the damsel, the Kali altar and
head, signs, bones and fake bones (a skeleton), jars, rocks, skulls, crates, chests,
the gold idol, lamps, treasure (gold, gems), and the items (bombs, ropes, the
equipment, the weapons). The time-out ghost (`oGhost`) is drawn, not an enemy.

**New in each area:**

| area | enemies | traps and terrain | other |
|---|---|---|---|
| Mines | snake 97%, bat 85%, hanging spider 79%, caveman 26%, giant spider 20% (and the spider) | arrow traps 79% / 65%, push blocks, spikes 77%, webs 93%, the idol altar 34%, ladders | key and locked chest 46%, the giant tiki head 34% |
| Jungle | frog 88%, fire frog 63%, man trap 78%, monkey 68%, piranha 68%, zombie 10%, vampire 6%, dead fish 5%, Jaws (the lake) | spear traps 97%, trap blocks 35%, trees, vines, water 97%, graves 10% | the Black Market's entrance 45%, the crystal skull |
| Ice Caves | yeti 100%, UFO 94%; alien, Alien Boss, Yeti King (specials) | ice, thin ice 66%, springs 89%, the Moai 51%, the open floor | frozen caveman 65%, the crown 51% |
| Temple | caveman 99%, hawkman 98%, tomb lord 39%, scarab | smash traps 95%, ceiling traps 26%, arrow and spear traps, lava 81%, magma and magma man, doors | the gold door 33% |
| Olmec | Olmec (a moving solid, not an `oEnemy`) | lava, the temple | the worshipping cavemen and hawkmen |

28 objects are enemies (`oEnemy`); the generator places 18. The other 10 are made in
play or by special rooms: the spider (from the hanging spider, jars, the Kali head),
the giant spider, the skeleton (fake bones), the magma man, the scarab, Jaws, the
alien, the Alien Boss, the Yeti King, the Stars room's shopkeeper.

The most enemies in one level over the census: Mines 17, Jungle 27, Ice Caves 18,
Temple 19.

## Code, roughly

GML lines of each area's own objects (draw events left out) at the rate the Mines'
first four came out (377 lines, 1,707 bytes: about 4.5 bytes a line). A rough guide,
not a budget: some objects are mostly sound and effects that a cut-down port drops,
and some have state the port will need RAM tables for.

| part | objects | GML lines | about |
|---|---|---|---|
| Mines | 18 | 1,425 | 6.3K |
| Jungle | 17 | 2,210 | 9.8K |
| Ice Caves | 13 | 1,215 | 5.4K |
| Temple | 11 | 1,202 | 5.3K |
| Olmec | 6 | 339 | 1.5K |
| shared NPCs and altars (shopkeeper, damsel, Kali, skeleton, ghost) | 8 | 1,414 | 6.3K |
| items (`oItem`) | 52 | 1,942 | 8.5K |
| treasure | 11 | 122 | 0.5K |

Each area fits a 16K bank on its own, with room for its tables. Banks 2-6 are free: one
each for the Jungle, the Ice Caves and the Temple, with Olmec beside the Temple, leaves
two banks. The shared parts (items, the shopkeeper, Kali) are about 15K together: too
much for the fixed bank. They need a decision of their own: a shared bank switched in
during the step (wrappers in the fixed bank), or a copy in each area's bank.

**The area bank's MARIA half is free in play:** the area's bank is in all through a level,
so its MARIA half ($8000-$BFFF in the window) could hold that area's own sprites (16K
each: the Jungle's frogs and monkeys need not sit in the fixed half beside the Mines'
snakes). The build's check that MARIA's window is the same in every bank would then
become: the same in every bank that can be in while a level is shown.

## Sprites by area (the user's direction, 2026-11-30)

**Area sprites move out of the fixed half, into the area bank's MARIA half; and packed
sprite data can sit in the CPU's ROM banks and be unpacked into MARIA's RAM at the level
transition.**

### What MARIA can reach during a level

| where | blocks (16 lines, 256 two-byte columns, 4K) | holds |
|---|---|---|
| the fixed bank's half | $C0, $E0 (holes $B0, $D0, $F0) | the player, the HUD, what every level shows |
| the area bank's half | $80, $A0 (holes $90, $B0) | the area's enemies, traps, terrain objects |
| MARIA's RAM | $4000 (characters), $6000 | the characters; the char map; sprites unpacked at the transition |

- **DMA holes exist only at $8000-$FFFF** (the fork's `is_holey`: A15 and A12 set, so
  $9000, $B000, $D000, $F000; the Software Guide's rule as the fork has it). MARIA's
  RAM has none. A sprite straddling two zones reads up to 15 pages above and below its
  block, so a sprite block in RAM needs those pages zero in the columns it uses, and so
  does block $80, whose lower neighbour is MARIA's RAM at $7100-$7FFF.
- **A RAM sprite block at $6000** therefore wants $5000-$5FFF and $7000-$7FFF zero in its
  columns. The char map (42 bytes a row) can live in the other columns: rows in columns
  214-255 of pages $50-$7F give 48 rows, enough for every area but Olmec (55; Olmec needs
  few sprites, so its map takes more columns). The RAM block then has 214 columns, about
  3.4K.
- **Sprite room in one level:** about 8K fixed, 8K area, 3.4K RAM.

### What the areas would ask for (raw)

The sprites each area's objects use (default sprites and every `sprite_index`, halved to
160A, mirrored where the original flips with `image_xscale`;
`build/harness/sprscope.py`). Raw: the original's full animations, and the scan picks
up some sprites other objects set (the tunnel man, the damsel as a player).

| set | sprites | raw |
|---|---|---|
| shared (the player, items, shopkeeper, damsel, Kali, ghost) | 123 | 18.9K |
| Mines | 67 | 11.3K |
| Jungle | 104 | 20.7K (the man trap's five "eating" animations: 9K) |
| Ice Caves | 54 | 12.3K |
| Temple | 74 | 13.1K |
| Olmec | 19 | 2.9K |

So the full animations don't fit in a level's ~19K: frames get cut (variants shared,
fewer frames a cycle), as in any cut-down port. ROM is not the limit; what MARIA can
reach at once is.

### How the copy helps

- **Store once, show anywhere:** shared sprites that only some levels need (a shop's
  contents, the damsel, Kali, the special levels' bosses) can be kept packed in a CPU
  bank and unpacked into the RAM block at the transition, instead of a copy in every
  area's MARIA half.
- **Mirror while copying:** the unpacker can write a facing's mirror image, so ROM keeps
  one facing of a sprite the original flips.
- **Only what the level has:** the generator knows the level's contents before it is
  shown, so the transition fills the RAM block with exactly those sprites.
- The transition screen is the natural time for it; speed hardly matters there.

### The build's part

Each frame gets a home (fixed, area, or RAM-packed), and the build places it, writes
the RAM set's packed data into a CPU bank, and keeps the zero columns the straddles
read. The check that MARIA's window is the same in every bank becomes: the same in
every bank that can be in while a level is shown (only the area's).

### 8-line zones? (the user's suggestion, 2026-11-30: if the padding is too much)

- **The zero padding is per sprite column, and nearly the same ratio either way:** a
  straddle reads up to h - 1 pages beyond an h-line block on each side. Stacked blocks
  share it (block, zeros, block: half the pages), so in MARIA's RAM a 16-line layout
  gets one sprite block ($60, its zeros at $50 and $70 sharing their other columns with
  the char map), about 3.4-4K. With 8-line zones the characters still take $40-$4F (each
  cell row read twice, a CHARBASE apiece), and 8-page bands fit at $58, $68 and $78 with
  7-page gaps: about 6K. A gain of about 2K.
- **The cost:** 25 playfield zones instead of 13, with the char row headers in both
  halves of every cell row and a 16-line sprite part touching 2-3 zones instead of 1-2.
  The lists would roughly double, from 2 x 1,456 bytes to about 2 x 2,900, and console
  RAM can't hold that: the DLLs, both sets and the variables already fill $1800-$1FFF
  and $2200-$27FF (the lists must stay in console RAM on BankSet). It would mean one set
  of lists, rebuilt in a DLI or the blank, plus the builder's extra headers on every
  frame (its median is about 11K cycles a frame now).
- So 16-line zones stay; 8-line zones are the fallback if the RAM sprite set outgrows
  its block. Fewer frames, and the area half used fully, come first.

## What the Mines still need (2026-12-02)

After the player, whip, bombs, ropes, spikes, arrow traps, snakes, bats and spiders.
CPU bytes are estimates: the ported enemies came to about 4-8 bytes of 6502 per line of
the original's GML. MARIA columns are every frame of every sprite the objects' code
sets, at the cart's scale, with a mirrored copy where the original has one facing
(`build/harness/artneed.py`; frame 0 of the items, chests, crates and rocks is already
placed).

| thing | GML lines | CPU (est.) | MARIA columns |
|---|---|---|---|
| **the basic game's step 5** | | | |
| caveman | 301 | 1.5-2K | 80 |
| giant spider (hanging, then loose) | 281 | 1.3-1.8K | 214 |
| scarab (built 2026-12-02: 2.2K in bank 4, its speeds in 8.16) | 95 | 0.5K | 6 |
| rocks, jars, skulls, bones; carrying and throwing | 225+ | 2-3K | 24 |
| crates, chests, the locked chest and key | 76 | 0.5-1K | 18 |
| gold chunks and nuggets (bricks, chests) | 94 | 0.5K | 2 |
| *step 5 in all* | | *6.5-9K* | *344* |
| **later** | | | |
| the damsel | 443 | 2.5-3.5K | 224 |
| the shopkeeper and the shops | 678+ | 4-5K | 138 |
| the idol trap and its boulder | 160 | 0.8-1K | 74 |
| the ghost (the time limit) | 96 | 0.5K | 216 |
| the items and their effects (26 kinds) | | 3-5K | 94 |
| lamps (dark levels); blood, rubble, flames | | 1K | 27 |
| Kali's altar | | 1-2K | |
| *later in all* | | *13-18K* | *773* |

**The room after the scarab** (build of 2026-12-02, late): the Mines' bank 1, 13,265 of
16,384 (3.1K free); bank 4, 3,898 of its 12K from $9000 (8.4K free); the fixed bank's
code to $FF06 (122 bytes before $FF80); the RAM sprite block 196 of 214 columns.

**The room** (build of 2026-12-02, before the caveman): the Mines' bank 9,095 of 16,384 (7.3K free); the
shell's bank 2, 871 (15.5K free); bank 3 free in the game (it holds the preloaded
level's state only in test carts); bank 4 free; the builder's bank 6, 7,105 (9.3K
free); the fixed bank about 520. MARIA: 58 columns in the fixed half, 512 in an area
bank's half, about 214 in a RAM block at $6000 if the character map moves.

- **CPU:** step 5 alone nearly fills the Mines' bank, and everything after it doesn't
  fit in one bank. The Mines' play code will spill into a second bank (4), called
  mid-frame through fixed-bank wrappers. Every bank in during play then needs the
  same MARIA bytes as the Mines' bank: per-bank copies of the Mines' sprite blocks in
  banks 1, 4 and 6. With those copies, cell_fix can stay in bank 6 (its data is the
  Mines' own) and the 3.3K stays free in bank 1.
- **MARIA:** about 1,100 columns asked for against about 780 to be had. Step 5's 344
  fits. Later, the three big ones (the ghost, the damsel, the giant spider: over 200
  each) need fewer frames.

## The area's sprites in MARIA's RAM (2026-12-02, built)

The user's choice among four ways to find sprite room (FINDINGS "cell_fix's bank 6
visit, measured"): no bank holds MARIA bytes, so every mid-frame switch stays harmless.

| MARIA's RAM | holds |
|---|---|
| $4000-$4FFF | the level's characters (the builder) |
| $5000-$5FFF | zero, but the map's rows 0-15 in columns 214-255 |
| $6000-$6FFF | the area's sprite block, columns 0-213; the map's rows 16-31 in 214-255 |
| $7000-$7FFF | zero, but the map's rows 32-33 (up to 47) in columns 214-255 |

- **The map:** row r at $50D6 + 256 r (the CPU writes $D0D6 + 256 r): 42 bytes that end
  at a page's last byte, so a header's address never crosses a page (`ROWLO`/`ROWHI`,
  the builder's `MAPW` stepping a page a row, `lb_cellfix`). 48 rows fit; Olmec's 55
  will need its map to take more columns.
- **The sprite block:** `area.Sprites` places the area's own frames there (`RAM_OBJS`:
  the Mines' enemies; `RAM_NAMES`: the arrows) at page $60, the rest in the fixed half
  as before. Its image (4K, `Sprites.ram`) is in bank 4's CPU half; the shell's clear
  (every load, MARIA idle) zeroes $5000-$5FFF and $7000-$7FFF and copies it to $6000,
  before the builder writes the map. A sprite straddling two zones reads up to 15
  pages above and below its block, which is why those pages stay zero in columns
  0-213.
- **A preloaded level** (`--fixed`) copies its map to the CPU's $6000 first and then a
  row at a time to MARIA's (the shell), before the generator's state fills $6000 again.
- **Room after the move:** fixed half $C0 256 of 256, $E0 176 of 256 (80 free); the RAM
  block 22 of 214 (192 free).

## The room, measured and projected (2026-12-02, after moving treasure)

`build/harness/bankuse.py` (each CPU bank to its last byte that isn't the $FF fill;
the fixed bank from the build report, $FF80 on reserved):

| bank | holds | used | free |
|---|---|---|---|
| 0 | reset data (tables copied to RAM) | 10,984 | 5,400 |
| 1 | the Mines | 13,509 | 2,875 |
| 2 | the shell, things (treasure) | 2,775 | 13,609 |
| 3 | (test carts: the preloaded level) | 0 | 16,384 |
| 4 | the RAM sprite image (4K), the Mines' second | 8,113 | 8,271 |
| 5 | the generator (Mines templates raw, 6K) | 14,985 | 1,399 |
| 6 | the builder | 7,085 | 9,299 |
| 7 | fixed | to $FD14 | 619 |
| | | | **about 57,850 (56.5K)** |

**What step 5 has cost so far:** about 12.6K of code (hazards 2.3K, caveman 3.2K, webs
and giant spider 2.3K, scarab 2.5K, moving treasure 1.7K net) and the 4K sprite image,
against estimates of 4.5 bytes a GML line. The real rate has been 8-14 bytes a line
(the scarab 26: its double-precision speeds), about twice the estimate.

**What is left, at the measured rate** (GML lines from the table above, about 10 bytes a
line; the generators and art from LEVELGEN.md):

| part | about |
|---|---|
| the Mines' step 5 (rocks, jars, skulls, carrying; crates, chests, key) | 3-4K |
| shared: shopkeeper and shops, damsel, Kali, skeleton, ghost | 14K |
| the items (52 objects) | 15-20K |
| the Jungle / the Ice Caves / the Temple / Olmec (objects) | 22K / 12K / 12K / 3.5K |
| their generation (rules and packed templates; specials) | about 20K (packing the Mines' templates gives back 4K) |
| their builder data and RAM sprite images | 12-15K |
| sound (a POKEY driver and effects), transitions, the ending | 3-5K |
| **in all** | **about 120-130K against 56K** |

**MARIA is the harder limit:** the RAM sprite block has 18 of 214 columns left, and the
Mines' later parts alone ask for about 770 (AREAS "What the Mines still need"). MARIA's
ROM in banks 0-6 (about 112K) is unused since the area sprites moved to her RAM; using
it means identical MARIA copies in every bank switched in mid-frame (1, 2, 4, 6).

## Packing the CPU side (2026-12-02, measured)

The user's point: unpacking is already in the plan (sprites into MARIA's RAM), so the
CPU's data can be packed too. Only data: code can't run from cart RAM (the BankSet rule),
and console RAM is the lists'. `build/harness/packscope.py` on the game build (zlib as
the best a large unpacker reaches; "lz" a simple LZ4-like stream, about 150 bytes of
6502):

| block | raw | zlib | lz |
|---|---|---|---|
| bank 0: the preloaded level (test carts only) | 7,168 | 1,860 | 2,813 |
| bank 0: the RAM tables | 3,816 | 1,533 | 1,961 |
| bank 4: the RAM sprite image | 4,096 | 1,385 | 1,960 |
| bank 5: the generator (its 6K templates packed: 2.0K, LEVELGEN.md) | 14,985 | 6,404 | 8,969 |
| bank 6: the builder | 7,085 | 4,035 | 5,151 |
| (code, for comparison: bank 1) | 13,509 | 8,099 | 11,513 |

- **The preloaded level is dead weight in the game:** the generator makes every level;
  only the comparison carts start in the original's. Packed into a test-only bank, or
  dropped from the game build: 7K back in bank 0.
- **What packing gives back now:** about 15K (the preloaded level 7K, the templates 4K,
  the sprite image 2K, the RAM tables 2K), and about half of every later area's data
  (templates, layers, sprite images: a third or more of an area's cost).
- **The double-precision rule is dropped** (the user, 2026-12-02: overkill at this
  resolution): 8.8 and the cheap tables; rare one-pixel differences from the original's
  rounding noise are accepted and noted.
- **Triangulum's packing, compared** (its FINDINGS "3a", "The title's pictures packed",
  "13. Mask-per-cell", "Bank 2's text as tokens"): the same principle (data only,
  unpacked by a small fixed-bank routine while nothing is shown), with a format fitted
  to each kind of data: zero runs (`rle_pack` / `su_run`, about 40 bytes of 6502) for
  pictures, rectangles of masked cells for the ship's patch lists, word tokens for text.
  Its zero-run format on this cart's data:

  | block | raw | zero runs | lz | zlib |
  |---|---|---|---|---|
  | the preloaded level | 7,168 | 3,292 | 2,813 | 1,860 |
  | the RAM tables | 3,816 | 2,543 | 1,961 | 1,533 |
  | the sprite image | 4,096 | 2,058 | 1,960 | 1,385 |

  Zero runs come within 100 bytes of the LZ on the sprite image, the kind of data later
  areas add most of; the LZ is clearly ahead only on the tables, several of which
  (squares, RINV, NOISE) the reset could work out instead of storing.

