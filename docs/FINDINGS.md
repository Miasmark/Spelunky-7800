# Findings

Dated, newest last. Everything found while studying the source or building, including
corrections and dead ends.

## The source as data (2026-11-29)

- `tools/gmk_dump.py` reads `spelunky.gmk` (Game Maker 8, format 800) completely:
  139 scripts, 453 objects, 804 sprites (2,299 frames), 29 backgrounds, 30 rooms, no
  sounds, no constants.
- **Reader corrections while writing it:**
  - A room record has snap y, snap x and an isometric flag between its size and its
    speed.
  - A view has 13 integers after its visible flag, the last being the followed object.
  - The first version had neither, and stopped in the first room.
- **Later additions:**
  - `objects.json` and `rooms.json` for the runtime.
  - The room background layers, added afterwards. Before that, the usage scan counted
    `bgCave` and other room backdrops as unused.

## Running the original generator (2026-11-29)

- **`tools/gml.py`** translates GML to Python. All 1,108 code units (scripts and code
  actions) translate and compile. The only construct it first missed was `switch ...
  begin ... end` (2 units, sound and menu code).
- **`tools/gmrun.py`** is a minimal GM8 runtime:
  - instances, parent objects (`with` and collisions include children);
  - bounding boxes from each sprite's mask and origin, with precise masks taken as their
    box;
  - create, destroy and room-start events, Call Parent Event and Execute Script actions.
- **`tools/levelgen.py`** rebuilds `rLevel` as GM does: placed instances' create events,
  then room-start events. `oGame`'s room-start event calls `scrInitLevel`.
  - About 0.45 s a level.
  - The only things it can't resolve are `oLevel`'s writes to `oScreen` (a persistent
    menu object) and to the player's carried item: harmless.
- **Random numbers:** GM's generator is not reproduced, so levels are not the original's
  for a given seed. The statistics are what the twin is for.
- **`global.cleanSolids`:**
  - It is still set from the previous level's exit (`oPlayer1`, end of level) while the
    next level generates. `scrEntityGen` clears it as its last line.
  - Without it, every generation-time destroy made rubble. With it, most don't.
  - `oBlock`'s destroy event checks only `cleanDeath`, so blocks that `scrSetupWalls`
    turns into push blocks (1 in 4 of the blocks resting on brick) and blocks that
    become arrow traps still drop rubble at level start in the original. It falls and
    fades. Leave it out of the port.
- **Gold veins are brick sprites, not objects:**
  - `oBrick`'s create event makes 20% `sBrickGold` and 10% `sBrickGoldBig`. Their destroy
    event drops gold chunks or a nugget by sprite.
  - `scrSetupWalls` then gives top and bottom bricks edge sprites (`sCaveUp`,
    `sCaveUp2`, `sBrickDown`), which replaces a gold sprite. A gold-vein brick on a
    surface shows no gold and drops none.
- **Overhangs and blobs:** with `global.graphicsHigh`, `scrSetupWalls` puts an overhang
  piece (`bgCaveTop`) in the empty cell above each top brick, and `scrInitLevel` scatters
  twenty 32 x 32 background blobs (`bgExtras`) on the 16-pixel grid. Explosions delete
  overhang tiles above and below a destroyed block (`oExplosion`, `tile_layer_find(3,
  ...)`).

## What the game never uses (2026-11-29)

`tools/usage.py`: reachability from the rooms through instances, sprites, masks, parents,
children, collision events, names in code and Execute Script actions. Comments are
skipped by the tokenizer.
- **Unused anywhere:**
  - 15 objects: the options widgets (`oCheckBox`-`4`, `oSlider1`/`2`, `oRadioBox`,
    `oOKButton`, the key and joystick config buttons), `oBackdrop`, `oCaveBG`,
    `oEntranceCheck`, `oForeground`.
  - 83 sprites (167 frames): unused edge pieces for every area (`sCaveBottom`/`Left`/
    `Right`/`Top`, the `sLush*`, `sTemple*` and `sDark*` sets), eight mushrooms, the ninja
    suit, the death mask, eggs, Lady Xoc, metal blocks and doors, `sFontOld`.
  - 3 backgrounds (`backgroundClouds`, `bgKaliHeads`, `bgTemp`) and 7 scripts.
  - Correction: the first count said 6 backgrounds, before the room backdrops were
    walked. `bgCave`, `backgroundNight` and `bgClouds` are room backdrops.
- **From the level room alone,** 395 of 453 objects are still reachable: the player's
  code and the generators name nearly everything. The menus, editor, credits, intro and
  ending add about 35 sprites (camels, trophies, buttons, the desert and moon scenes).
- So the per-area cut has to come from what each area spawns (`budget.py`), not from
  static reachability.

## The Mines budget (2026-11-29)

Numbers are in `BUDGET.md`; what was learned on the way is here.
- **Characters:** the first run counted 185 distinct cells over 8 levels, which looked
  like an overflow. Per level it was 61-80: the variety is between levels, not within
  one. Over 200 levels: 638 in all, at most 105 in one level (high detail).
  - Composing each level's set at load is the plan, not one fixed set.
- **DMA, first run:** included the level-start rubble (about 28 pieces a level), which
  put 110 zones over 430. Without it, none.
  - The rubble is real in the original (FINDINGS above) but falls and fades within a
    second. The port leaves it out.
- **The CPU estimate in FEASIBILITY.md** (8 sprites a zone, 13,700 cycles a frame left)
  was pessimistic. The measured zone load leaves about 18,450 a frame on average.
  - It's still a model from the toolkit's DMA table, not a frame measured on the fork.

## The scroll test (2026-11-29)

Results are in `SCROLLTEST.md`; how it got there is here.
- **Zero page and the stack are mirrored at `$2040-$20FF` and `$2140-$21FF`.** The first
  build cleared `$1800-$27FF` with a pointer in zero page. Clearing `$2000-$20FF` cleared
  the pointer, and the loop never ended (black screen, PC stuck at `$C028`). List set B
  was also at `$2000-$267F`, over both mirrors.
  - Now the clear skips `$2000-$21FF`, set A is at `$1900`, set B at `$2200`, 112 bytes
    a zone.
- **The window's end column must stop at the map's width.** At camera x 176 the window
  is columns 22-42, but the row's runs end at 42, so "run end below window end" never
  failed. The run loop ran on past the row's terminator, writing 135 bytes into a
  112-byte zone. Now COLE = min(COL + 21, 42), and the run loop stops at a full zone.
- **The colours first came out without gold:** k-means over all terrain pixels found
  three shades of brick, and the gold veins went to palette 1 as grey specks. Palette 0 is
  now built as agreed: two browns from the plain bricks, plus the gold from the veins'
  yellowest pixels.
- **Tools:**
  - **The a7800-mame MCP server's MAME isn't a BankSet build.** Triangulum's own cart
    crashes there the same way (PC `$0002` by frame 60). Use the fork,
    `Documents\mame-fork\a78.exe`, from a script.
  - **Lua read taps on code addresses never fired** (ROM opcode fetches, as the bankset
    skill warns). The harness uses write taps on RAM the cart writes: `DONEF` at
    `frame_done`, `SHHI` at the flip.
  - ~~`emu.register_frame_done` fired twice per emulated frame~~ **Wrong, corrected the
    same day:** the Lua count was right. The cart was flipping every other frame: its
    builder alone took about 24,000 cycles, and with DMA on the frame couldn't hold
    both. A DMA-off build (`--nodma`) showed it: an entry every frame, builds ending near
    line 178.
    - The "spare" figures were what was left of the second frame. The first report's
      "60 Hz, 3,934 cycles spare at the worst" was wrong.
    - `stmeasure.py` now prints how many flips came a frame late.
  - **The fork's palette isn't `palette.mame7800`'s** (background `$01` is 13,13,13 on the
    fork, 17,17,17 in the toolkit's table). `stcheck.py` compares background masks, then
    maps colours by majority with the player's square left out. With the player inside
    the mapping, its pixels outvoted the cart's `$28` and showed 16 false differences.
  - **A heredoc turned `\n` into a newline** inside a Lua string (the shell-escapes
    note): Lua edits are made with the edit tool.
  - **Windows keeps a directory the shell is in:** `stmeasure.py` couldn't remove its own
    run directory while the shell sat in it, and the run never started.

## The Pocket, and the builder's savings (2026-11-29)

- **The Pocket agrees with the fork.** `scrolltest-signed.a78` works on the user's
  Pocket. At the start position, untouched, the HUD read `048F`/`0490` against the
  fork's `048E`/`048D`: 1-3 idle loops (14-42 cycles) in about 16,000.
- **A DMA-off build measures the CPU alone:**
  - `stbuild.py --nodma` leaves CTRL at `$60`, so the cart builds every list with no DMA,
    and the idle count gives the work exactly.
  - Phase markers: the cart stores 1-7 in `MARK` ($7A) as each part of the frame starts,
    and the harness times the writes with `manager.machine.time`.
  - With DMA on, the phase times include DMA's stalls and read about twice as long.
- **What the savings bought** (builder median / worst, DMA off): 24,250 / 28,058 at
  first; 14,828 / 23,186 with the run cache, x-sorted objects, the DLL kept by FINE and
  the HUD every 8th frame.
  - With blocks and ladders also in palette 0 (`--p0 sBlock,sLadder`): 12,588 / 17,628,
    runs 15.2 a frame instead of 43.5, and 60 Hz in all but 11 of 3,450 frames.
- **The run cache is half as good as it looks:** each set is built every other frame, so
  at 2 pixels a frame its column changes every second build of that set.
- **The palette-1 bias barely moves the runs** (6.24 to 5.82 a row between bias 0.85 and
  0.3): the runs come from cells that are plainly grey, the blocks (one brick in ten,
  scattered through brick rows, each splitting its row twice) and the ladders. Putting
  those two kinds in palette 0 (`--p0`) takes the runs a row from 6.24 to 1.71.
  - Picture: `build/look/palette_choice.png`.
- **Sprites are now the biggest part:** 8,206 cycles a frame on average, about 270 a
  header written.
- **Sorting objects by x changes which overlapping sprite is on top** (MARIA draws a
  later header over an earlier one). The preview still drew in the generator's order, and
  one screenshot showed 6 "wrong" pixels where two sprites overlap. The preview now draws
  in the cart's order.
  - After the savings, 7 screenshots (today's palette) and 6 (blocks and ladders in
    palette 0), fine offsets 0-14, are pixel-exact.
- **Ladders alone in palette 0** (`--p0 sLadder`, the user's question): runs a row 6.24 to
  4.53, a frame 43.5 to 31.8 (most 60 to 44). Builder median / worst 13,904 / 21,002 (DMA
  off). With DMA on, 24.8% of frames miss 60 Hz. Six screenshots pixel-exact
  (`build/runs/r_p0l`). The blocks are the bigger share of the runs: scattered singly
  through brick rows, each one splits its row twice; a ladder column splits each row it
  crosses once each side, but there are few ladders.
- **Ladders in palette 0 chosen** (the user, 2026-11-29): grey blocks, gold-wood ladders.
  `stbuild.py`'s `--p0` defaults to `sLadder`.
- **Cheaper sprite lists:** a zone page table once a frame, headers written inline
  (`STY ZFILL,X`), objects sorted by y and sliced by the camera's row.
  - Sprites 8,206 to 5,077 cycles a frame (mean), the builder's median 13,904 to 10,978,
    late frames at 60 Hz 24.8% to 2.0%.
  - Slicing by y beats slicing by x here: 23.5 objects tested a frame against 40.8, as
    the view is 35% of the level's height but 48% of its width.
  - The first try at the inline version didn't assemble: the shared exit was more than
    127 bytes from `spr_emit`'s and `se_place`'s first branches. They have their own
    returns now.
- **Headroom:** a 30 Hz tick leaves about 24,600 cycles for logic at the median, 13,400 at
  the worst camera position (SCROLLTEST.md, "The headroom for logic"). DMA a frame runs
  to 18,200 CPU cycles at the busiest positions: more than the 222-colour-clock model
  suggested, since runs and headers add up in busy rows.
- **Column steps (option 1):** the first version, separate passes for the steps and
  the x, cost as much as rebuilding (bookkeeping per zone, about 2.6 runs a zone). The
  one-pass version takes the stepped frames from 5,500-8,500 cycles to 4,500-7,000. The
  background phase's mean went from 4,466 to 3,972, and the builder's 99% from 16,914 to
  15,934. The worst is unchanged: a row change still rebuilds every zone.
  - Pixel-exact at 2 and 6 pixels a frame.
  - The kept frames cost 1,500-2,500 cycles, the floor of this scheme: every header's x is
    rewritten every frame in the set being built.

## The game begins: the player, step 1a (2026-11-29)

- **The original player runs in Python too** (`tools/playertwin.py`), driven through the
  `gamepad` object's fields. What it needed:
  - `globalvar` names made global in every script: `gamepad` is declared in `scrInit`
    and used bare everywhere. The runtime finds every `globalvar` in the project first.
    The first try at the regex had a backspace where `\b` should be: a shell heredoc
    again. Patches are written with the Write tool now.
  - `collision_line` (the platform engine's collisions: an exact segment-against-box
    test), `frac`, `object_get_parent`, `is_real`, `external_call` (the sound DLL: 0).
  - Without `collision_line` the player died at once and fell through the floor.
- **`oCape.open = false`** runs on every landing with no cape in the level. Game Maker 8
  goes on; the runtime writes to a spare bag.
- **`oGame.time`** starts at 1 (`oGame`'s create event) and goes up one at the start of
  each step (`gameStepEvent`). In the real game `oGame` is persistent from the title
  on, so a level's starting parity is whatever it is; the cart starts at 1 to match the
  twin.
  - The comparison first parted at step 95 from parity alone, then at 93 from the
    harness counting steps from the time (fixed in `playerlog.lua`).
- **8.8 against decimals:** -3.4 in 8.8 is -3.398, whose fraction gave `round(1/frac)` =
  3 where the original's 0.4 gives 2. `RINV` now reads each 8.8 fraction as the
  simplest decimal in its range. That took the first difference from step 93 to 98.
- **The original's own float noise** decides the rest: its -0.4 is
  -0.39999999999999947, so `round(1/frac)` is 3, not 2. Accepted (GAME.md).
- **The frame count stalled the game:** the bottom DLI counted frames, but with FINE 0
  it took the top DLI's path and never counted, so the game stopped after one step at the
  start (the camera starts on a 16-line boundary). The HUD's DLI counts now, and FINE 0
  has no bottom DLI.
- **The test script ran into a push block:** to the right of the entrance in this level.
  The original pushes it (`xVel` 0.6 a step); the cart stops. Push blocks are step 1b.

## The player, step 1b (2026-11-29)

- **A ladder's top is an `oLadderTop`, a child of `oPlatform`, not of `oLadder`:** a ledge
  to stand on and land on (`colPlatBot`, `isCollisionPlatform`), and a ladder only for
  the tests that ask for `oLadderTop` by name. The ladder's own box is x 1-14 in its
  cell; the top's is the whole cell.
- **`moveTo`'s side tests start 5 pixels lower** (`getIdCollisionRight`/`Left`: from tb +
  5) than the collision flags (`isCollisionLeft`/`Right`: from tb). Step 1a used the
  flags' lines for the move.
- **The ledge-flip:** the script sets `image_index = 0` every step while in DUCKTOHANG,
  which would never let the animation end. But `oPlayer1`'s step skips the whole engine
  in that state (line 590), so the reset happens only on the step that enters it. The
  animation then runs at 0.8 a step to its end event (11 steps), which hangs the player.
  Found by running the original: the harness now advances animations and fires
  Animation End.
- **The sprite decides some tests:** `instance_place` uses the player's current sprite's
  box. Standing at an edge the original shows `sWhoaLeft`, whose box reaches 10 pixels
  up rather than 8. On a ladder's top with a ladder above, down then finds the ladder
  above through that 2-pixel overreach, and the original climbs. With the plain standing
  box it would drop through the ledge.
  - The cart keeps the original's sprite (`PSPR`, characterSprite's rules) and uses its
    box.
  - The box is mirrored when facing right: `characterDrawEvent` sets `image_xscale` -1,
    and the runtime's boxes follow it. The harness now runs the draw event.
- **`move_snap` was missing from the runtime** (an unknown builtin, so 0): the original's
  hang snapped nothing and showed y 215 where the cart, snapping, had 216. Added; GM8
  rounds halves to even.
- **Labels and branches:** a label used twice (`ps_l1`) and two branches out of range on
  the way; the build prints the source lines around an assembler error.

## Push blocks (2026-11-29)

- **Push blocks fall in `oGame`'s step** (`gameStepEvent`, which runs before the player's,
  `oGame` being the older instance): 0.6 more a step up to 8, falling while nothing
  solid is a pixel below, and only inside the view. The reference run now runs
  `oGame`'s step (in place of a plain time counter) and moves the view as Game Maker
  does after the draw (320 x 240, borders 128 and 96, clamped to the room). The earlier
  tests were unchanged by it.
- **In `moveTo` the player's pixel step happens even when the pushed block can't move:**
  the `break` leaves the `with`, not the `for`. Ported as written.
- **The original's oldest-instance rule:** `getIdCollisionRight` returns the lowest id on
  the line. The map's cells are older than push blocks (`scrSetupWalls` makes the blocks
  late), so a wall beside a block stops the player rather than pushing.
- **Two bugs of mine, both shared scratch:** `box_solid` looped over the blocks with the
  gravity loop's own index (`BI`), so a fall went to whichever block it looked at last;
  and `blk_push` kept its direction in `BT0`, which the solid test it calls uses, so
  pushing left moved the block right. Both have their own variables now.
- **Falling speed in tenths:** in 8.8 five steps of 0.6 come to 3.008, and ceil(3.008) =
  4 pixels where the original's 3.0 gives 3. Tenths are exact.
- **The worst step so far is a camera row change:** spare 1,372 cycles on the landing at
  step 83 of the push script, the background's full rebuild plus the player's step.

## Row steps (2026-11-29)

- The row step brought the push script's worst step from 1,372 cycles spare to 5,670. A
  verify build that rebuilds every zone after the incremental update found 0 wrong bytes
  on three scripts.
- **A `--nodma` game hangs after one step:** with DMA off there are no DLIs, and the
  frame count lives in the HUD's DLI. The profiling build now waits for vertical blanks
  by MSTAT. The first profiling run sat until its 10-minute timeout before that was
  seen.
- **Climbing costs more than running:** median spare 13,356 against about 20,000. The
  profile puts 4,011 a step on the push blocks' gravity (four or so blocks in view
  re-checking their support every step) and 7,740 on the player.

## Resting blocks and cached cells (2026-11-29)

- **A block's resting flag must be cleared the moment any block moves, mid-loop.** In the
  original a block later in the loop sees a block below it already gone and falls in the
  same step; clearing at the move keeps that.
- **Resting blocks skip the view test as well:** a resting block's check gives the same
  answer in view or out. Doing the flag check first took gravity from 1,715 to 1,115
  cycles a step.
- **The collision flags' lines all fall on four columns and four rows,** so caching the
  cells once a step took the collisions from 3,247 to 1,892 cycles. The block side lines
  are exactly `colSolidLeft`/`Right`'s, so those flags fold into `colLeft`/`colRight`.
- **Climbing's worst step went from 5,432 cycles spare to 10,262.**

## Enemies: snake, spiders, bat (2026-11-29)

- **`distance_to_object` uses inclusive box edges** in the reference model now (GM8's
  `bbox_right`/`bbox_bottom` are inclusive). That is from my knowledge of the runner, not
  measured; the snake still matched after the change.
- **A sum of 8.8 steps is not the original's sum of decimals.** 0.2 a step as 51/256
  gave 3.387 after 17 steps, which `RINV` reads as 0.39 (a pixel 1 step in 3), where the
  original's 3.4 gives 1 in 2. The spider was a pixel off from step 18. Keeping the speed
  in tenths fixed that and moved the difference to step 8.
- **The original's doubles matter at x.4.** 0.2 added seven times from 0 is
  1.3999999999999999, so 1/frac is 2.5000000000000004 and rounds to 3; an exact 1.4
  rounds half to even, 2. From -5 the same 1.4 comes out above and gives 2. Only x.4 gives
  an exact half among tenths, so a table by the run's start covers it, and the spider
  then matched every step.
- **`STA` sets no flags:** `en_grav`'s first version tested the sign with `BPL` right
  after a store, so it tested an earlier `CMP` and turned 0.2 into 25.4. Found by running
  the routine alone in the toolkit's 6502 simulator (`build/harness/simgrav.py`).
- **The reference model had no `cos`, `sin` or `degtorad`,** and an unknown builtin
  returns 0, so its bat sat still with dir 270 and speed 0. The twin prints its unknown
  builtins: worth reading after any new object. Added with the other trig functions.
- **No trig for the bat:** with integer positions, round(1/|cos|) is round(dist/|dx|),
  and dist/|dx| can't be exactly n + 1/2 (that needs (2n+1)^2 - 4 to be a square), so
  the doubles can't tip it. The integer form matched the original's floats in all
  160,736 cases within 160, axes included, and the 6502 version matched the integer form
  in 26,808.
- **A start can kill the player:** at (300,112) in seed 39 the original player dies on
  step 1 (spikes there), and a dead player stops the bat. Check the reference log's
  sprite column (`sDieL`) when a run differs from the first steps.
- **Hanging spiders and bats aren't in seed 79191's first level;** seeds 36-58 have
  plenty (`playercmp.py --seed`, added for this).
- **The enemies are the step's largest cost now:** see GAME.md, "The cost". A snake's
  step peaks at 6,200 cycles; the collision tests run the general per-pixel routines.

## Faster enemies (2026-11-29)

- **Measure before rewriting:** the first guess (the line tests' adds and shifts) was
  only half of it. The marks inside the snake's step (`;@PROF` 41-46) showed the push
  block search (`blk_near` over all 11 blocks) costing 700-900 cycles for every active
  slot, in view or not, and the 16-bit `time mod n` in `moveTo` about 300 for a 1-in-2.
- **A shared cache needs a key that differs between slots:** the inline check compares
  only the low bytes of x and y, which two snakes can share. `en_load` spoils the key
  (low byte EOR $FF) so each slot works its base out again.
- **The ladder-top check (`--start 56,168`) no longer runs clean:** the reference model
  runs every object now, and the arrow trap at (64,160) fires when the player starts
  down the ladder (hit at step 8). The cart's player matches up to the arrow. Traps
  aren't ported. The other five player checks are as before.
- **The tightest step left is a fast fall,** not the enemies: the camera moves about 10
  pixels a step, so the frame builder does a row step nearly every step.
- **The fixed bank is nearly full** (about 630 bytes below $FF80). The user's decision:
  each area's objects and their logic go in that area's bank.

## The first area bank (2026-11-30)

- **The toolkit's assembler takes one `.org` a run** (its output must be contiguous), so a
  banked file is a second run at $8000, seeded with the first run's symbols. A seeded
  name defined again with another value is taken silently, so the build compares the two
  symbol tables afterwards.
- **No bank switch in the step:** with the area's code in its own bank for the whole of
  play, the fixed bank calls it directly, and the only switch is at reset (later, a
  level's load). The BankSet wrappers are needed only if two banks' code must run in one
  step.
- **MARIA's window is the same in every bank** (zeros: her graphics are all in the fixed
  half and her RAM), which makes even a mid-frame switch safe by content; the build
  asserts it, since a straddling sprite reads up to 15 pages below its block.
- The move freed 1,695 bytes of the fixed bank (15,621 to 13,926).

## How many areas (2026-11-30)

- Four generated areas (Mines 1-4, Jungle 5-8, Ice Caves 9-12, Temple 13-15) and
  Olmec's level (16, built in its room), with nine special variants inside them. The
  scope, contents and rough code sizes are in AREAS.md.
- **The census runs every area in `rLevel`'s size** (levelgen sets that room up); the
  Ice Caves (`rLevel2`, 38 rows) and Olmec (`rOlmec`, 55) are taller, and Olmec's own
  objects come from the room, so its census row lacks them. Good enough to list what
  each area places, not for their budgets.
- The specials that hang on earlier play (lake, Black Market, alien craft, Yeti lair,
  City of Gold, dark levels) never show in a census of single levels.

## DMA holes and MARIA's RAM (2026-11-30)

- **Holes are only at $8000-$FFFF:** the fork's `is_holey` tests (addr & $9000) == $9000
  for 16-line holes, so A15 must be set. MARIA's RAM ($4000-$7FFF) has no holes: a
  sprite block there must keep the pages a straddle reads (up to 15 above and below)
  zero in its columns. Block $80 of a bank's MARIA half has MARIA's RAM ($71-$7F) as its
  lower neighbour, not a hole. From the fork's code, which follows the Software Guide;
  not yet checked on the Pocket.
- The char-index fetch of an indirect header is never hole-tested (only the graphics
  fetch is), so the char map can sit anywhere in MARIA's RAM.

## Contact (2026-11-30)

- **Every sprite involved has a rectangle mask** (GM8's shape 1). The dump now keeps
  the shape, its tolerance and the bbox mode, so box overlap is what GM8 tests.
- **Hit at step 142, dead at 143, and the bat changed course:** a dead player sends
  `oBat` to its other branch (back to a ceiling, or up), and wakes no hanging bat. My
  port ignored `oPlayer1.dead`. Only the bat looks at it so far.
- **`point_direction` of a zero vector is 0:** a bat on the player's exact point flies
  right at 1 (xVel = cos 0), which the divisor formula (|dx| = 0, no move) missed.
- **`bounced` is set twice in the original:** once in the bounce physics (a floor before
  the move), and again after the move, on a fresh floor test, in the Hurt block
  (`isCollisionBottom(1) and not bounced`). Without the second, a dead player's first
  bounce came out -5.3 instead of -5.5.
- **A table read past its end:** `vgrav`'s fast path (gravity from 0) read
  `TENFR[step]`, which has 10 entries, for a step of 10. The bounced player's +1 left
  yVel at 0. The fast path is for steps under 1 now.
- **The tenths model is for sums of tenths only:** the bounces make -2.25, 1.75 and so
  on, which tenths round wrongly (-1.3 for -1.25). Bounced gravity (+1) is added exactly;
  the +0.6 uses `vgrav` only when yVel's fraction is a tenths byte.
- **The knockback's friction meets the original's doubles at x.08:** 6, 3, 1.8, 1.08 in
  doubles is 1.0799999999999998, so `1/frac` is 12.500000000000004 and rounds to 13. An
  exact 1.08 rounds half to even, 12, so the cart moves a pixel more (seed 49, step 22).
  This is the same class as the accepted mid-jump pixel, and here it doesn't heal: the
  player rests a pixel over, and the spider's hops follow from that. Matching it would
  take the original's double arithmetic for the player's friction. Products don't run
  from a few known starts as gravity's sums do, so a table like `NOISE` doesn't cover
  them. Left as a known difference.
- **The start can kill or crush:** starts inside solid cells die on step 0 in the
  original (crushed), which isn't ported. Check the log's `p` field (dead) first.
- **Constraint for later:** once area sprites live in the area bank's MARIA half, no
  other bank can be switched in while a level shows. So shared code has to live in the
  fixed bank, or be copied into each area's bank. A "shared code" bank switched in
  mid-step would change what MARIA reads.

## Tables into the CPU's bank RAM (2026-11-30)

- 2,425 of the fixed bank's 15,442 bytes were the build's tables, all of them read by the
  CPU only (MARIA reads none; the NMI reads none). Moving them to an image in bank 0,
  copied to $5000 at reset, freed 2,309 bytes. The hand-written tables in the sources
  (`SPFRAME`, `ETBL`, `EBOXB`, `ZLO`, ...) stay in ROM.
- **The logic map could have run into the slots:** at $4000 it is W x H bytes, and Olmec's
  room (42 x 55) would have reached $4906, over the slots at $4700. They moved to $4B00,
  and the build now checks the map's size.
