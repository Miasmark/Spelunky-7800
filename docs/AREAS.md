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
