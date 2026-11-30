# Spelunky on the Atari 7800: feasibility (2026-11-29)

A first look at porting Spelunky Classic (v1.1, Derek Yu / Mossmouth, 2009) to the 7800 from
its released Game Maker 8 source. Facts read from the source are marked **(source)**;
7800 numbers from the toolkit's measured table or the MAME fork are **(measured)** or
**(fork)**; everything else is an estimate and says so.

## Verdict

Feasible as a cut-down port. Nothing in the game's core needs anything MARIA lacks:
- The level is a 42 x 34 grid of 16-pixel tiles, which suits character mode.
- The view is 20 tiles across, exactly 160A's width at 8 pixels a tile.
- The logic runs at 30 frames a second, a two-frame tick on the 7800.
- The original already stops everything outside the view plus a margin.

What has to give: colour (3 colours a palette, one palette per background row run), the
view's height (11 rows against 15), lighting (dark levels), and some content.
The CPU budget is the open risk. It is estimated below, not measured.

## The licence

`COPYING.txt` (Spelunky User License v1.1b), kept here unchanged as clause (1) requires. It
covers "the Game, its program, and all related files", the sprites included. Conditions:
- **(1)** Keep the licence and the copyright notices intact.
- **(2)** Don't sell it. The cart can be shared but not sold, not even at cost: ROM images
  only, or a cart given away.
- **(3)** Show "Copyright (c) 2008, 2009 Derek Yu and Mossmouth, LLC" at the start of the
  game and in its documentation. Put it on the title screen.
- **(4)** Make it plain that it's a mod, not the official game, in the title and the README.

The music and sound effects are not in the source zip; they ship with the game's data
files. Under the "converted music only" rule the repo would carry only POKEY
arrangements.

## What the source is

`spelunky.gmk`, Game Maker 8 (format 800); `tools/gmk_dump.py` reads it into
`build/gmk/` **(source)**:
- **Code:** 139 scripts (428,769 characters of GML) and 453 objects (576,988 characters of
  event code).
- **Art:** 804 sprites (2,299 frames) and 29 backgrounds.
- **Rooms:** 30, mostly menus, cutscenes and transitions. Levels are generated.
- **Sounds:** none inside.

The project defines no constants. Biggest scripts: `characterStepEvent` (player, 26.7K characters),
`scrUseItem` 23.8K, the area generators `scrRoomGen`/`2`/`3`/`4` (21-24K each),
`scrEntityGen` 21.3K, `scrRoomGenYeti` 19.8K, `scrRoomGenMarket` 16.7K, `scrSetupWalls` 14.7K.

### Shape of a level (source)

- **Room `rLevel`:** 672 x 544 pixels at room speed **30**. One view, 320 x 240, drawn
  scaled to 640 x 480, with follow borders of 128 x 96.
- **Grid:** 16-pixel tiles, so 42 x 34 tiles. That's a 4 x 4 grid of 10 x 8-tile rooms
  (40 x 32) plus a one-tile border.
- **`scrLevelGen`:** a random walk from a top room to a bottom room marks each room's path
  type (0 side, 1 through, 2 drop out of the bottom, 3 drop in from the top). Special room
  types mark the snake pit, the sacrifice pit, the lake, the Black Market and the City of
  Gold.
- **`scrRoomGen*`, one per area** (`scrRoomGen` mines, `2` jungle, `3` ice caves, `4`
  temple, `5` the Olmec level, plus Market and Yeti):
  - **Templates:** each picks an 80-character template by path type, one character a
    tile, about 333 in all (70 + 69 + 36 + 56 + 14 + 34 + 54).
  - **Obstacles:** template cells `5` (ground), `6` (air) and `8` (door) are replaced by
    random 5 x 3 chunks.
  - **Each character then makes an object:** `1` = brick, with a 1-in-10 block; `2` =
    brick half the time; `L`/`P` = ladder and ladder top; `7` = spikes 1 in 3; `4` = push
    block 1 in 4; `9` = entrance or exit with a brick under it. Letters for altars, idols
    and so on.
- **`scrSetupWalls` / `scrCreateTile`:** pick each block's look from its neighbours (edge
  pieces such as `sCaveUp`).
- **`scrEntityGen`:** walks the blocks and rolls per-block chances by area for enemies,
  traps and treasure (for example, in the mines: bat 1/60 under a block, snake 1/60 on top,
  arrow trap 1/4 on a suitable wall).
- **Deactivation:** `instance_deactivate_region` / `instance_activate_region` around the
  view plus an offset. Only things near the view run, plus a few that wake their
  surroundings (boulder, Olmec).
- **Dark levels:** `global.darkLevel`, 8 scripts and objects. Lamps, flares and lit
  variants of the traps.
- **Liquids:** water and lava are objects (`oWater`, `oLava`); `scrCheckWaterTop` fixes up
  surface pieces.

### Content (source, by parent object)

- **Enemies (27):** alien, alien boss, bat, caveman, dead fish, fire frog, frog, giant
  spider (two forms), hawkman, jaws, magma man, man trap, monkey, piranha, scarab,
  shopkeeper, skeleton, snake, spider (two forms), tomb lord, UFO, vampire, yeti, yeti
  king, zombie.
- **Items (51):** including bomb, bomb bag and box, rope, whip (not an item), pistol,
  shotgun, bow, machete, mattock, cape, jetpack, spring and spike shoes, gloves, mitt,
  compass, spectacles, paste, teleporter, web cannon, ankh, kapala, udjat eye, sceptre,
  crown, idol, crystal skull, damsel, chest, crate, jar, rock, skull, key.
- **Treasures:** 11.
- **Solids:** 41, among them the traps (arrow, spear, smash, ceiling, thwomp, boulder),
  push and ice blocks, and doors.
- **Other:** ladders, vines and ropes; 6 rubble and drip kinds; Olmec as a moving solid.

### Art (source)

- **Sizes:** 528 of the 804 sprites are 16 x 16. The terrain tiles are sprites too
  (`sBrick`, `sLush`, `sIce`, `sTemple`, `sBlock`), 16 x 16 at **3-5 colours** each.
- **Actors use more colours:** the player 13-14, snake 7, bat 5, caveman 8, shopkeeper and
  damsel 16. Bombs and ropes are 8 x 8 at 4 colours.
- **Olmec** is 64 x 64.
- **Contact sheet:** `build/look/sheet1.png`.

## A 7800 design that fits

### The picture

- **Mode and scale:** 160A, each 16 x 16 tile drawn 8 pixels wide by 16 lines (every other
  column, then touched up by hand). On a TV that's the original's size: 160A pixels are
  twice as wide as the original 320-wide ones. Twenty tiles across is the original view's
  width.
- **The background** follows Midnight Mutants' scheme (skill `7800-pseudo3d-and-scrolling`,
  "Character backgrounds scrolled through header bytes only"):
  - Each tile row is one 16-line zone with one indirect header reading 21 double-wide
    characters from that row of the map.
  - Horizontal scroll: hpos 0 to -7 for the fine part, the header's address +1 for the
    coarse part. The map itself is never rewritten.
- **Vertical fine scroll** by the first and last zones' heights (Desert Falcon, Tower
  Toppler, Commando). The short last zone needs CHARBASE raised by a DLI. One DLI a frame,
  in the fixed bank, no bank writes.
- **View height:** 11 tile rows plus a 16-line HUD, 192 lines, against the original's 15
  rows. PAL could show more.
- **DMA** **(measured, toolkit hardware.md)**:
  - One background line: 21 double-wide characters x 9 + about 10 for the header + 22.5
    for the line ≈ 222 colour clocks, of the fork's 430 limit **(fork)**.
  - A two-byte 160A sprite in a zone costs about 14 a line; a four-byte 160B one about 22.
  - That leaves room for about 14 small 160A sprites or 9 160B ones in a zone, before the
    extra headers that palette runs need (below).
- **Palette per header:** every character in a header takes the header's palette, 3
  colours plus the background colour. Most of an area's terrain (brick, edges, ladders,
  spikes) has to share one 3-colour palette. Water, lava and gold veins need their own runs:
  split the row's header where the palette changes, about 10 colour clocks a line per
  extra run. The run split has to be redone on each coarse scroll step. Design question.
- **Actors:**
  - Enemies, items and effects: 8 x 16 160A objects, 3 colours. A zone straddle needs two
    headers.
  - The player: either two overlaid 160A objects (6 colours) or 160B (12 colours, double the
    bytes). The display recipes skill has the palette economies.

### The cart

**BankSet `$E002`** (2 x 128K, bank RAM, POKEY at `$0800`), the same form as Triangulum,
so its build tools, harness and gate carry over. The key layout choice:

- **Everything MARIA reads during play** lives in **MARIA's 16K RAM** or the **fixed
  bank's MARIA half**:
  - MARIA's RAM: the character map (42 x 34 = 1,428 bytes) and the area's tiles and
    sprites, written by the CPU at a level's load.
  - The fixed bank's MARIA half: the HUD, the player, items and common effects.
  - So no visible list points into `$8000-$BFFF` during play, and the CPU can switch code
    banks any time (from fixed-bank wrappers) without changing the picture. This is the
    Karateka v1 idea (cart RAM as MARIA's pseudo-ROM, written at load, never read back),
    used to keep the window free for code.
- **The fork reads character maps through MARIA's ordinary fetch** (`maria.cpp`, indirect
  mode uses `read_byte`). Only display lists and the DLL go through `read_dl` and are
  refused from cart space **(fork)**. So a map in MARIA's RAM is allowed there. Not tried
  on the Pocket core yet: test it first.
- **Holey DMA in MARIA's RAM:** with 16-line holes, `$5000` and `$7000` read zero for
  graphics. Characters go at `$4000` and `$6000`. The map can sit in a hole page, since
  the map fetch isn't a graphics fetch, but check this in the fork.
- **CPU RAM (16K at `$4000`):** the logic map (a copy of the tile map, since MARIA's can't
  be read back), entity slots, generator workspace.
- **Console RAM:** zero page, stack, the DLL and the display lists (double buffered).
- **ROM:** level generator and templates in a load bank (about 333 templates x 40 bytes
  packed ≈ 13K), area art in the area banks (copied to MARIA's RAM at load), engine in
  the fixed bank, area AI in area banks.

### The logic

- **Timing:** a 30 Hz tick over two frames, like the original's room speed.
- **Coordinates:** keep the original's pixel coordinates (16 a tile, 16-bit x and y) so
  its speeds and gravity carry over, and halve x only when drawing.
- **Collision:** tile lookups in the logic map instead of Game Maker's object
  collisions; one byte a tile, a property table by tile type.
- **Entities:** a fixed pool of slots, run only within the view plus a margin, like the
  original's deactivation.
- **CPU budget:** see `BUDGET.md`, measured over 200 generated Mines levels with the
  toolkit's DMA table: about 18,450 cycles a frame left on average (36,900 a 30 Hz
  tick), 12,720 even if every zone were as busy as the busiest seen.
  - The first guess here was 13,700 a frame, assuming about 8 sprites a zone. Corrected
    2026-11-29: the measured mean is under 1.2 objects a zone.
  - A spider swarm or a bomb chain still needs caps.

### Sound

POKEY at `$0800`, the `7800-sound-drivers` skill for an effects-over-music driver.

## Cuts (proposed; the user decides)

1. **A first slice:** the Mines (area 1, levels 1-4). Player, whip, bombs, ropes, snake,
   bat, spider, caveman, skeleton, arrow traps, spikes, push blocks, treasure, damsel,
   one shop type, the exit. No dark levels.
2. **Then:** Jungle, Ice Caves, Temple, with each area's core enemies; more items and
   shop types; the ghost.
3. **Likely cut:** dark levels (lighting); Black Market, City of Gold, Mothership, Yeti
   lair; the Olmec fight (64 x 64 moving solid), unless a later pass finds room; the
   level editor, tutorial, custom levels, key config, credits rooms.

## Risks and unknowns

- **CPU time** with a busy screen (explosions, rubble, gold): the estimate above is the
  weakest number here.
- **Palette runs** per row: how many a typical row needs, and the list rebuild cost on
  coarse scroll.
- **The map and characters in MARIA's RAM** on the Pocket core (the fork allows it).
- **The short last zone's CHARBASE DLI** and its timing on the Pocket (see
  `7800-frame-architecture`).
- **Redrawing about 300 actor frames** at half width in 3 colours: art time, not code.
- **Terrain destruction:** each bomb hole means writing both maps, redoing neighbour edge
  pieces (`scrSetupWalls` logic), and possibly re-splitting palette runs.

## Steps

1. **A Python twin of the generator.** Done 2026-11-29, as a GML translator and runtime
   that runs the original code (`tools/gml.py`, `gmrun.py`, `levelgen.py`), with the
   Mines budget in `BUDGET.md`. Palette runs wait on the art's palette choices.
2. **A scroll test cart.** Built 2026-11-29 (`SCROLLTEST.md`): full detail, browns-and-gold
   terrain palette plus a stone palette. It is pixel-exact on the fork at every fine
   offset. The busiest frame has 3,934 cycles spare at 60 Hz with a naive builder. The
   Pocket test is pending.
3. **The player:** physics from `characterStepEvent`, whip, ladders, ropes, bombs that
   destroy terrain.
4. **Enemies and items,** a few at a time, with the CPU measured at each step.
5. **Sound, shell (title with the copyright notice, game over, HSC), then more areas.**

## Tools and notes

- **`tools/gmk_dump.py <file.gmk> <outdir>`:** dumps scripts, object events (code actions
  in full, other actions as one line), sprites and backgrounds as PNGs, rooms and an
  index.
  - The format is after LateralGM's reader. Two misses while writing it: the room record
    has snap y, snap x and an isometric flag before the speed, and a view has 13 ints
    after its visible flag (the last is the followed object). Both are fixed.
- **`build/source/`** holds the zip's files; `build/gmk/` the dump. Both are git-ignored;
  rebuild them with the command above.
