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
  -0.39999999999999947, so `round(1/frac)` is 3, not 2. Accepted (GAME.md). Fixed 2026-12-22 ("G5-3").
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
  - **What that does in play (2026-12-03, the user's report):** pushing a block that
    can't move walks the player into it, a pixel at a time, until the player's edge meets
    the wall behind it. Nothing in the original stops this: the step's push branch
    (`characterStepEvent` lines 140-167) adds to `xAcc` with no check of the block's way,
    and no object pushes the player out of a push block. The fix would be one branch in
    `move_x` (stop when `blk_push` leaves the block where it was), and the same one-line
    change to `moveTo.gml` in the reference run, so the comparisons still hold.
    **The user's decision: kept as the original does it.**
  - **Wrong, corrected 2026-12-23 (G6-2):** something does stop him, the slope code around moveTo (`characterStepEvent` lines 943-1002). He walks
    into the block only in the air or with a ceiling right over him. The port has his stop now, as the original does it.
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

## The level builder's cells from the generator's output (2026-12-01)

- **The Kali head was drawn a cell off:** `budget.analyse` put a static sprite's 16 x 16
  parts at its x, y without subtracting the sprite's origin. Only `sKaliHead1-3`
  (32 x 32, origin 16, 16) has a non-zero origin among the grid's static sprites, so only
  the Kali head moved (seven cells differed on each Kali level). Fixed in `analyse`.
- **What the generator didn't keep:** the tiki's two arm rolls (rolled to keep the
  random numbers in step, then dropped), and the craps shop's dice sign ("Q": no roll,
  so no handler). The comparisons couldn't see either, as neither changes the random
  numbers or the grid. The level builder's cells check (`cells: 0 cells differ` in
  `gencmp.py`) now does.
- **Every thing's look at the start follows from its kind:** over 40 levels each thing
  is its object's own sprite at frame 0 (the Kali head's frame comes from its var). The
  enemies' create events set constant states (the snake faces right, xVel 2.5; the
  bat's xVel is set in its step), so the slots need no stored rolls.

## The area's art fixed (2026-12-01)

- **Composing the looks from layers costs almost nothing:** each layer quantized once in
  its own palette, recoloured by a 3-entry table and laid far to near, comes within 0.4
  of quantizing the original's composite directly (rms 30.6 against 30.2 a pixel). The
  palette rule (most opaque pixels) costs more: 2-4 against each cell's best palette.
- **Fixed palettes merge looks:** a level's 53-74 stacks make only 23-26 characters.
  Stacks that differ only by the background's details (`bgExtras`) come out the same,
  because those details are dark enough to quantize to the background's colour. They
  were lost the same way in the per-level build.
- **The player shares a sprite palette with the damsel** in the fixed grouping (six
  palettes for the Mines' 50 sprite kinds).

## The level builder (2026-12-01)

- **Most of the background's art doesn't show:** in the Mines' two fixed palettes, 50 of
  the 89 layers quantize entirely to the background's colour. That includes every
  background detail (`bgExtras`) and the whole Kali body behind the sacrificial altar,
  and it was so in the per-level build too. A darker colour in palette 1 (or a third
  terrain palette) would bring them back, at the cost of more palette runs.
- **No terrain layer is fully opaque** once halved and quantized (the bricks' edges
  have clear pixels), so a nearer layer never hides a farther one completely.
- **The test reads MARIA's RAM:** the fork keeps a bank-RAM cart's RAM in one save item,
  `m_ram` (32K: the CPU's half at offsets 0-$3FFF, MARIA's at $4000-$7FFF), which Lua
  reads with `emu.item(dev.items["0/m_ram"]):read(addr)`.
- **The 16 push blocks are the game's cap, and one level in 100 reached it.** A level
  with more would stop the builder (a BRK). Open: what to do with the rest (still
  solids, or more slots). (Corrected 2026-12-23: it doesn't stop, and such a level is now
  made again. "Levels over the port's limits" below.)

## The level loop (2026-12-01)

- **The "false alarm" at $7EFF and $7E3F was the harness's own read, and it could spoil
  a dump.** The fork's bank-RAM window (`a7800.cpp`, `bankram_window_r`) returns $FF, and
  warns once, for any read made while the CPU's SYNC line is up. That is its test for an
  opcode fetch, but a Lua read at a frame's end can meet the CPU mid-fetch too. One loop
  test dumped the CPU's whole half as $FF that way. The harnesses (`gencmp.py`,
  `lbcmp.py`, the loop test) now read the CPU's half from the cart's `m_ram` item
  (offset = address - $4000), and their warning filters are gone. With them, a run that
  never reads RAM gave no warnings either.
- **The dark level's input is the seconds, not the time:** oTransition sets
  `noDarkLevel` from floor(xtime / 1000) after taking whole minutes off, so a level left
  at 1:10 (10 s) forbids a dark level as one left at 0:10 does. And `xtime` gains
  room_speed (30) a step, so its "seconds" are 33.3 steps, not 30.

## The DLL covers MARIA's whole DMA window, as retail games' do (2026-12-01)

Asked whether the blank zones above and below the picture are needed: nine retail
games' live DLLs (`build/harness/dllwalk.lua`: the address written to DPPH/DPPL, then
the entries walked at frame 900, attract or title screens) all cover at least the 243
lines from raster 16 to 258. Zones in lines, `b` an empty list, `i` a DLI:

| game | DLL | lines in the entries walked |
|---|---|---|
| Ace of Aces | 16b 9b 16 8 x8 16 16 16b x5 16bi 10b | 243 |
| Asteroids | 16b 8b 16 x12 2b 16bi 9b | 243 |
| Centipede | 16b 8b 8 1b 8i 8 x21 8b 1b 15bi 8b 1bi 1b | 243 |
| Choplifter | 9 8b 8b 8 x23 ... 8b 8b 8b 1bi 3 | 245 |
| Commando | 16bi 16b 16b (8 5b) x8 8 16b x6 | 256 |
| Desert Falcon | 16b 9b 8b 16b 8i ... 16b 16b 16bi | 257 |
| Dig Dug | 8b 16b 12b 12i ... 12b 12b 13bi | 253 |
| Donkey Kong | 8 x31 (all with lists, 8i last) | 248 |
| Fatal Run | 8b 8b 8b 1b 16 x11 3b 8i 2b 8 16b 9b | 247 |

- **Every game covers the window.** MARIA reads a DLL entry for every line she DMAs,
  shown on a TV or not, and stops only at vertical blank. A DLL that ends early has her
  read whatever bytes follow as entries: stray graphics, DMA time, and DLI bits (NMIs).
- **Blank zones are the usual filler, not a rule.** Most games point the lines they
  don't draw at an empty list; 16 + 9 (or 8) at the top is common (Ace of Aces,
  Asteroids, Centipede, Desert Falcon, Planet Smashers). Donkey Kong fills the window
  with 8-line zones that all have lists. Choplifter's first zone is a 9-line one with
  a list.
- Several run past 243 (Commando 256, Desert Falcon 257): entries past the window are
  never read.
- The game's and the title's 25 + ... + 26 match this. A blank line still costs MARIA's
  per-line DMA (about 5.6 CPU cycles), drawn or not.

## The whip (2026-12-01)

- **Holding the attack is the run key:** characterStepEvent counts `runHeld` while the
  attack is held and the player isn't whipping. With no run key on the pad, button 2
  both whips and runs fast, as on the original's keyboard.
- **"Image before the advance":** the original tests the attack's `image_index` in its
  step before GameMaker advances it, while the port's engine has already added the
  step's speed. The whips' frames are found from `ANIM` - 1.
- **Budget:** the fixed bank has about 1.1K left, and the RAM tables 125 bytes. Code
  that runs only at a load or on the title (`level_new`, `lv_copy`, `title`,
  `hud_init`) could move to a bank of its own: MARIA reads only the fixed half and
  console RAM on the title, and nothing during a load.

## Bombs: what the explosion tests found (2026-12-01)

- **The reference skipped GameMaker's "set variable" action.** gmrun ran code actions,
  `action_kill_object` and `action_execute_script`, and only counted the rest. Fifteen
  objects set `image_speed` that way in their create event (action 611), oExplosion's
  0.8 among them, so the reference's explosions ran at 1 and lived 10 steps, not 13.
  The cart had 0.8 from the start; a player caught in a blast showed it (the
  reference's hits stopped three steps early). gmrun now runs action 611. Every use
  sets `image_speed` to a number. The other actions in the dump are comments (605)
  and two `action_if`s in objects the reference doesn't step (408).
- **One level stream for the player, bombs, explosions and solids.** The reference
  draws their `rand` calls from one LFSR (`gmrun.LEVEL_SEED`), as the cart does, so a
  number drawn on one side and not the other shows at once. Enemies keep a stream
  each; everything else (blood, flames, rubble) uses Python's, as their effects aren't
  ported. A dropped bomb's knockback parted at step 146 because the original's
  burning (line 462) draws 1-3 numbers a step for 50 steps. The cart now draws them
  too (`pl_burn`), with no flame.
- **Collisions in creation order.** GM8 runs an object's collision events against the
  other instances in instance order; the reference sorts its targets by id.
- **A life byte that could wrap.** The original stops hurting the player once life is
  under -99 (the hazard block at line 1763 needs -99 or more, and the player shown).
  The cart had no such gate: one blast took life from 0 to -120 (10 a step), and a
  second (a chain) would pass -128, which a signed byte reads as positive. `pl_gib`
  now hides the player and closes the block, so life stops at -109 at the lowest.
- **Thrown things hurt enemies** (oItem line 312): a thrown bomb kills a snake before
  it goes off. Any thrown item will need the same code (`bomb_hits` takes the slot).
- **Room after part 2:** fixed bank code `$C000-$FADD` (15,070 bytes), the Mines' bank
  6,289 bytes, the shell 856.

## Ropes (2026-12-01)

- **`move_snap(16, 1)` is not a 16 x 16 snap.** Its arguments are the grid's width and
  height: the rope's x goes to the 16s, its y to whole pixels. Snapping y to 16 put
  ropes up to 8 pixels off; the reference had it right.
- **The original's view moves inside a step.** Looking up or down shifts `view_yview`
  in the player's step, and GameMaker's follow (and the room's edges) put it back only
  at the step's end, so instances stepping after the player test against the moved
  view. At the room's top that view is at -4 for the rest of the step, so a snake at
  the view's foot stops. The cart had no looking up or down at all, which no earlier
  test met because none held up or down that long.
- **Bombs and ropes need life above 0:** kBombPressed and kRopePressed are read only
  while global.plife > 0 (oPlayer1 lines 676-680), so a dead player throws nothing.
- **Logging ropes:** two ropes can share a column and overlap. The log gives each
  rope's top and one count of all segments, which both sides can state exactly.
- **Room after ropes:** fixed bank code `$C000-$FD59` (15,706 bytes): about 550 bytes
  left before `$FF80`. The rope's tests (`rope_box`, 200 bytes) and its
  throw live there because the player's code does; its step and its draw are in the
  Mines' bank (6,864 bytes).

## Hazards (2026-12-02)

- **The view starts at the room's (0, 0).** GameMaker places the view from the room's
  settings and the follow's borders move it; the cart centred it on the player, which
  is 32 pixels off when the entrance is right of x 192. An enemy at the view's left
  edge stepped in the cart and stood in the original.
- **x.4 in doubles.** moveTo moves frac(|v|) as one pixel every round(1 / frac) steps.
  For x.4 that fraction is 0.4 for 0.4, 0.3999999999999999 for 1.4 to 3.4 and
  0.40000000000000036 from 4.4 up, so round(1 / frac) is 2, 3, then 2 again (2.5 and
  halves to even, or just above or below it). A knockback of -8 slowed by 0.3 is -2.4
  and moves on 3's steps. The cart already marks a gravity sum's x.4 by its side of
  0.4 (fraction 101 below, 102 above, which RINV counts 3 and 2), so the fix is in the
  multiply: `vscale` keeps a product's 1.4 .. 3.4 as 101. A first try changed
  `steps_of` for every x.4 and broke the bombs and spiders, whose sums (0.2 * 7 =
  1.4000000000000001) sit above 0.4. Products of other kinds (6 * 0.4 =
  2.4000000000000004) would still round the other way; 0.4 is the only tenth this hits.
- **Bats and hanging spiders replace oEnemy's step**; snakes and spiders inherit it,
  so only those two die on spikes (and walk into the other oEnemy tests later: water,
  lava).
- **sSpikesBlood's box starts a pixel lower** (y + 4) than sSpikes' (y + 3), so the
  blood is kept in the logic map (bit 32) though it isn't drawn yet.
- **MARIA's sprite columns:** after the arrows, block $C0 has all 256 in use and $E0
  198. The caveman, the giant spider and the scarab need room: a third block, or per-bank
  copies in the Mines' MARIA half.

## cell_fix's bank 6 visit, measured (2026-12-02)

An explosion redraws each changed cell through `cell_fix`, which switches to bank 6
(the builder: `lb_cellfix`, `lb_insert`, `lb_resolve`) in the middle of the step, so in
the middle of a frame. It is harmless only while banks 0-6 have zeros in MARIA's half.
Two ways to keep area sprites in the Mines' MARIA half, measured before choosing:

- **The code and data it needs** (`build/harness/cfscope.py`: everything reachable
  from `lb_cellfix`): 3,309 of bank 6's 7,105 bytes, 693 of code and 2,616 of tables.
  The tables: the Mines' 40 terrain layers (32 bytes each, 1,280), KLAYER, X01, X10
  and NMASK (256 each), the grid's and logic map's rows, the layers' homes, ranks and
  pointers. The layers are the Mines' own, so bank 6 is already the Mines' builder.
- **Its time** (profiling marks 58/59 in `cell_fix`, `build/harness/mkcf.py` ->
  `cf.lua`, `--prof` carts, the explosion tests):

| run | step | visits | cycles (DMA on) | cycles (CPU only) |
|---|---|---|---|---|
| a thrown bomb | 140 | 11 | 4,629 | 2,662 |
| two bombs, chained | 146 | 11 | 9,749 | 7,304 |
| | 161 | 7 | 3,219 | 1,879 |

  A visit is 242 cycles when the cell's stack already has a character, up to 4,884
  (CPU) when `lb_resolve` composes a new one. A blast makes up to 11 visits in one
  step (the destroyed blocks, the overhangs above and below, spikes on them).
- **The windows where a switch is safe:** MARIA fetches graphics only in the lines
  with lists (41-232), so the blank lines below and above and vblank (about 70 lines,
  near 7,900 cycles a frame, less what already runs there) could take queued visits.
  The chained step's 7,304 cycles would fill one window or spread over two frames.
- A write tap on the bank register (`$8000`) stops firing after the first switch to
  bank 6: MAME drops it when the window's handlers change. Time bank visits with marks.

## The caveman (2026-12-02)

- **`isLevel()` takes no argument.** The explosion's solids test is `isLevel("rTutorial")
  or (in the view +-16)`, and isLevel ignores the room it's given, so in any level
  it's true: a blast destroys solids anywhere. The cart tested the view and kept
  blocks a blast one pixel out of view should have broken; the test is gone.
- **The reference lacked `sprite_width` and `sprite_height`** (gmrun's missing
  variables counted them). The caveman sets its collision bounds from them, so the
  reference's caveman had an empty box and sank through the floor. gmrun now has them
  (and `sprite_xoffset`, `sprite_yoffset`). oEnemy's water and lava tests read them
  too (none in the Mines).
- **The reference had no motion phase.** GameMaker moves instances with a `speed`
  between the step and the collision events; the caveman's sight is the only thing in
  the Mines that uses it (the hawkman's and the yeti's are elsewhere).
- **Sums of 0.6 in 8.8 drift from twentieths.** A bounce halves a speed, and every
  +0.6 after it adds 0.4/256 of error: three steps on, 0.15 is 0.156, which moveTo
  takes every 6 steps, not 7. Kept in 1/320ths, exact (for the caveman for now; the
  player's dead bounces have the same drift).

## Webs and the giant spider (2026-12-02)

- **x.4 products depend on the factor.** 8 * 0.3 is 2.3999999999999999 (moveTo: 3
  steps), 7 * 0.2 is 1.4000000000000001 and 3 * 0.8 is 2.4000000000000004 (2 steps).
  vscale's "101" rule now applies to * 0.3 only, and the friction multiply takes 0.2
  exactly (1/5); 51/256 for 0.2 had made 1.3945.
- **The enemies' fast collision tests reach 3 x 3 cells** around a corner: enough for
  16-pixel enemies, not for the giant spider's x + 30 or y + 32 (it fell through the
  floor). Big enemies take the slow tests.
- **The fixed bank is nearly full:** code to `$FEFD` (16,126 bytes), 130 bytes before
  `$FF80`. What runs only in play and is area-specific should move to the area's banks;
  the next fixed-bank addition needs room found first.

## The scarab and free-flying arrows (2026-12-02)

- **The scarab's speeds need 16 fraction bits.** It flies at 4 cos(dir), -4 sin(dir),
  then 0.5 slower each step; moveTo moves floor(|v|) and one pixel more every
  round(1 / frac(|v|)) steps. In 8.8, 59 of the 722 integer-angle speeds and 2,224 of
  25,696 flee speeds move differently (`build/harness/scarabmath.py`); in 8.16 with n
  worked out exactly, none of the angles and only cases whose n is 10 or more (a pixel
  at rare times) differ, apart from the doubles' own noise below.
- **The doubles' noise decides ties.** 4 cos(60) is 2.0000000000000004 but 4 sin(30)
  is 1.9999999999999998, which stops a step sooner (under 1 after two halves). A flee
  along a 3-4-5 triangle is 2.4 exactly in reals, where round(1 / 0.4) = round(2.5)
  ties: the double came out above for 72 of the 96 such (dx, dy) and below for 24
  (`tools/scarab.py` lists them). The cart adds 2^-16 to every square-s flee and keeps a
  list of the 24.
- **A scarab's create event draws its counter from the generator's random numbers**,
  which the cart doesn't have at play; it draws from the slot's stream at the level's
  start, and the twin does the same.
- **Arrows had never been seen flying free:** every trap test's arrow hit the player at
  once. Seed 99's scarabs set one off (a moving enemy in the trigger box) and three
  things were wrong:
  - a trap's arrow skipped its first step (`ar_new`'s "new this step" is for arrows made
    among the steps: a blast's; a trap fires in the collision phase, after them);
  - an arrow's myGrav is 0.2 only for one step: oItem's step sets it to 0.6 each step
    out of lava. So its yVel goes 0.2, 0.8, 1.4 and that 1.4 is 1.3999999999999999
    (round(1 / frac) = 3), not a 0.6 run's (`NOISE` row 17);
  - `stuck`: the arrow branch sets it every step an arrow flies over 6, and only a step
    with no wall clears it, so at a wall it gets no gravity and no pixel's push off.

## Moving treasure, and two things the regression hid (2026-12-02)

- **Every treasure runs oTreasure's step in the view**, the level's too, so one with
  nothing under it falls, and one with a wall on one side only would be pushed a pixel a
  step. A gem inside a brick has walls both sides and a floor: it stays, and its ceiling
  test (y + 1) and floor test (y - 1) cancel. The cart keeps the level's treasures as a
  still list and makes a slot only of the ones that would move.
- **Instances made during the step phase don't step that step** (the twin takes the step
  order at the phase's start, as GameMaker does): the giant spider's gems stood still at
  first in the original and moved at once on the cart, whose loop reached their new
  slots. Arrows from a blast had the same rule already.
- **`fullreg.sh` hid the player's position line:** its filter dropped every line starting
  with a digit, which included "N steps compared; states differ ...". With the filter
  fixed, the drop test shows a pixel at step 162; the checkpoint before today's changes
  shows the same, the player dead and bouncing (the known dead-body bounce precision).
- **A RAM overlap:** area2's jump (`A2V`, two bytes from `$4FB9`) and the scarab count
  (`NSCAR`, put at `$4FBA`) shared a byte. The calls wrote the jump before using it, so
  play wasn't affected, but the count was garbage. NSCAR is at `$4DDC` now, the treasure's
  TRNR/TRCHK/TRNL at `$4DDD-$4DDF` (still free: `$4DFD-$4DFF`, `$4E29-$4E2A`, `$4FBF`).
- **With the filter fixed, three more lines show,** all older than today's work: the
  spike and spkspd runs' dead body sinks 0.05 a step into the spikes in the original
  (y 493.05, 494.1, ...) where the cart keeps whole pixels; the whole pixels match in
  both runs (the most it reached was 0.65). The default run's pixel at 98 and sphit's
  spider at 131 are the known ones.
- **The log's `t` field first missed the gold bar** (slot type 23, origin 4): webbomb
  showed it gone on the cart while it fell in the original. A logger fix; the cart was
  right.

## Items: what the regression found (2026-12-02)

- **Still items aren't still in the original.** A skull touching a wall on one side is
  pushed a pixel off it on its first step; a jar on a push block stays only because the
  block holds it (the cart's first check looked at the logic map alone and let it fall);
  a jar sunk into the floor goes up a pixel; a jar in a solid breaks.
- **The level's things step once before oLevel deactivates the far ones:** the generator
  makes every thing before oLevel (seed 39: ids up to 100,738, oLevel 100,767), and in
  the first step's step event each runs before oLevel's deactivation. Things with a view
  test of their own (enemies, treasure, rocks as oItems) do nothing far off; skulls and
  jars have none, so their first step happens wherever they are.
- **A whipped jar rolls its contents twice:** its collision with oWhip makes its pieces
  and contents, then instance_destroy runs its destroy event, which (breakPieces still
  true) makes them again.
- **A 6502 slip:** `ROR MT0` sets Z from the shifted low byte, so a `BNE` meant for what is
  left of the high byte read the cell instead (`im_solid`).


## The headroom readout lied about late steps (2026-12-02)

- **The idle count measures time to the next blank, not time to the deadline.** A step
  that finishes inside the vertical blank counts 2 loops; one that runs past it counts
  until the following blank, nearly a full frame, and reads as lots spare. Every old run's
  worst was "28 cycles", which looked like a tight step, and was often a late one.
- **The fix is to time the step itself:** `steps.txt` (real time from the step's start to
  `frame_done`, and the gap to the next start). Measured that way, 34% of the comparison
  runs' steps took 3 or more frames (GAME.md "Headroom, measured").
- **DMA and interrupts cost about 35% of a step** on the default run (28.7K CPU cycles
  became 44.4K of real time), so the CPU's budget is about 38K a step, not 60K.
- **Two passes did work nothing needed:**
  - The arrow traps' boxes each re-walked every slot.
  - The web pass ran four cell divisions a slot in levels with no webs.
- **A blast's cost is mostly bookkeeping, not drawing:** keeping the original's solid
  order means walking every solid the level made, about 700. The 11 cells' rebuilds
  were only 7,300 of a 139,000-cycle step.

## A blast's cost was bookkeeping, and most of it could go (2026-12-02)

- **The solids list is borders first** (two entries a row down the whole level), then room
  by room, so a row range doesn't narrow it: a blast's three rows spanned nearly the
  whole list. Masks of 64-entry chunks by row pair and by column, ANDed, do narrow it
  (192 of 707 in the drop test). The two masks combine loosely, so one chunk in three held
  the blast's solids. The rest are walked at about 30 cycles an entry.
- **After a blast, re-checking every treasure and item for "loose" cost 54K**, more than the
  blast itself. Only things near the destroyed cells can change.
- **Three of the explosion's passes walked all ~100 things** every step it lasts, about 45
  cycles an entry before testing anything. A list of the things near the explosion, made
  once, keeps their order.
- **A thing at rest is a fixed point**: if a step changes nothing and nothing around it
  changes, the next step changes nothing either. A counter of "things around changed"
  (blocks moving, terrain) is enough to know when to step it again.
- **The per-type profiling marks were in the wrong place:** set before `en_load`, which set
  its own, so every unmarked type's step was counted as `en_load`.

## Where MARIA's time goes, and what could come off it (2026-12-02)

- **The background is most of it.** A playfield line costs about 213 colour clocks of
  background (`build/harness/gapscope.py`, 16 generated Mines levels, every camera
  column): a 5-byte header per palette run and 9 clocks per two-byte character, empty or
  not. That's about 9,400 CPU cycles a frame of the roughly 12,400 measured
  (SCROLLTEST.md). Sprites average about 18 clocks a line, and the HUD about 700 cycles a
  frame.
- **Empty characters cost as much as drawn ones.** The fork charges every character in a
  header 9 clocks. Only graphics in a DMA hole are cheap: 9 (or 3 for a direct object) once
  per object, then nothing. Characters in MARIA's RAM at `$4000` can never be in a hole.
- **Leaving out empty stretches of 2+ cells would cut the background by 30%:** 213 to 149
  clocks a line, about 5,600 CPU cycles a 30 Hz step. But the builder's bookkeeping
  (`edge_r`, `edge_l`, `bs_h`, the row shift) assumes one header per run in view.
- **The same stretches as headers into the hole cut it by 20%,** with the bookkeeping as
  it is: 170 clocks a line, about 3,800 a step (stretches of 3+). A 5-byte direct header
  at `$90xx` in a holey-16 zone costs 10 + 3 clocks whatever its width, and draws nothing.
  Banks 0-6's MARIA halves are zero there, so a player that doesn't skip holes draws
  nothing either; only the saving differs.
- **Run bytes:** 368 now (largest of the 16 levels); 486 with gaps of 3+. `RUNMAX` is
  576.
- **Built (GAME.md "Background gaps"):** over 100 levels the largest run table with gaps
  is 662 bytes, so `RUNMAX` went to 768 with a per-row fallback to plain runs. Measured
  with DMA on, late steps fell from 30.6% to 23.9%. Screenshots must be compared by step,
  not by frame: a faster cart is on a different step at the same frame.

## The fork's Souper mapper and AstroCart math unit, for this game (2026-12-02)

The MAME fork gained both (atari-0.289 be9e051b78d; the local build rebuilt; the full
regression and the default run's step times are identical on it).

- **Souper** (Rikki & Vikki's board) banks MARIA apart from the CPU, but gives her less
  than BankSet does here:
  - Souper: 8K fixed (the last bank's first half), two 2K character windows anywhere in
    512K, and the cart RAM, which is the CPU's own.
  - BankSet: 16K fixed, a 16K window, and 16K of RAM only she reads; the CPU keeps its
    own 16K.
  - The windows are 128 bytes of each of 16 lines of a 4K block, picked by writes to
    `$8001`/`$8002`. Changing them per zone would cost DLI work.
  - The fork's Souper board has no POKEY (other type bits are ignored), and the game
    needs one.
  - Not a fit as it stands; BankSet with one shared MARIA window image stays the plan.
- **The AstroCart math unit** (header bytes 59-61 "ACM", any board) would take the
  slow math off the CPU:
  - the scarab's flee (about 9K cycles a flee, a square root);
  - the bat's direction (up to 2K);
  - moveTo's divisors;
  - the range multiply in every random number;
  - the generator's ~5-6K random numbers a level.
  It isn't where the crowded scenes spend their time (the snakes' collision tests), so
  it wouldn't fix them. It also ties the game to hardware that has the unit: the
  AstroCart branch of MiSTer's core; the Pocket core and the flash cart would need it
  added. Worth an optional build only if the cores get it.

## The original's audio (2026-12-02)

- **Where it is:** not in `spelunky.gmk` (the game played it through a library, tsg1zzn's
  Super Sound System, from files beside the game). The game's own zip
  (`spelunky_1_1.zip`, the user's download) has a `sound` folder, unpacked to
  `build/source/game_1_1/sound` (git-ignored: under the "converted music only" rule the
  repo carries POKEY conversions only).
- **Music** (by George Buzinkai and Jonathan Perry): eight OGG Vorbis tracks at 44.1 kHz,
  stereo:

| track | seconds |
|---|---|
| cave (the Mines) | 96.0 |
| ice | 96.0 |
| temple | 56.7 |
| boss | 45.0 |
| title | 41.1 |
| credits | 36.1 |
| lush (the Jungle) | 17.5 |
| victory | 10.6 |

- **Effects:** 59 WAV files, made in SFXR (the readme). An SFXR effect is one oscillator
  (square, saw, sine or noise) with pitch slides, vibrato and a volume envelope, so it can
  be measured into POKEY frequency and volume steps instead of designed by ear. The
  Mines play about 25 of the 58 effects the code names (`playSound(global.snd...)`:
  sndHit 73 times, sndPickup 32, sndHurt 22, ...).
- **The licence:** the zip's COPYING.txt is the same Spelunky User License as the source
  zip's. The CREDITS file will name the composers and SFXR when converted audio goes in.

## The title song's online MIDI conversions miss the drums (2026-12-02)

The user tried online OGG-to-MIDI tools on the title song (`title.midi`,
`title_converted.midi`, copies in `build/source/music`) and heard a part missing.

- **What the conversions are:** one track each of overlapping notes (717 notes up to 13 at
  once; 2,449 up to 17), at the converters' default 120 bpm.
- **What they cover** (`build/harness/midicheck.py`: the audio's semitones every 23 ms
  against the notes, a note covering its own pitch, the next either side and its
  overtones): mid and high registers 83-90% of the sounding cells, the low register only
  52-58%. The pitches most often left unexplained are low: B2, C2, D2.
- **The missing part is a kick drum.** The low register has short hits that drop in pitch
  from about 139 Hz to 70-90 Hz within 0.1 s (a synth kick). They come in a pattern that
  repeats every 3.431 s. Audio-to-MIDI converters drop drums.
  - There's no noise percussion (snare, hi-hat): spectral flatness above 2 kHz never
    passes 0.3.
  - The steady bass (A1 under the A sections) is mostly in the conversions.
- **The tempo is 140 bpm,** not 120: the flux's autocorrelation peaks at 70/140, and the
  pattern is two 4/4 bars at 140 (3.429 s). The kicks fall on its sixteenths (beats 1.5,
  2, 4, then the next bar), so they can be taken from the audio onto a 140-bpm grid.
- **Using the conversions** would also need their notes requantised to 140 bpm and the
  overlapping notes split into three voices. The cave MIDI (by opaopa) has its drums as
  a separate track; the arrangement leaves them out for want of a channel.

## The title song's parts, from the audio (2026-12-02)

The user hears four parts: a keyboard melody, a violin and a synth in harmony, and drums
with a kick and a snare. The first arrangement lacked the violin and the snare, and its
harmony sounded noisy.

- **No note-exact source:** Spelunky Classic's music was made in PxTone. A fan's
  recreations (toastghostzone.neocities.org, `scmrecreations`) are offered as audio
  only. The PxTone archive they point to (Modland, George Buzinkai's folder) holds four
  other songs, not Spelunky's.
- **The snare:** at rows 8 and 24 of the 2-bar pattern (beat 3 of each bar) the 2-11 kHz
  band rises 2-3 dB in most patterns, and row 8 also around 120-250 Hz. It's a soft
  half-time snare under the sustained parts. Row 28 rises in about half the patterns
  (a fill, or the kick's).
- **The violin:** the conversions chop long notes (median 0.1-0.27 s).
  `build/harness/sustained.py` finds the audio's held pitches (a semitone staying a
  spectral peak 0.6 s or more):
  - a held chord a bar (1.71 s), mostly C# minor (C#4, G#4, C#5) alternating with A
    (A3, E4);
  - the melody's short notes D#5-G#5 above it.
- **The noise:** the first version's bass was POKEY distortion 6, period 5, a
  polynomial buzz.
- **Second arrangement** (`build/harness/titlearr2.py`, `title_arr2.mid`):
  - keyboard: the conversion's notes from C5;
  - violin: the held lines C4-B4 (the top of each held chord there), with a swelling
    envelope;
  - synth: the conversion's C3-B3 notes at velocity 55+, a pure tone;
  - no bass;
  - drums: the kick plus snares on beat 3.
  - It's for the user's ears: `build/sound/title_cart2.wav`.

## The title song's violin and synth, from the audio (2026-12-03)

The user, listening to the OGG again: there are two string parts. The violin plays eighth
notes; a second string part holds much longer notes; the background synth plays ascending
scales. **Correction to the section above:** its "violin" (the held chords from
`sustained.py`) is the long-note string part, not the violin. The eighth-note violin is
the more noticeable one.

- **The harmony, a bar each** (`build/harness/chroma.py`: energy per pitch class over a
  bar): intro C#m A C#m A (bars 1-4); a section C#m A C#m A F#m7 B C# C# (bars 5-12),
  played twice (13-20); an ending F#m7 B C# C# (21-24). 24 bars at 140 bpm (41.1 s, the
  OGG's length), then it loops. Bars 1-2 measure the same as 3-4, and 10 as 18 and 22, to
  the decibel: the song is built of repeated patterns.
- **The violin:** the chord's root on every eighth, low: C#4 over C#m and C#, A3 over A
  and F#m7, B3 over B. Seen two ways:
  - the online conversion (`title.midi`) has the root restarting on every eighth, under
    the synth's notes;
  - in the audio the root's octave pulses at the eighth rate (`build/harness/rate8.py`:
    each semitone's envelope over a bar, Fourier bin 8 = 8 eighths a bar, which needs no
    phase): A4 in the A bars and B4 in the B bars, the bar's loudest pitch both times.
    Over C#m, G#6 pulses with C#6, and G#6 is C#5's third harmonic, not C#6's.
- **The synth:** the chord's root, second, third and fifth on eighths, twice a bar
  (C#4 D#4 E4 G#4; A3 B3 C#4 E4; B3 C#4 D#4 F#4; C#4 D#4 E#4 G#4). It shows in the
  conversion and as the strongest onsets on the eighths (`build/harness/eighths.py`,
  +15-18 dB on the second note). v2's synth took the conversion's C3-B3 notes, which cut
  the figure's top off.
- **Not kept:** a faint pulse on the eighths across 1-3 kHz at one phase in most bars
  (-20 dB), likely a quiet shaker or the bow's noise.
- **Dead ends, measured:**
  - The 126 KB conversion (`title_converted.midi`) chops 73% of its notes to 0.1 s.
  - Onset maps of the raw mix are too busy to read.
  - The fan's recreation pages now return 404.
  - Attack-against-tail per eighth (`build/harness/pulse.py`) misses legato restrikes.
    Its first runs used 2048- and 4096-sample windows, 93 and 186 ms at the OGG's
    22,050 Hz, which smear eighths. Below about C4 a 1024-sample window has semitones
    with no FFT bin at all (B3 among them), so rows there in `fold.py`'s pictures are
    artifacts.
- **Third arrangement** (`build/harness/titlearr3.py`, `title_arr3.mid`): keyboard as v2
  (ch1), violin the roots in eighths with a bowed attack, envelope 6,8,8,7,7,6... (ch2),
  synth the four-note figure, softer (ch3), drums as v2. The held strings are left out:
  three POKEY voices. Every voice is pinned at 24 bars (`"bars": 24`). The music data
  shrank to 72 patterns (99 for v2), since the figures repeat. Bank 2 is 15,308 bytes. The
  6502 player matches the model on all 8,001 frames, and the cart's cave music on 714 of
  714. For the user's ears: `build/sound/title_cart3.wav`.
- **Tools:** `build/harness/specimg.py` (a semitone spectrogram, or `--onsets`, as a PNG
  with the grid), `envplot.py` (chosen semitones' envelopes) and `fold.py` (median over
  2-bar cycles, so the repeating parts stay and the melody washes out).

## The title song from an orchestral score (2026-12-03)

The user found a MIDI of the title "for concert orchestra"
(`spelunky-classic-title-theme-for-concert-orchestra.mid`, kept as
`build/source/music/title_orch.mid`): 39 tracks, a hand-made score.
`build/harness/orchbars.py` prints any of its tracks bar by bar on a sixteenth grid.

- **Its layout:**
  - tempo 60 bpm to tick 9,600 (a lead-in), 140 bpm from there, 76 bpm from tick 53,760
    (the ending);
  - bar 6 is a drum pickup; bars 7-30 are the original's 24 bars, chord for chord. The
    user's "start at about 22 seconds" is bar 7 (21.7 s).
- **The parts** (GM programs; the tracks have no names):
  - **Melody:** trumpet 1 (track 12) and violins 1 (34) at G#4-C#6, the register of the
    conversion's melody; flute 1 (0) an octave up. Dotted quarter, dotted quarter,
    quarter.
  - **The eighth notes** (the user's violin): oboes, clarinets and violas, 192 notes each,
    two notes alternating a bar: B4 C#5 over A, D#5 E5 over C#m. **Correction** to "The
    title song's violin and synth": the violin isn't the chord's root. The root's
    repeats in the conversion were the arpeggio's and the bass's notes.
  - **The arpeggio** (the synth): harp and marimba (tracks 25, 27; the piano, 33, both
    octaves) climb in eighths from the second eighth: D#3 E3 G#3 C#4 D#4 E4 G#4 over C#m,
    B2 C#3 E3 A3 B3 C#4 E4 over A. The original's strongest onsets were B3 and D#4, an
    octave up. The harp's B2 is also below an 8-bit POKEY channel at 64 kHz (AUDF 258).
  - **The held notes** (the long strings): horns, a note a bar (horn 1 C#4 or E4), and
    bassoons, cellos and basses under them.
  - **Drums:** the kit (track 23, channel 10) uses notes 65 and 72 (a high timbale and the
    long whistle on a GM kit: the user's "whistle") in most bars, and 36, 43 and 54 in
    four. The same pattern is also written as single-pitch parts: the bass drum (track 21,
    F5 on a melodic channel, heard as a pitched note), the snare (track 20, 77 on the kit)
    and a shaker in sixteenths (track 22, from bar 16).
  - The pattern repeats in two-bar pairs: kick on rows 0 6 8 14, then 0 6 7 8 12; snare
    on 8 14, then 8 12. Every fourth bar the snare fills rows 8, 9, 12, 13, 14 and 15.
    The audio's half-time snare (row 8) was the first of these.
- **The ending:** bars 29-30 hold C# at a slower tempo. The original's 23-24 repeat 11-12
  (they measure the same) before the loop, so the arrangement uses the score's 17-18
  there.
- **Fourth arrangement** (`build/harness/titlearr4.py`, `title_arr4.mid`):
  - parts: violins 1 (ch1); oboe 1 (ch2); the harp up an octave (ch3); horn 1 (ch4);
  - drums: track 21 as the kick, track 20 as the snare. Where both fall on a row, a new
    drum, `kicksnare` (`tools/sfxconv.py` `DRUMS`: the kick's two thump frames, then the
    snare's noise), since TIA 1 plays one at a time: 60 kicks, 24 snares, 48 both.
  - `kicksnare` is TIA 1's id 36, so the thump, the caveman's death and the explosion
    became 37-39 (`src/sfxids.asm`, by name everywhere).
- **The sequencer's rule changed:** a drum used to start only if no higher id played on
  TIA 1, so a snare after a kick-snare a sixteenth earlier (8 frames against 6.4) was
  dropped, in every fill. Now a drum cuts the drum before it and only an effect (id 37+)
  keeps it out (`dr_row`).
- **`drumcheck.py`** now recognises a drum by its first two frames (the kick and the
  kick-snare share the first; so did the hi-hats).
- **Checked on the cart:**
  - the title: 1,179 of 1,179 frames on all four channels the model's; 60 of 60 drum hits
    on their frames;
  - play: the cave's music the model's except one held frame, a step more than four
    frames late (the ring ran dry: everything after matches a frame later). It's a
    different level from earlier runs: the title's code changed, so RANDOM is read at
    another moment.

The user approved this arrangement the same day ("much better, that works about right"). The
shaker (track 22) stays out.

## The fast row test reaches one cell down, not two (2026-12-03)

- `eline_h`'s fast path reads a 3 x 3 neighbourhood of cells around the slot's base cell
  (`NB`, indexed through `DN`/`DN3`). A row offset plus the slot's y within its cell
  (`EYF32` - 32, 0-15) of 32 or more is two cells down, and `DN3` clamps it to one cell
  down: the test reads the wrong cell. So a row 17 below the slot works only while the
  slot's y is under 15 into its cell.
- It showed in the damsel's isCollisionBottom(2) (row y + 9 = slot row 17): at y 375 over
  a floor at 384 the cart saw air, and her stun counter stepped a step late. Her rest y
  (376) never meets it; a bounce through 375 does. She uses `elh_slow` (cell by pixel,
  push blocks too) for that row now.
- Rows up to 16 are safe (16 + 15 = 31). The giant spider's tests go through `elh_slow`
  already (`EBIG`). Any new test of row 17 or more must use `elh_slow` too.
- Found with `playerlog.lua`'s `DBGW=1` (each row test's row and base while her slot
  runs) against the reference's `dmytrace.py` (her y when her counter stepped).

## Gravity's tenths overflowed past 12.7 (2026-12-03)

- `vgrav` (the fixed bank's gravity for enemies, things and the player) adds the step in
  tenths in a signed byte: |yVel| * 10 + the step. From 12.2 up the sum passes 127 and
  reads as negative, so a fall of 13.2 became a rise of about 13. A rock thrown down
  by two blast steps (yVel 12.6) showed it (`rockbomb`): the original caps it at 8 the
  next step; the cart sent it back up 13 pixels.
- `rockbomb` had differed since it was written (a pixel of x from step 137). That was a
  second fault hiding this one: `ex_damsel` read `TITEM` with a moved entry's bit 7
  set (past the table), and where that byte had bit 2 it drew a random number for a
  "damsel" that was a rock. With that gone (the damsel's step 5), the rock's blast
  numbers matched and the overflow showed.
- `vgrav` now takes |yVel| of 12 or more apart: falling, straight to the cap (as the sum
  would have; items' 8 and the player's clamp come after); rising, + the step in 8.8.
  `rockbomb` matches every step. 56 bytes of the fixed bank (code to $FF3A).
- Found with `DBGW=1 DBGWT=24` (the rock's yVel writes with the PC: `en_grav` wrote -13)
  and `dmytrace.py` with `DMOBJ=oRock DMTR=yVel,xVel`.

## Particles: what the first look found (2026-12-03)

- **A drop that hangs in the air is the original's.** rand(1,6) * 0.1 gives grav 0.1 for
  one blood drop in six; with yVel -1.7 it rises for 17 steps and drifts at about a
  pixel a step. It looked stuck in a contact sheet; `DZLOG=1` showed its numbers.
- **Lua reads of the CPU's bank RAM at `frame_done` are not always the CPU's.** About
  one step in three, `DZLOG`'s reads of $7F00-$7FCD came back $FF in every byte while
  the steps on both sides were sane. A write tap on $7F00-$7F07 (`DZLOG=2`) saw no write
  of $FF at all, so these are reads that missed, not the cart's state (the comparison
  logs read console RAM and the slot tables, and never showed it).
- **A wall is met one pixel further out than it looks.** With bounds -4 .. 4,
  isCollisionLeft(1) tests x - 5 and isCollisionTop(1) y - 5, so moveTo, going left or
  up, stops with that point just inside the wall: x (or y) = the cell's start + 20.
  The first build put it at + 21, one pixel short, so the bounce tests never saw the
  wall: a drop stayed pinned against a left wall with xVel -3.05 for 25 steps (the
  log showed x 373.00 every step). Right and down were right (x + 4, y + 4: the cell's
  start - 4).
- **The side tests come free from the moves.** After that fix, the side a particle
  moves to is solid exactly when its move was stopped, so the wall, floor and ceiling
  tests reuse the two moves' results (two map tests a particle instead of six; a wall
  on the side it isn't moving to is missed). A step with two particles went from
  3,018 to 1,453 cycles (CPU time, `--nodma`); drawing one costs about 300-450.
- **`--prof` no longer fits the fixed bank** (74 marked lines, about 185 bytes, against
  72 free): it failed before the particles too. `SPL_PROFBANKED=1` builds a `--prof`
  cart with the fixed bank's marks left out, keeping the banked ones (the particles'
  80 step, 81 draw).
- **The palettes have no red.** The original's blood is (192, 0, 0) on a (64, 0, 0)
  to (255, 64, 64) ramp; the closest of the six sprite palettes is an orange-brown, and
  the HUD's heart is grey for the same reason. A red would have to come from the
  palettes' grouping (`area.Sprites`), at some other sprite's expense. (Done the same
  day: "Making room for a red" below.)

## Making room for a red (2026-12-03)

- **The fork's NTSC table has no strong red.** The reddest mid colours are $34
  (130, 42, 13), a brick red, and $44 (131, 32, 60), which leans to purple.
  `nearest7800((192, 0, 0))` gives $34. On the Pocket's RGB palette it may look
  different (not checked).
- **The cheapest place for it isn't the useful one.** Fixed in P3 (spiders, push
  blocks, chests), the red costs 107 a pixel against 219 in P5. But P3's brightest is a
  mid grey ($06), so the HUD's heart couldn't use it: the digits are drawn in colour 3,
  and the chooser stayed on the grey palette. The rule now takes the cheapest group
  among those that keep a white (P5: $34, $08, $0D).
- **A dead end on the way:** with the red in P5, the HUD's bomb icon turned red-brown.
  Its dark grey body (about 64, 64, 64) is about as near to $34 as to $08 in plain RGB
  distance. Adding twice the chroma difference to the distance keeps greys grey; the
  bomb moved to P6 ($03 body).
- **The grey sprites barely change:** P3 lost $04, then (with the red in P5 instead)
  P5 lost a grey step. In the snapshots webs, bones and push blocks read the same.

## The shopkeeper's first comparisons (2026-12-03)

- **His name costs a random number.** The original's IDLE step, when not yet welcomed and
  with the player in his room's cell (`scrGetRoomX`/`scrGetRoomY`: columns of 160 and
  rows of 128 from 16), sets "WELCOME TO <name>'S ... SHOP!". `scrGetName` is
  `rand(1,32)` from his own stream, so his stream runs one number ahead of a cart that
  has no message yet. Every later draw (the bullets, the patrol's `rand(20,50)`) was then
  one off: the twin's patrols lasted 50, 40, 50 steps and the cart's 38, 27, 39. The
  cart now makes the draw and keeps the number in `SKWEL` ($7FDE; 0 = not welcomed yet),
  ready for the HUD-row message. Every Mines shop draws it (only the Ankh shop doesn't,
  and the Mines have none). Found with `build/harness/rngwho.py`: it stacks the twin's
  events and scripts and prints the stack at each draw from one stream (here:
  `oShopkeeper step > scrGetName > rand`).
- **A sign test on another routine's flags.** `sk_xv` (xVel from tenths) stored A twice
  and then branched on `BPL`. Stores don't set flags, so the sign came from whatever ran
  before; in `sk_walk` that was `LDX EK`, slot 0, "plus". Walking left at -1.5 ($F1)
  became +24.1, negated to -24.1: he jumped 16 pixels into the wall (222 to 206 in one
  step). The first patrols walked right, so it showed only on the first left walk. A
  `CMP #0` before the branch fixes it.
- **The twin never deactivated anything.** Its view followed the player but
  `view_enabled` was 0, so oLevel's step skipped the whole `if (view_enabled)` block:
  the deactivation outside the view +-96 and the screen shake. The enemies matched
  anyway because their own steps test the view. The damsel's IDLE counter doesn't: in
  the twin she counted down from 200 at (600,344) while the cart's slot sat inactive.
  Found with `build/harness/viewen.py`, `deactcount.py`, `dmwho.py`.
  - **Turning it on (`SPL_VIEWEN=1`) was made opt-in at first** (it was the default for
    a run, then opt-in; since "Off-screen, as the original" below it is the default again,
    `SPL_VIEWOFF=1` the old twin). The full regression with it on
    (`build/runs/fullreg_shop.txt` against `fullreg_red.txt`) showed what the old twin
    had hidden (27 runs' summaries changed):
    - **the screen shake:** oLevel's `view_yview += 3` after a blast fails in the twin
      (the view is an array there; GML reads it as element 0), so 4 bomb runs (dmbomb,
      jarbomb, rockbomb, gemfree) stopped. The cart has no shake at all, and in the
      original it moves the view, the activation region and the enemies' view tests;
    - **solids are deactivated too** (oLevel reactivates only characters, ropes,
      explosions and a few others): a jar or skull whose box meets the region while the
      floor under it doesn't falls a pixel, then leaves the region itself (jar
      440,362 -> 363 at step 2 in skull1, skull2, crate1 and others);
    - **a bomb outside the region** is deactivated in the original: the cart's goes on
      (`a494,244` from step 204 in two runs; the twin's log lists only active
      instances, so whether it freezes or just isn't logged is not yet checked).
  - Until the cart models these (and the twin's shake works), the twin keeps the old
    default, so the damsel's counter out of view is the one known twin gap: the cart's
    (inactive out of view, like the original's) is right.
- **The damsel takes the level's first step wherever she is.** She is made before oLevel
  (`build/harness/order0.py` lists what is), so her step runs before the first
  deactivation: 200 becomes 199 at step 0, then she stops. `en_activate` keeps her active
  on step 0, as it does skulls and jars.
- `SPL_EDBG=1` adds each enemy's counter and stream state (`c`, `r`) to both logs
  (`tools/playertwin.py`, `tools/playerlog.lua`), so playercmp compares them too.
- Result: seed 17 level 2, start 236,120, script `20:-;2:l;6:a;170:-` (whipped, he
  fires, the player dies, he patrols): with `SPL_VIEWEN=1` everything matches on all 197
  steps, the damsel's counter and his stream included. Without it, everything but the
  damsel's counter (the twin's, out of view, keeps counting).
- **The full regression** with these fixes and the twin at its default
  (`build/runs/fullreg_shop2.txt`) is the same as `fullreg_red.txt` but for one line: the
  battery's `default` run compares 237 steps, not 238. Its cart log stops a step early
  (the Lua exits once the script runs out, before the last step's line is written); the
  237 steps match as before. Checkpoint `build/KEEP_shop1`.

## The screen shake: what the original does, and Triangulum's jolt (2026-12-03)

The user pointed at Triangulum Privateer's jolt (its FINDINGS "A one-line jolt of the whole
picture" and "The order fix, the nearest hit and the jolt, built", from Tomcat's `$EE87`):
the blank DLL entries above and below the picture trade lines, so the picture moves by
whole lines with no rebuild, four stores when it changes.

- **The original's shake is a camera move, not a picture move.** oLevel's step, while
  `global.shake` > 0: `view_yview` -= 3 or += 3, alternating by `global.shakeToggle`
  (+3 also whenever the view is at the room's top), one a step, and `view_vborder` 0
  within 96 of the room's top or foot. The toggle is cleared only at a new game
  (`scrClearGlobals`) and carries over from shake to shake. The view shows 3 other lines
  of the room; the HUD, drawn at the view's corner, stays put. An odd count (an
  explosion's `scrShake(5)`) ends 3 pixels up, and the view stays there until the follow
  moves it (the next odd shake starts +3 and takes it back).
- **It is logic too:** the moved view is the activation region (oLevel's deactivation,
  right after) and every view test of that step (the enemies', the items').
- **In the Mines:** explosions 5 steps; the idol's boulder trap 20 and its thump 10
  (oPlayer1 lines 1532, 1550); Kali's altar 10 (a sacrifice: oEnemy, oDamsel,
  oSacAltarLeft). Others (Olmec, trap blocks, barrier emitters) are later areas'.
- **The cart already has the route:** looking up or down (`pl_look`) moves `OVY` 4 a step
  and the screen's camera with it, through the normal fine scroll (the zone heights,
  `FINE`) and row steps. A shake is the same move, 3 a step, so it needs no new display
  code, and the logic (`OVY`) and the picture both stay the original's, the 3-pixel
  leftover included.
- **The jolt for Spelunky, weighed:**
  - it moves the picture, not the view: no new lines at one edge, a blank band at the
    other;
  - the HUD sits right on the playfield (rasters 41-56 and 57-232); the blanks are above
    the HUD and below the playfield, so the HUD would shake with it;
  - 3 lines either way leave the 192-line safe area (rasters 41-232);
  - it is cheaper: no row step when the shake crosses a row boundary (a fine scroll
    within a row is already cheap).
  So it is the fallback if the camera route makes blast steps too slow, not the first
  choice.
- **The twin's shake** fails on `view_yview += 3`: GML reads a bare array name as its
  element 0, gmrun doesn't yet.

## Off-screen, as the original: the shake and oLevel's deactivation, built (2026-12-03)

The user: "yes build it in now, then back to the shopkeeper." (After the jolt was
weighed: the camera route was built, as the section above recommends.)

- **The shake** (`lv_shake`, bank 4): `SHAKE` ($7F8B) is set to 5 where a bomb's alarm
  makes an explosion (its create's `scrShake(5)`, bank 1). Each step, at oLevel's place
  (the start of `en_step`, after the player's step), OVY and the screen's camera CY move
  3 (+ with `SHTOG` or at the room's top, else -), and the count drops. During a shake,
  the original view's follow (`camera`) uses border 0 (`OVB`/`OVD`/`OVS`) with the
  player within 96 of the room's top or foot. `SHTOG` lasts the whole game ($5FFF);
  `game_new` clears it (and `SKCRIME`, the shopkeeper's pending item). dmbomb and cvbomb
  match every step with the twin's shake.
- **The twin's shake:** gmrun now reads and writes a bare array name as its element 0
  (`view_yview += 3`), and the twin's follow honours `view_vborder`.
- **RAM: three overlaps found on the way, all fixed:**
  - `WRP` ($7FD3) is a 28-byte table, to $7FEE (a row pair's web and trap bits), not a
    byte. The shopkeeper's bytes put there this morning (`SKANG`, `SKBUL`, the bullet
    box, `SKWEL`, $7FD4-$7FDE) were inside it: each corrupted the web and trap flags, and
    `wb_init` wiped them at the level's start. The first try at the shake's bytes
    ($7FE0-$7FE5) was inside it too (found when a snake moved at step 0: `OVS` read 0).
  - The explosion's near list (`XNLL`/`XNLH`/`XNLI`, $7FA0-$7FCF) overlapped the
    particles' tables ($7F9C-$7FCF): a particle made during a blast's pass could change
    the list. Both are in use in the same steps.
  - On a preloaded-level cart (every comparison's `--fixed`), the shell copies bank 3's
    image over all of $6000-$7FFF after `sh_clear`, so nothing there survives a level
    there, and per-level values must be set after the load.
  - **Now:** `GEXT` ($7F50-$7F8F, the generator's 20 extras: free once the level is
    built) holds the near list ($7F50-$7F7F) and the shopkeeper's and the shake's bytes
    ($7F80-$7F8F), set at each level's start in `xm_build` (bank 4, after the load).
    `SHTOG` is at $5FFF, above the RAM tables (4,060 bytes): the build now checks they
    end below $5FF8. The cell range is at $7FFB-$7FFE, `NBT0` $7FFF, `LVOY` $7FF0 (the
    generator's trace byte, written only while a level is made). Free $7Fxx bytes in
    play are now none; the next ones should come from the RAM tables' 28 spare bytes or
    a measured gap.
  - Found with `build/harness/peek/wtap.lua` (a write tap naming the PC and `CURBANK`)
    and the symbol file, which now lists banks 1 and 4 too (`b1.`, `b4.`).
- **The activation, exact** (`lv_step`, bank 4: `en_activate` moved out of the fixed
  bank, which went from $FF72 to $FE68, 280 bytes free): a slot is active if its box
  meets VX-96 .. VX+416 by OVY-96 .. OVY+336, the box GM's: the sprite's bounding box,
  right and bottom exclusive (`ETAX`/`ETAY`/`ETAR`/`ETAB`, measured by
  `build/harness/actbox.py`). The old test assumed a 16 x 16 box at the left and top
  edges, so an arrow (8 x 5) stayed active 12 pixels too far.
- **Deactivated solids, webs, spikes and ladders:** the things' neighbourhood cache (`NB`,
  filled by `ebase`) reads a cell outside the region as empty (`nb_edge`, bank 4, from the
  fixed bank's `nb_fill` only when the base cell is on the edge). The region's cells
  (`ACLO`..`ARHI`) are set each step; the level's first step and its start use every
  cell (the original's things made before oLevel step before its first deactivation).
- **The arrow traps:** each step, `TTF` bit 4 marks a trigger box (`oArrowTrapTest`) out of
  the region (it can't be met) and bit 3 a trap out of it: a box met then goes without
  firing (GM8's `with trapID` does nothing for a deactivated trap), and the trap stays
  unfired, so a blast still drops its arrow. dm2's arrow at 494,244 (step 204) is gone:
  dm2 matches.
- **A thing whose floor is outside the region:** when OVY changes, the row above the
  region's foot joins the loose re-check (`BRX0`..`BRY1`, `TRCHK`), and a rock, skull or
  jar there with its floor outside becomes a slot and falls a pixel, as the original's.
  Only the foot can take a floor away (a side edge always leaves part of the support
  cell inside).
- **Still not the original's (known):** its timing at the edge. The original's level
  objects (made before oLevel) step before each step's oLevel, so with the previous
  step's activity and floors; things made in play (bombs, arrows, explosions) step after
  it, with this step's (and only if active at both). The cart uses this step's for all.
  So a jar at the foot falls 2 steps late (crate1, skull1, skull2: J440 362 -> 363 at
  step 4, not 2), and jars at the edge while the camera scrolls rise and fall a pixel
  on other steps than the original's (batlr, spfall, spwalk, dmarrow's skull). All are
  96 pixels or more off the screen. Fixing it means two activity results a slot (the
  previous step's for level objects) and the cell range likewise: a change to the step
  loop, not made.
- **The twin's view is on by default now** (`SPL_VIEWOFF=1`: the old twin, which never
  deactivated anything).
- **The cost, measured** (real step time against `KEEP_shop1`, `build/harness/
  headroom.py` on the same three runs, the checkpoint run from a scratch copy that links
  `build/gmk` and the toolkit): the first build lost 2,500-4,300 cycles a step (four
  16-bit tests a slot, and the cell range, the traps' pass and the neighbourhood's reset
  every step). After the high-byte test and the "view moved" gate it is faster than the
  checkpoint on all three medians and on a moving view (lookdn: -245 a step on
  average). The foot's re-check waits a step while a blast's cells are pending, so the
  two never make one rectangle over both.
- **`--prof` builds don't fit bank 1** (16,453 bytes with the marks) since the
  shopkeeper's hooks filled it: use `steps.txt` for timing until bank 1 has room.

## The shotgun as an item, and what testing it turned up (2026-12-03)

- **Testing a drop needs him dead or stunned:** in all 80 level-2 seeds scanned
  (`build/harness/shopopen.py`) the shop's template puts him at the door under a
  one-tile ceiling, so he can't be stomped there. A bomb *dropped* next to him (down
  held 4 steps, then down + button 2; one step of it throws) kills him: seed 17 level 2,
  `--start 240,120 --script "20:-;5:d;1:da;180:-"`.
- **His anger at a bomb** (oBomb's step, line 52) was needed first: an armed bomb in the
  shop's room (room path 4 or 5: in the Mines only the shop's) within 96 of him
  (`distance_to_object`) makes him attack, thiefLevel + 2 (+ 3 if a thief). Brought
  forward from step 3 (`sk_bomb`, bank 3 entry 63, called after every bomb's step; the
  shop's room is his start room, `SKROOM` = `EN0RL`).
- **Enemies burn after a blast** (oEnemy's step, line 120, in its view test, before the
  enemy's own step): `burning` 50, each step `rand(1,5)` and on a 1 a flame at
  (x + rand(0, sprite_width), y + rand(0, sprite_height)), all from the enemy's own
  stream. The cart had none, so a dead shopkeeper's nuggets (`rand(1,4)`, in the step
  after the blast) came out 4, not 2. A blast kills every Mines enemy (30 against at
  most 20 hp), and only cavemen and the shopkeeper leave bodies, so the counter is
  `EAL1` for those two (`EBURN`; the shopkeeper's only with hp <= 0: alive, `EAL1` is his
  firing). `en_burn`, bank 4 entry 63.
- **A dead enemy's hp wrapped:** an explosion lasts 13 steps and takes 30 hp each step an
  enemy is in it; the cart's signed byte went -10, -40, ... -100, then +126. A positive hp
  on a dead body stopped its burning (and could have stood him up again: STUNNED with
  hp > 0 goes back to ATTACK). It now stops at -128, as the damsel's does.
- **`im_make` returned carry set on success** (its last subtraction's), so the first
  `sk_gun` read "no slot free" and the gun kept no speed. It now clears carry when it
  makes the slot.
- ~~A trap: the start table isn't 32 bytes a field.~~ **Corrected the same day:** in game
  builds the start tables (`EN0T` .. `EN0PG`) are in the level block's fixed layout
  (`levelbuild.LEVEL_LAYOUT`, `ENMAX` each: `EN0F` $51C7, `EN0RL` $51E7, `EN0RH` $5207),
  so every slot has its byte. The variable-length tables are the scroll test's
  (`stbuild`'s `tab()` path). The burn counter's move to `EAL1` stands (it works), but
  the reason given was wrong.
- **The blast's items:** `ex_items` reaches only things in the level's list (still, or
  moved with their slot linked), so the gun (and a crate's contents, made by `im_make`
  with no entry) were never thrown. `ex_guns` throws gun slots; a crate's bags and boxes
  are still missed (not yet).
- **Bank 1 was full** (15 bytes): the arrow traps' box builder (`tt_build` .. `tt_solid`,
  once a level) moved to bank 4 (entry 60) with its own copy of the grid's row tables
  (`MGRL`/`MGRH`); bank 1 has 339 bytes free now (16,045 used).
- **Result:** the drop, its speeds, the blast's throw, the nuggets, the burning and his
  stream match the original to the last step; his bouncing body is a pixel higher for
  5 steps (182-186), and a jar at the region's foot sinks a step early (the edge
  timing). Not yet seen in a comparison: him taking the gun back (he needs to be stunned
  and alive: every stun reachable here kills him) and the player carrying or throwing it
  (he shoots the player first).

## Selling, theft and crime: step 3 (2026-12-03)

The user's choice: only the goods the cart has as items (bomb bags, rope piles, bomb boxes,
the shotgun) are sold now; the shops' equipment waits for its own step.

- **For sale** is bit 7 of a goods slot's `EFACE` (bags, piles, boxes and the gun don't use
  `EFACE`; `en_new` clears it). The shop's still goods became pickable (`IGO`); picked up
  while the shop deals (not angered, no crime, a shopkeeper about: `im_shopok`) they are
  for sale, and touch doesn't take them (`im_bags`). Anger (`im_free`) clears every bit.
- **The pay key** (`K_P`, KPRS bit 7: up + button 2 holding goods for sale; a free item
  is still thrown) runs `sk_pay` (bank 4): cost = base + a tenth of it a level past 2
  (BCD: bag 2,500, pile 2,500, box 10,000, shotgun 15,000); short of money, let go; else
  paid and `scrStealItem` (a bag 3 bombs, a box 12, a pile 3 ropes, gone; the shotgun
  free, still held). The twin maps the same press to `payPressed`.
- **FOLLOW's speed** is `dist / 16 * 1.5`, minus the friction's 0.1. In doubles 1.5 - 0.1
  is just under 1.4, so moveTo's `round(1 / frac)` is 3, where the cart's 8.8 value gave
  2 (one pixel off at step 32). At a whole distance (always, with the player level with
  him) the speed now comes from a build-time table (`SKFVL`/`SKFVH`, d = 12 .. 31) made
  in doubles and matched to `RINV`, and `cv_fric` skips that step's friction (`ECXS`
  $81). Other distances use an 8.8 square root (`sk_sqrt`, bank 4).
- **Theft:** the player out of the shop's room holding goods for sale (oPlayer1 line
  816: `sk_theft`, first in `im_use`), or goods for sale out of it (oItem line 63:
  `sk_goods`, from `hv_step`): `scrShopkeeperAnger(0)` (`sk_anger`, bank 4: not dead,
  not angered: ATTACK, thiefLevel + 2, + 3 a thief already). A shop wall destroyed by a
  blast (`GFLG` bit 1, `ex_solid`): the same, a vandal.
- **Crime across levels:** a murderer or thief at a level's start meets a shopkeeper at
  the exit (`sk_exitman`, bank 4: the logic map's bit 8; made after the level's
  enemies, PATROL, his stream `lfsr_seed(slot)`, his room no shop), and the shop's goods
  are free (`im_free` from `en_einit`). The thief level drops by one at each exit. The
  level builder leaves the twin's exit shopkeeper out of the preloaded test levels, so
  the comparisons run the cart's own code.
- **Test hooks** (both sides): `SPL_MONEY` (a new game's money), `SPL_CRIME` (a thief
  level, `m` first for a murderer).
- **Bugs met on the way:** `sk_gnum` (the goods' number, split out of `sk_pay`) branched
  to the caller's label for a bag or a pile and returned into the pay twice (5,000
  spent, 6 bombs); `im_conv`'s early exit went out of range; bank 3 overflowed twice
  (its code may only run $A400 .. $BFFF: below are the test carts' preloaded level):
  `sk_pay` and `sk_sqrt` moved to bank 4.
- **Results:** idle, whipped, bombed, bought, too poor, stolen, a thief's level start
  and the exit shopkeeper attacking all match the original (`fullreg.sh`'s shop and
  crime runs), but the exit shopkeeper's jump falls a pixel low for 5 steps (doubles
  noise in a -rand(7,8) jump) and the bombed run's two known small differences.
- **Not yet:** the shop's messages (step 4); the posters on the shop's back wall for a
  wanted player (`bgWanted`); goods made free when the shopkeeper dies unangered (a
  crush); the nearest shopkeeper (not the first) angered when there are two; the
  equipment for sale.

## The messages in the HUD row: step 4 (2026-12-03)

The user's choice: the original's two-line messages (`oGame.message`, `message2`,
`messageTimer`) are text in the HUD row.

- **The display:** while a message shows (`MSGS`, the timer copied before its countdown),
  the built set's DLL gets two 8-line zones for the HUD row ($87 to `MSGL1` $1918, $07 to
  `MSGL2` $1924), each list a 320A character header over its 40-byte buffer (`MSGB1`
  $18A8, `MSGB2` $18D4). The font is the title's `sFontSmall` at $D0. The HUD's DLI sets
  CHARBASE $D0, CTRL $43, palette 6 white and palette 7 yellow, and arms the way back.
  The way back sets CHARBASE $40 at once, then CTRL and the two palettes after two
  WSYNCs, at the playfield's first line. Each set keeps whether it was built with a
  message (`DLMA`/`DLMB`), and the flip copies that to `NMSG` for the DLI.
- **The DLL cache** was keyed on `FINE` alone, so a message that came up with the view
  still showed nothing. The key is now `FINE | $80` while a message shows.
- **The timer:** the original counts `messageTimer` down in oGame's step before the
  player moves. The cart counted it after, and every message ended a step late. The
  countdown now runs before `PDONE`.
- **The texts** (`MESSAGES` in `tools/stbuild.py`, streams in bank 4): the welcome
  (`WELCOME TO <name>'S <shop>!`), the price (`<goods> FOR $<cost>.`, line 2 the pay
  key; the user's mapping replaces the original's "PRESS <key> TO PURCHASE"), the anger
  (thief, vandal, terrorist, crimes), too poor, the four "YOU GOT", and the level's
  feelings (dark, snakes). The log has a `g<timer>:<line 1>|<line 2>` field and
  `playercmp.py` compares it ("messages match every step").
- **A hang, found by the user (fixed):** the game froze while the player fell or jumped
  over a few rows, but never when the view was moved by looking up or down. The main loop
  was waiting in `idl1` for `FRAMEC`, which the HUD's DLI counts, and it never moved
  again. The cause was `$41`, which marked the message's way back in `DLIV`. The bottom
  zone's CHARBASE is `$50 - FINE`, so at `FINE` = 15 the bottom DLI's value is also
  `$41`. That DLI then took the way back and stored `DLIS` (`$41`) again, so every later
  NMI did the same and the HUD's DLI never ran. Looking up or down moves the view two
  lines a frame and never lands on an odd `FINE`; a fall moves it by odd amounts. The
  token is now `$80` (tested with `BPL`), which no CHARBASE can be. Found with
  `build/harness/peek/hangpc.lua` (playerlog, plus the PC each frame), from the
  regression's rockbomb and scar3 runs, which had timed out the same way.
- **Lesson:** a sentinel in a byte that holds a hardware value must be outside every
  value that byte can take, computed ones included.
- **"YOU GOT" on touch too:** the original also posts "YOU GOT 3 MORE BOMBS!", "12 MORE
  BOMBS!" and "3 MORE ROPES!" (timer 120) when a free bag, box or pile is picked up by
  touch (oPlayer1 lines 2291-2337), not only when goods are bought. The regression showed
  it (shopwhip, shopbomb: the freed goods; crate1: a crate's rope pile). `im_bags` (bank 2)
  now calls `msg_show`.
- **The whip's sound while dead (the user's report, fixed):** the cart plays the whip
  sound as the attack is pressed (`pl_attack`), but the original plays it when the attack
  animation passes frame 4 (oPlayer1 lines 696-750). Dead or stunned, line 2019 stops the
  whipping in the same step, so the original never plays it then. The cart's sound is now
  skipped while `DEAD` or `STUNNED`.
- **Results:** the full regression (`build/runs/fullreg_fix.txt`, then the three reruns)
  matches the step-3 baseline (`fullreg_shop4.txt`) everywhere, and the messages match
  in every run. The hang runs (rockbomb, scar3, the generated level at cartseed $1234)
  now finish. Checkpoint `build/KEEP_msg`.

## A thrown arrow hit the thrower (2026-12-03)

The user: throwing a dart (a trap's arrow, picked up) always hit the player.

- **The original** makes every thrown or put-down item `safe` for 10 steps
  (scrUseItem line 606: `safe = true`, `alarm[2] = 10`, whose event clears it). An arrow
  hurts the player only when it isn't safe (oPlayer1 line 1789). Fast rocks (line 1814)
  and the damsel's hit (oItem line 425) read the flag too.
- **The cart** kept `safe` (`ESTAT` bit 0) only for bombs. Only `pl_bomb` set it, and only
  the bomb's own `ECNT` cleared it. `im_throw` never set it. A thrown arrow starts 8 px
  a step inside the player's box, so the arrow check (`pla_end`, which does test bit 0)
  hit the player at once.
- **The fix:** `im_throw` (bank 2) sets bit 0 and a count of 10 in `ESTAT` bits 1-4, for
  things only (types 16 and up), not the damsel. An enemy's and the damsel's `ESTAT` is
  their status. The first build set the bits on a carried caveman too, so his stunned 98
  read 117 after the throw. The regression's carry runs caught it. `en_anim` (bank 1) runs once a
  step over the active slots, as the original's alarms do. It counts the bits down and
  clears bit 0 at 0, skipping the damsel and HELP. Items use only bits 5-7 otherwise
  (the arrow's stuck and flown, treasure at rest, new this step).
- **Test** (`fullreg.sh` arrthrow; level 1 seed 79191):
  `--start 432,104 --script "30:-;30:l;6:-;6:d;1:dj;5:-;1:ra;15:-;6:d;1:dj;5:-;1:a;30:-"`.
  The player falls past the trap's line, the arrow misses and comes to rest at
  (342,172). The player walks over, throws away the crate lying there, picks up the arrow
  and throws it. Life stays 4 and the arrow's flight matches on every step. The only
  differences are the known edge timing: the jar 1 px, a snake active a step early.
- **Regression:** `fullreg_safe.txt` with the carry runs rerun after the fix: the same as
  before (`fullreg_spider.txt`) apart from the new arrthrow run. Checkpoint
  `build/KEEP_safe`.
- **Not changed then:** the damsel's own check (`dm_struck`, bank 3) still treated only a
  bomb as safe. It mattered only when the player holds the damsel and throws something at
  her. *Fixed 2026-12-04 with the parlour: any thing's bit 0 counts.*

## The kissing parlour: step 5a (2026-12-04)

- **Where the art went.** The window block (`$A0`, the damsel's other frames) had 8 free
  columns and the RAM block (`$60`) 10. The level's characters in MARIA's RAM block `$40`
  use 2 bytes each, at most 60 characters in 100 levels, so the block's upper columns were
  free. The kiss (six distinct frames a facing) and the heart take 28 columns there,
  copied from bank 4 at each level's start, after the shell's unpacking.
- **First placement, corrected:** the art first went in the top columns ($E4-$FF). The
  rising heart then drew junk above itself: an object straddling two zones reads up to
  15 pages past its block, here `$50-$5E`, and columns $D6 on of those pages hold the
  level's character map (`MAPW` $50D6), the same reason the RAM block stops at column 214
  (`RAM_COLS`). The art now ends at column $D5 (`area.KZ_END`); the snapshots are clean.
- **Lesson:** before placing graphics in a block, check what the 15 pages above it hold in
  the same columns, not only the block itself.
- **The test carts' level:** carts built from a preloaded level started with `GLV` 1
  whatever `--level` was (`--genlevel` defaulted to 1). The first kiss test priced a level-2
  kiss at 5,000 (the original: 10,000). `playercmp` now passes `--genlevel` with the level.
  The shop tests on level 2 were unaffected (no price change below level 3).
- **The logger:** `playerlog.lua` reads her frame count from its own `DMNF` copy; without
  the kiss's 10 the cart's log showed frame 0 all through the kiss while the original's
  counted 0-9. Added.
- **Her hit by a thrown thing** now honours any thing's `safe`, as oItem line 425 does
  (`dm_struck`: `CMP #ET_BOMB / BCC`), closing the gap noted with the thrown arrow.
- **Found on the way (not fixed):** the shopkeeper's bullets don't break jars or skulls in
  the cart. In the original their collision with oBullet destroys them (oJar and oSkull
  line 231/219), with their contents. dmsteal2 shows it: after the theft his shots break a
  jar at (504,122) in the original only.
- **Results:** the six parlour runs match the original on every step (messages, money,
  life, her status and frames, the shopkeeper), but for dmsteal2's jar after step 59.

## A loose shotgun taken for a shop's goods (2026-12-04, found during the room work)

- **Seen:** the level loop test (build/harness/looptest.lua, --genseed 0x12345678) shows
  "COME BACK HERE, THIEF!" in level 2 with nothing held. SKCRIME ($213F) goes 0 -> 2 at
  frame 405, three steps into the level (build/o1/loopcrime2.lua logs it with the slots).
- **Why:** the moment a shotgun slot (type 37) at 208,164 comes into the activation region,
  it carries EFACE bit 7 (for sale); the only shopkeeper is at 48,368, so sk_goods (oItem
  line 63's port) finds goods outside his room and angers him as a thief.
- **The original:** levelgen on that level (cart seed state $45D318CD, level 2) has a
  Weapon shop at 48,368 selling an oBombBag (2,500) and an oBombBox (10,000), and a loose
  oShotgun at 216,168 with forSale 0. The cart's rule "the bags, piles, boxes and shotguns
  in a level are a shop's goods" (stbuild's IGO comment, im_check) is wrong for loose ones.
- **Not new:** the build from before the parlour (af08c55) does the same; not from the
  room work. Fix: carry forSale per thing from the generator (the shop's room makes it),
  queued in docs/PLAN.md's G0.
- **Fixed (G0, 2026-12-04).** The original sets `forSale = true` only in scrShopItemsGen
  (the shop room's "i" tiles) and on the parlour's damsel ("D"); every other item is made
  with it false (scrGenerateItem's sets, the ash grave's shotgun, scrCreateTileObj, the
  dice house's prizes). So:
  - the generator's `si_put` gives a shop item var 1 (the GOFF entry's second byte, until
    now used only by the Kali head, the tiki, the shopkeeper and the dice);
  - `im_conv` takes EFACE bit 7 from that var when the thing becomes a slot (read before
    the slot number overwrites the byte), then clears it unless the shop deals
    (`im_shopok`), instead of deciding by kind;
  - `levelbuild.from_twin` gives an oItem with forSale (not the damsel, whose sale is
    decided by her room in `im_dmshop`) var 1, and gentwin/gencmp compare it ("forSale"
    beside the thing).
  - Checked: the loop test's level 2 (loopcrime2.lua, build/o1/lt_g0a): the shotgun's
    slot has EFACE $00 and SKCRIME stays 0; gencmp level 2, 40 seeds: 39 match, forSale
    included (the 40th is an older generator difference, below); the full regression is
    identical to O14's. Generator +3 bytes, bank 2 -1.

## Comparing two builds with the loop test (2026-12-04)

- **A frame-based dump compares different moments.** looptest.lua dumps both chips' RAM
  120 frames after level 2 is built and acts on fixed frames (the teleport at frame 201).
  A faster build (O7, O13) reaches a step at another frame, so two builds' dumps differ
  in temporaries and in moving things even when the game is the same.
- **Dump on the step counter instead:** build/harness/loopsteps2.lua and looptap.lua put a
  write tap on LSTEPL ($4E02, written by lv_after at each step's end) and dump at chosen
  steps, logging NEN. A write tap runs before the write lands: the "step 0" dump shows the
  last level's count.
- **Slots past NEN are leftovers.** The O11/O13 level-2 dumps differed in slot 7 (a gold
  bar, y 529 falling against 536 at rest); level 2 has NEN 7, so slot 7 is level 1's: level
  1 had run 48 or 51 steps by the teleport's frame. Check NEN before reading a slot
  difference.
- **The new game's seed** comes from POKEY's RANDOM at the press, a free-running counter:
  any change in the cycles before the press gives another level 1 (new-game frames 770,
  777, 769, 778 across these builds).

## The NMI and decimal mode (an older hazard, noted 2026-12-04 by O11's review)

The 6502 in the 7800 doesn't clear D on an interrupt, and the NMI (game.asm `nmi`) has no
CLD. tr_bank and the treasure counting run SED .. CLD with DLIs on; an NMI in that window
would do its ADCs (the sound ring's pointer, NMIT) in decimal. The window is a few dozen
cycles at the exit and while counting. Not seen in any run; the fix is one CLD at the
NMI's start (fixed bank, 1 byte, 2 cycles a DLI).
Fixed in O12 (N1): `nmi` starts with CLD.

## G0: the gun, the murder, the flare crate (2026-12-04)

- **The stomped exit shopkeeper's gun** (skc_gun): on a crime level two shopkeepers are
  about, and the search for one that can take a gun back stopped at the first ET_SHOP
  slot (`skg_no` was an RTS). It now goes on to the next. Checked: SPL_CRIME=2, seed 17
  level 2, `--start 632,400`, `10:-;20:l;50:-` (tag g0gun): the gun goes on the same
  step in both; the items differ on one step only (step 36, the gun 1 px lower on the
  cart) and the shopkeeper's x by 1 from step 12 (the stomp's 1 px lead, docs/PLAN.md
  2.6).
- **A murder frees the goods.** oItem's step (line 63) frees every item in view once
  there is no shopkeeper, a thief or a murderer; the cart's still bags can be picked up
  by touch only as slots, made by `im_free` at the first ATTACK or a crime level's start.
  A shopkeeper killed before any anger left them for sale for good. `sk_murd` (bank 3)
  now sets the murderer bit for sk_dead's first time and sk_crush, and runs SH_IMFREE
  unless SKANG says it already ran (`im_free` is safe twice: a converted entry's kind has
  bit 7).
  - **No natural test on seed 17 level 2:** a blast reaches him (sExplosion's box,
    x-24..x+23) only from a bomb at x 187 or more, inside his room and within 96 of him,
    where oBomb's step angers him first; a blast from outside throws the bags out of the
    shop, and those angers him as a theft. So the test injects the death:
    `PC_TWIN=build/harness/murtwin.py PC_LUA=build/harness/murcart.lua playercmp.py
    --level 2 --seed 17 --start 240,120 --script "20:-;40:r;40:l;20:-"` (tag g0mur)
    sets his hp to 0 as step 10 begins on both sides (`MUR_STEP`). playercmp's new
    `PC_TWIN`/`PC_LUA` run wrappers of playertwin.py and playerlog.lua (the Lua one gets
    `PL`, playerlog's path).
  - Result: the bombs are picked up on the same steps (4 -> 7 -> 10), and everything
    matches but one step's message: at step 9 the twin shows "YOU GOT 3 MORE BOMBS!",
    the cart the level's "I HEAR SNAKES" (both posted that step). In the original the bag
    is collected in the collision phase, after oLevel's step posted the feeling; the
    cart's `im_bags` runs in the player's step, before `lv_feel`. An older ordering,
    seen only when a bag is taken on the feeling's step.
- **The flare crate's alarm** (W1): oFlareCrate's create event sets alarm[0] = 1 and its
  alarm makes a spark every 2 steps with four rand(0,3), from the level stream (the
  spark draws nothing). The cart drew none, so dark levels' level stream fell behind
  (tag gap-world-dark1: a jar's treasure lost at step 71).
  - Now `en_alarms` (bank 1) steps the level stream's LFSR 4 times every 2nd step the
    crate is active, before the slots' alarms (a level object: older than any slot).
    "Active" is the last step's activation, as for the original's level objects: `fl_act`
    in `lv_step` (bank 4) tests the crate's box (sFlareCrate's, x-7 .. x+7 by y-6 .. y+8)
    against the region as a slot's, for the next alarm phase. `fl_init` (bank 4, from
    en_einit) finds the crate and its box; opening it clears FLAL. GM8 counts no alarm
    while an instance is deactivated, so the phase moves only on active steps.
  - Checked: `build/harness/flwho.py` lists the twin's level-stream draws by step (the
    crate's on every odd step, 1-147, on seed 41); `flprobe.lua` and `flprobe2.lua` log
    the cart's alarm and stream. Seed 41 level 2 dark, `40:-;6:r;20:-;1:a;80:-`: every
    step matches, the jar's treasure included; seed 14, `200:-`: every step matches.
- **The player's activation region** (found by the G0 review, build/harness/g0.diff,
  three lenses each checked by a refuter): oLevel's step ends with
  `instance_activate_region(oPlayer1.x-16, oPlayer1.y-16, oPlayer1.x+16, oPlayer1.y+16,
  true)`, and GM8 reads the last two as width and height, so the region is x-16 .. 2x by
  y-16 .. 2y (the twin's `in_region` does the same). The view's region reaches about
  x+256 and y+216, so the player's sticks out to the right whenever x > 256 and below
  whenever y > 216. The crate's first fix tested only the view's: on seed 14 level 2 dark
  with the player at 290,72 the original's crate drew every odd step and the cart's only
  at step 1. `fl_act` now tests the player's region when the view's misses (whole pixels
  of PX, PY: the original's 2x can be a half; the accepted 8.8 noise). Checked: tags
  g0dark14p (`--start 290,72`, `60:-`), g0dark14w (`--start 584,72`, `10:-;40:l;60:-`)
  and g0dark41 match every step; flprobe.lua on g0dark14p: 104 draws by step 52, the
  twin's 26 firings. Bank 4 +113.
  - **The slots, the cells and the traps don't use it yet** (an older gap of the
    off-screen work). build/harness/pregion.py runs the twin with the player's call
    skipped (`PREGION_OFF=1`): over nine regression scenarios (def, cave1, snake, gsp1,
    trapwalk, rock1, lookdn, spkspd, crime2) the logs are the same either way; what the
    region activates there is terrain and still things (snake: oBrick 3,697, oBlock 177,
    oRock 100, oGoldBar 82, oPushBlock 27; spkspd: oBrick, oBlock, oJar 150, oRoom; gsp1:
    oBrick, oBlock, oExit, oGoldBars). An enemy in it would step in the original and not
    on the cart. Queued in docs/PLAN.md's G0 (act-player-region).
- **Refuted by the review's checker:** "the crate's box is fixed though the crate can be
  carried or blown away" (the cart's crate can't move until G1 makes it an item; then
  FLXL/FLYL must follow it). **Confirmed, older:** an angry shopkeeper without a gun
  never picks up a shop's still shotgun (oShopkeeper's collision with oShotgun covers
  every shotgun; `skc_gun` sees only gun slots). Queued in PLAN.
- **$7FD0-$7FEE is not free** (docs/PLAN.md 2.1 had it as a candidate, though this file
  already said so on 2026-12-03 in "Off-screen, as the original": "Free $7Fxx bytes in
  play are now none"; PLAN's list was stale). The first try put the crate's bytes at
  $7FD4 and still drifted: `wb_init` clears WRP ($7FD3, 28
  bytes: one a row pair) and `tta_go` sets bits in it, so FLAL was zeroed at the level's
  start and set to 2 by an arrow trap. The symbol table shows only where a table starts.
  The bytes are now at $7E48-$7E4F, the generator's GU0-GP1 (rng_step's and rnd_n's work
  bytes, used only by src/gen.asm, before the level's start). A write tap on the bytes
  (flprobe2.lua) found it; a RAM checker that logs every writer of every byte over the
  regression's runs is still wanted (PLAN 2.1).

## The generator on level 2, seed 0x2ca7e1a7: an older difference (2026-12-04)

gencmp over 40 level-2 seeds from 0x12345678 (wider than the docs' earlier sweeps: level 1
and level 3 x 20, level 2's dice and Kali seeds) matches 39. On seed 0x2ca7e1a7 the stages
match to `entities` (5,227 calls), then the cart's `walls` and `end` snapshots read 0
calls; the original's 5,572nd call is oBlock's at 496,384; one cell differs (29,28: the
original a push block), the solids 788 against 789 from the 720th, 75 cells, and the
extras. The build from before G0 (the worktree at 5112cda) gives the same. Not yet
looked into; queued in docs/PLAN.md's G0.

- **The cause** (a scout agent, build/team/g0x): the solids' list (GSOL, `SOLMAX` 800)
  was full and `gsol_add` stopped at its BRK (gencmp prints "the cart reached a part not
  ported yet (BRK)"; GDONE $EE). GSOL keeps every solid made, a destroyed one as a dead
  entry (x $FF): the traps' and the push blocks' blocks (ge_traps, gen_blocks) are
  destroyed and made again. 800 entries, 12 dead, 788 live; the 801st is the push block
  at 29,28. The original's live solids peak at 789 over 60 seeds each of levels 2-4
  (731 on level 1); only the dead entries pass 800. GOFF follows GSOL at $7A40, so the
  cap can't grow.
- **The fix** (build/harness/patch_g0f_pack.py, the agent's patch_pack.py): when full,
  `gsol_pack` takes the dead entries out in place, the order kept, and moves the loops'
  places (ESI: the kept ones up to it, less 1; ENS: the kept ones before it); still
  full: the BRK. Its counters at $7E69-$7E6C (generator only). Bank 5 +196 (15,196).
  Checked: gencmp level 2 x 40 from 0x12345678, 40 of 40 (39 before); level 1 x 10;
  level 2 dark x 10 from 0x2ca7e1a7; a stress build packing on every add (so the loop
  places move inside ge_traps and gen_blocks): level 2 x 40, level 1 x 20, level 3 x 10.
  The margin to a level needing 801 live solids is 11.

## oLevel's player region for the slots, the cells, the traps and the push blocks (2026-12-04)

The G0 review found the region (x-16 .. 2x by y-16 .. 2y, above); the flare crate took it
first. A scout agent (build/team/g0x: allcases.py, pr.py, scan.py) ran the twin with the
player's call on and off (build/harness/pregion.py) over all 89 regression runs and new
spots:
- **No enemy steps because of it:** every enemy's step has its own view test (the view
  +-20, the giant spider +-32, oEnemy's `active` the caveman needs), tighter than +-96.
  In 3 regression runs it woke a snake that stayed still.
- **It matters through three things with no view test:** a jar or skull whose box crosses
  2y wakes while its floor below stays asleep, and sinks into it (b_batlr from step 204;
  seed 39 `--start 392,248`; seed 102 `--start 312,40`; seed 39 `--start 248,88`, where
  the floor is a push block at 480,176); the damsel's counter runs and she yells (seed 17
  level 2 `--start 344,232`, "HELP!" at step 208); an arrow trap fires on a snake that has
  never stepped (its create's xVel 2.5 counts as moving: seed 160 `--start 392,248`,
  seed 106, seed 12 level 2, seed 47, seed 73 level 2 dark).
- **Built** (build/harness/patch_g0d.py, g0e.py, g0g.py; bank 4, RAM the generator's
  $7ED9-$7EE7):
  - `lv_preg` (each step, in `lv_step` after the player's step): PX0..PX1 by PY0..PY1,
    its cells PCLO..PRHI, LVPF (it reaches past the view's region: else it lies inside,
    the player being on the screen), LVPC (its cells changed);
  - the slots: one outside the view's region is tested against the player's (`lva_pl`);
  - the cells: `nb_edge` empties a cell outside both (`nb_fill` already calls it for any
    cell not inside the view's);
  - the traps: a trap or trigger box outside both (`lvt_pc`, `lvt_pb`); `lv_traps` and the
    neighbourhoods run again when LVPC is set, as when the view moves;
  - the foot: `lv_pfoot` puts the player's region's last row into the loose re-check, after
    the view's foot and never on the level's first step (every cell is active then, so
    the re-check found the floor and the event was lost: the first try);
  - the push blocks: BKV bit 7 marks one asleep (`lv_bkact`, at `lvs_nb`), and `blk_near`
    leaves it out (the fixed bank, +5). This was missing for the view's region too.
- **A hang on the way:** `lva_on` fell into `lva_yo`, which now jumps to the player's test,
  so a slot in both regions looped (69 of 81 regression runs timed out). `lva_on` now
  jumps to the next slot.
- **Checked:** the trap (seed 160) and the damsel (seed 17, 220 steps) match every step;
  the jars fall 2-3 steps late and come to rest where the original's do (the edge's known
  timing: the cart decides with this step's activity); b_bat now matches every step
  (O14: items from step 192); b_batlr differs on 43 steps (O14 44), all a pixel at the
  edge. Seed 102's jar at 88,330 ends at 342 against 340 on the committed build too (the
  view's foot, older).
- **Room:** bank 4 13,586 (2,798 free); the fixed bank $F7B2.

## An angry gunless shopkeeper takes a shop's shotgun (2026-12-04, G0 sk-shop-gun)

- **The original:** oShopkeeper's collision with oShotgun (hp > 0, ATTACK, no gun) takes
  any shotgun: a slot dropped, or a shop's still one for sale. The cart's `skc_gun` saw
  only the gun slots (the G0 review's finding, older than G0).
- **Now** (build/harness/patch_g0h.py; bank 3 +302): `sk_sgs`, first in `sk_bcol` (the
  level's things are older than any slot), walks the still shotguns (GOFF entries of
  GO_SHOTGUN, not moved) for each angry gunless shopkeeper; one meeting his box (x - hx
  in -6 .. 21, y - hy in -3 .. 18: `skc_gun`'s test moved to the thing's place) is his:
  made a slot (SH_IMCVP) and gone (SH_IMGONE), as `skg_hit` does. SGNONE ($7EE8, reset
  in `fl_init`) says the level has none left, so the walk stops; while there are and such
  a shopkeeper exists, `sk_sgs` keeps SKBUL set so `sk_bcol` keeps running (it runs only
  while SKBUL says bullets or guns exist; `sk_gun`'s drop sets it). GO_SHOTGUN is now
  among the generator's names every bank gets (stbuild's `want`).
- **Test:** seed 87 level 2 (scan: build/team/g0x/sgscan.py, a Weapon shop's shotgun at
  232,124 beside the shopkeeper at 208,112): whipped, then his gun taken at step 30 on
  both sides (`MUR_WHAT=nogun MUR_STEP=30` with murtwin.py / murcart.lua, which also sets
  SKBUL as a drop would). Tag g0sgun: every step matches; the shotgun goes at step 30.
  Before the SKBUL change the cart never ran the pass after the injection.

## The player region's cost, and the second review (2026-12-05)

- **The cost, measured** (build/harness/headroom.py over the regression's runs against
  build/o1/headroom_o14.txt, the same 89 runs): the first build of the region work cost
  the runs' medians 893 cycles and added 453 late steps (6,018 -> 6,471 of 21,803).
  - `--nodma` profiles (playercmp's `--prof` build, phases.txt by MARK) of b_batlr against
    the 007c128 worktree: phase 30 (`en_step`) 21,835 -> 28,762 a step. Mark 125 (type 25,
    a skull: 100 + type) ran 201 times instead of once, about 3,400 cycles each: the skull
    at 647,248 is active through the player's region, as in the original, and the jar's
    and skull's step has no at-rest shortcut. That cost is the original's behaviour at the
    cart's price; a shortcut for them is queued (docs/PLAN.md, opt-jar-rest).
  - Trimmed (patch_g0i.py, g0j.py, g0k.py): the cells only when the player moved or LVPF
    changed; the player's change redoes the traps, the push blocks and the
    neighbourhoods, not the push block candidates; push blocks by cells (a block at rest on
    the grid meets a region exactly when its cell is in the region's cells), only when
    those change; the slots' second test only for those failing the view's to the right or
    below; the foot's re-check only for a moved foot row or new columns: the runs'
    medians -453, late steps +229 (6,247). After the review's fixes (below): -565, late
    steps +280 (6,298 of 21,803; build/o1/headroom_g0l.txt), about 1.3 points.
- **The second review** (build/harness/g0x.diff, three lenses, every finding checked by a
  refuter; nine findings, all confirmed, several the same) and the fixes
  (build/harness/patch_g0l.py):
  1. `sk_sgs` set hasGun before making the shotgun a slot; with all 32 slots taken the
     shotgun stayed on the level as well. hasGun now follows a made slot.
  2. LVPC missed the region's left and top cells (PCLO, PRLO), which below or right of
     the view's region only the player's region holds; and the traps' box test is by
     pixels, so a move inside the camera's dead zone could leave a trap box's flag stale.
     PCLO and PRLO now count, and while LVPF is set a move of the player redoes the traps
     and the off-grid push blocks (LVPM).
  3. **LSTEP wraps to 0 every 2000 steps** (the level's time, older): every "level's first
     step" test fired again about every 66 seconds, waking every skull, jar and the
     damsel for a step and every cell. lv_step's tests now use LVF1, set in `fl_init` and
     cleared at the end of lv_step. Other readers of LSTEP as a time (the big gems' 20
     steps, things.asm) are unchanged: they compare with 20, so a wrap shows only at
     2000 + 20 (older; noted).
  4. When the region drew back inside the view's (LVPF 1 -> 0) in the same step its foot
     left row ARHI + 1, row ARHI wasn't re-checked: `lv_pfoot` now re-checks it over
     PCLO .. PCHI.
  5. Push blocks can rest off the grid (pushed part-way, or stopped by gravity leaving the
     view): those are tested by pixels (`lvb_px`), again on any step the view or the
     player moved while there are any (`lv_bkoff`; NBOFF counted when ENVG changes).
  6. oLevel activates oExplosion and the ropes every step wherever they are (older): ET_EXPL
     and ET_ROPE slots are now always active.
- **RAM** (all the generator's work bytes, used only by src/gen.asm): $7E50 LVF1, $7E56
  NBOFF, $7E57 LENVG, $7E58 LVPM, $7ED9-$7EEF (the region, LVPC, LVPP, SGNONE, SGK, LAC0-3,
  LPCO, LVPE), and gsol_pack's $7E69-$7E6C.
- **Checked:** the full regression (build/runs/fullreg_g0l.txt) matches the run before the
  fixes but for dmexa's count of steps compared (104, not 103; its difference is O14's);
  gencmp level 2 x 40: 40 of 40. Room: bank 4 14,114 (2,270 free), bank 3 11,141 (5,243),
  the fixed bank $F7B2, bank 5 15,196.


## The jar's and skull's rest (opt-jar-rest, 2026-12-05)

- **What it does** (build/harness/patch_jarrest.py; bank 1 +189, bank 4 +9): a jar or skull
  whose full step began and ended still (speeds 0, ESTRT $FF, the place unchanged) is at
  rest: ESTAT bit 6, EANL = ENVG + RGV. Its next steps return at once while ENVG + RGV and
  its speeds hold. RGV (the activity's version, $7E5B) goes up whenever lv_bkact runs
  (every change of the view's or the player's cell ranges), lv_bkoff's pass runs, or
  lv_all; ENVG covers the push blocks and the map. Holding it clears the bit (a throw
  follows). ESTAT's other bits for these types (0-4 the safe count, 7 the skipped step)
  are always masked by their readers.
- **Checked:** the full regression identical to the build before (fullreg_jr.txt);
  headroom (build/o1/headroom_jr.txt): b_batlr's median 2,204 -> 6,438 (O14 8,111); over
  the regression's runs against O14 the medians -452, late steps 6,018 -> 6,285 (against
  the region work's 6,298).
- **What is left of the region work's cost** (jar1, `--nodma` profiles against 007c128:
  -2,360 a step): lv_step's second test for the slots right of or below the view's region
  (mark 30, +1,170 a step: jar1's level has a snake pit within 2y); those snakes stepping as
  far as their own view test (mark 101, 345 -> 460 calls); the trap boxes against moving
  things (traps_coll, mark 79, +550). All three are what the original does with those
  things awake (a never-stepped snake's xVel fires a trap: p_t160), so they stay.

## Window $80's straddle test cart (2026-12-05)

The user chose window block $80 for the held weapons' left-facing frames, after a Pocket
test (docs/PLAN.md G1, D2). $80 is the window's other block: the same image in every bank's
MARIA half, no CPU room, 214 safe columns, never used. A sprite across a zone line reads up
to 15 pages beyond its block: above $80 are holes ($90-$9E), below it MARIA's RAM
$7100-$7FFF, which is zero only in columns 0-213 (the map's rows from 214). Only the fork
has shown that; the Pocket hasn't.
- **The cart** (build/w80/spelunky_w80.a78 and -signed; build/harness/patch_g1_w80.py):
  - the held shotgun now faces as the player does (oShotgun's step: sShotgunLeft held
    facing left; let go it keeps its last look): `im_hold`, table GNHB, bank 2 +42. This is
    G1-10's first piece, in every build;
  - `SPL_CARRY=14`: a new game starts holding the shotgun (game_new's CARRY = GSCARRY,
    bank 0 +5; the G1 plan's hook);
  - `SPL_W80=212`: sShotgunLeft in block $80 at columns 212-213, the edge of the safe range
    (test builds only; tools/area.py);
  - level 1, seed 48, `--fixed --start 600,120`: a ledge with a 22-row
    shaft on its left. Press left: the player turns, walks off and falls the shaft holding
    the left-facing gun while the screen scrolls; then jump about facing left.
- **On the fork** (build/w80/w80shot.lua, snapshots in build/w80/snap): the gun faces right
  standing, left through the whole fall, no stray pixels; no rules warnings.
- **On the Pocket:** look above and below the gun for stray pixels or a smear while it moves
  across zone lines. Clean: $80 is proved for the G1-10 frames and the later art.
- **The Pocket result (the user, 2026-12-19): clean.** No stray pixels or smear by the gun.
  One flickering line was seen at one place under a snake pit, unrelated to the gun, and
  the user couldn't make it happen again (open; no seed or place recorded).
- **Why the test is the worst case for any level:** a straddle from block $80 reads pages
  $71-$7F below it (and the holes $90-$9E above, ROM). In MARIA's RAM the character map's
  rows sit at $50D6 + 256 r (stbuild.py MAP_MARIA), columns 214-255 of pages $50-$71 for
  the 34 rows, the same shape every level; the RAM sprite block is pages $60-$6F. So
  columns 0-213 of pages $70-$7F are written by nothing, in every level: no level fills them.
  The gun's columns 212-213 are the nearest art can come to map row 33 (page $71, from
  column 214). **The rule this leaves:** nothing may ever be put in columns 0-213 of
  MARIA's pages $70-$7F (by-level art loading included, PLAN 2.4b) while $80 holds art.


## Items in bricks are drawn on the cart (confirmed 2026-12-05, G1-2)

A snapshot of seed 6 level 2's test cart (`--start 392,440`, frame 90; build/team/g1/
brick_shot_g1_2.png) shows the machete inside its brick at 408,472, drawn over the brick.
The original draws oItem and oTreasure at depth 101, behind bricks (depth 100), until the
player has spectacles (oItem lines 43-44; the Udjat eye for treasure). The user's
decision (docs/PLAN.md G1, D4): fixed with spectacles in G5. Gems in bricks are the same.


## Two build pitfalls met in G1-8 (2026-12-05)

- **`a` in stbuild's `build()` is the fixed bank's assembler.** G1-8's table loop for
  SKACT first used `a` for the action number; the bank 3 assembly then failed far away
  (`da.sym.update(a.sym)`: an int has no `sym`). The loop's name is `ac`. Any code added
  inside `build()` must not rebind `a`, `A`, `sa` or `da`.
- **asm.py reports only a line number** for a branch out of range, counted over the whole
  concatenated source (the equates, then shell.asm, things.asm, items.asm ...).
  build/harness/asmline.py runs stbuild with the same arguments and prints the failing line
  with its neighbours. G1-8's hook before `imu_r` pushed `BCC imu_en` out of range; the
  short `imu_en` block now sits beside `imu_r1`, above `imu_free`, so the branch is short
  and backward.
- **The review's one finding** (a workflow: fidelity, 6502 and tables lenses, each finding
  checked by a skeptic; the fidelity and tables lenses found nothing): sk_got's swap
  cleared the worn jetpack's (or cape's) bit before th_call SH_IMMAKE. im_make fails only
  when en_new finds no slot (NEN 32 and slot 31 taken: slots emptied mid-pool aren't
  reused), and the held cape's own slot is freed only after sk_got returns, so a full pool
  lost the worn item for good. The bit is now cleared after the make; with no slot both
  bits stay set (the original's instance_create can't fail, so it always drops the worn
  one). Tested by build/harness/fullcart.lua (PC_LUA: the pool filled at step 45):
  EQF $60, no item made, the run carries on.


## $2100-$213F read before it was written: MU_MUTE never set (2026-12-08)

Reported as "$2100-$213F is read before being written to". The 7800's real RAM that no
mirror covers, $2000-$203F (the sound ring) and $2100-$213F (the music player, its POKEY
shadow, CARRY, DMSAVED, SKCRIME), was cleared by neither the boot nor a load: sh_clear
leaves it on purpose (it must survive a level change), and sh_boot only called sh_clear.

- **What a probe found** (build/harness/ramfirst.lua: read and write taps on both blocks,
  the title, a new game, play to frame 1,500): in the G1-8 build one byte is really read
  before it is written, $2131 MU_MUTE (MU_TICK's `LDA MU_MUTE`, $A129). Nothing writes
  MU_MUTE (effects take channel 4 through the shadow, not the mute bits), so on a console
  whose RAM powers up with junk, the voices whose bits were set stayed silent for the whole
  session. MAME (and probably the Pocket) start RAM at zero, which hid it. Every other
  first touch is written first: snd_quiet (the ring's counters), MU_START, gn_init (CARRY,
  DMSAVED, SKCRIME).
- **A trap in such checks:** an indexed store (`STA abs,X`, `STA (zp),Y`) reads its target
  the cycle before it writes it, and MAME emulates that dummy read. A raw bus tap listed
  117 bytes as read first in the old build and all 128 in the fixed one (the clear loop's
  own stores). ramfirst.lua counts a first read as the store's when the same instruction
  then writes the byte, unless the opcode is a read-modify-write (INC, DEC, shifts), whose
  read is real.
- **The fix:** sh_boot zeroes both blocks once (a 64-step loop, bank 2 +11). The probe
  then finds none read first. The full regression is unchanged.


## A hang on the user's flash cart in long drops (2026-12-08; fixed by the bank RAM clear)

The game hangs on the user's flash cart, mostly in long drops; every diagnostic patched
into the image so far (the user's samedump and nodump: a detour on the NMI vector that adds
85 cycles to the HUD's DLI after its STA DLIV, nothing moved) cures it. MAME and the Pocket
don't hang.

- **Result (the user's test, 2026-12-15):** build/flashhang/game_bankclr-signed.a78, the
  build with the bank RAM cleared at boot (48e5bc7), doesn't hang on the flash cart. So
  the hang came from the game reading cart RAM it had never written (the flash cart keeps
  what was there; MAME and the Pocket start it at zero). Why the HUD-only diagnostics hid
  it too isn't known (they didn't touch that RAM; perhaps the leftovers differ between
  loads, or the timing decides whether a stale value is ever acted on). The nopokey test
  image below wasn't needed. Lesson: zero every RAM a game reads, cart RAM included, at
  boot; never rely on an emulator's zeros.
- **The cart's CPU bank RAM was never cleared** (found with build/harness/ramprobe.lua,
  which watches the zero page, the stack page, all console RAM and $4000-$7FFF from
  power-on; MAME starts it at zero, a flash cart with what was there). Read before written:
  LVPE and LVPP (the foot's re-check), ENVG, PVGL (the view's key), DOWNT, the slots' ECFL,
  the builder's STK+2/3, 12 bytes of the generator's at $7D00, the random states XS0-3 and
  DZR0/1. sh_boot now zeroes $4000-$7FFF (then CURBANK again; bank 2 +14); nothing is read
  first after it but the stack's dummy reads (PLA, PLP, RTS read the free slot). fullreg
  unchanged.
- **Dead ends, for the record:**
  - a junk-RAM run (ramprobe.lua JUNK=n: everything filled, then a soft reset from a frame
    callback) stalls MAME itself a few frames after the reset (build/harness/junktest.lua),
    with either build, so its results aren't evidence. It did print the fork's "fetched an
    instruction from bankset cart RAM ($4E00)" for the build without the clear on all four
    seeds and never with it, but no history could be taken;
  - the MCP's MAME (mame-src) debugger `load` writes the fixed bank's ROM at $C000-$FFFF
    (not MARIA's RAM), and neither `load` nor the MCP's memory writes reach the CPU's bank
    RAM there;
  - under `-debug -debugger none` the fork runs too slowly for these runs, and a read tap
    can't spot an opcode fetch by PC == address (MAME's PC state is the previous
    instruction's then).
- **The sound ring is safe from the DLI:** every index is masked to the ring and sfx_new's
  counts stay at 7 or under, so a DLI between its reads of SNCNT and SNRD only misplaces a
  frame of sound.
- **The HUD's DLI is the one thing the cures share:** its 85 extra cycles delay INC FRAMEC
  and the sound: eight POKEY stores ($0800-$0807, the cart's POKEY on the flash cart) and
  six TIA stores, every frame; in play nothing else writes POKEY. A same-layout test image,
  build/flashhang/spelunky_nopokey-signed.a78 (mk_nopokey.py: cffeabd's signed image, the
  eight STA $080x at $CA67-$CA91 sent to unused RAM $1873-$187A, same 4 cycles each, signed
  again; 136 bytes differ), separates the POKEY writes from the timing.


## A shop's bomb box rests 1-2 px low (found 2026-12-15 in G1-9's tests, open)

Seed 59 level 2 (g1b_bow): the shop's two bomb boxes (scrShopItemsGen makes them at
ypos+8, lines 32 and 108; the other goods at ypos+10) are at y 121 in the original at step
0 and 120 from step 1 (its first step lifts it out of the floor), while the cart logs them
at 122 from step 0 and never moves them. The same on the G1-8 code (a run from 26d852e's
tree), so it's older than G1-9. Bomb boxes from crates (g1_bcdbox) and every other shop
good match. The box's kind has IKFL bit 1 ("its place in a solid moves it"), which the cart
may apply only to slots, not to a still thing made inside the floor; and the 1 px at step
0 points at its origin row (sBombBox, IKOY). To look at after G1.

Also again in G1-9: a `for` loop in stbuild's build() named a variable `a` and broke the
bank 3 assembly (see "Two build pitfalls met in G1-8"); the loop's names are `_n1`, `_n3`.


## The fork's bankset window check (2026-12-19)

- **What it is:** the MAME fork (branch `maria-bank-check` on GitHub, commit 115ff98cd7b, not
  merged) compares every byte MARIA reads from the window `$8000-$BFFF` with what the frame's
  first bank holds there, and warns about each line where one differs (`bankset window: frame F
  line L read bank B's $ADDR ...`, the first 8 lines, then the totals at exit). It is the gate
  for "banks swapped back before the drawn lines": any switch during lines 41-232 to a bank
  whose window art differs shows up in any run.
- **This cart passes:** KEEP_g1look's game.a78, 3,000 frames of title and random play
  (`build/harness/lrseed.lua`), no warning. The mid-frame switches are harmless because block
  `$80` and `$A0` are the same in every bank.
- **It catches the fault:** the same cart with bank 1's MARIA window inverted
  (`build/harness/bankcheck_mk.py`, carts in `build/bankcheck/`) reports 4,663 lines in 266
  frames, the first at frame 877, line 155 (bank 1 read while the frame began in bank 2).
- **Same timing:** the check only reads, and runs drop and cvbomb are byte-identical on the new
  exe (`build/bankcheck/bt_*.before`). Triangulum and Karateka V2 are silent too.
- **The fork takes up to 2x256K bankset** (`(data & 0x0f) & (banks/2)`); the Pocket core and
  the user's flash cart are unknown there.

## Which banks are in while the picture is drawn (2026-12-20, measured)

For the display-bank idea (only one or two banks in during the drawn lines, a fixed-bank
landing pad holding other banks' code until the free lines). `build/harness/bankprobe.lua`:
one sample a line at MARIA's first display-list fetch (the CPU halted there), the bank from a
write tap on CURBANK, the PC split into window code and the fixed bank's parts. KEEP_g1look's
game.a78, input seeds 1-5, 6,000 frames each, random play: 25,294 play frames, 4.86M drawn
lines (rasters 41-232). Reports `build/bankprobe/s1.txt`-`s5.txt`.

- **Today's window art is rare:** MARIA reads graphics from `$8000-$BFFF` on 38.7 lines a
  frame in 1,171 of 6,000 frames (seed 1). Most sprites come from MARIA's RAM (blocks $40,
  $60) and the fixed bank's $E0, so the bank in matters on few lines today. The figures below
  are for every drawn line, as if the window held the sprites.
- **The bank in, drawn lines:** bank 1 67.4%, bank 4 18.0%, bank 2 12.6%, bank 0 1.4%,
  bank 3 0.6%.
- **Where the CPU was:** fixed bank, other code (player, camera, derive) 23.9% + 1.5% +
  1.2% + 0.9% + 0.2%; the main loop's wait for the flip 20.2%; the list builder 9.0% (bank 1
  in) + 3.3% (bank 4 in); the NMI 1.1%; bank 1 code 13.5%; bank 4 code 13.1%; bank 2 code
  11.3%; banks 0 and 3 0.4% each.
- **Display sets:** lines with another bank in (and the frames with any):
  {1} 32.6% (90.9%); {1,2} 20.0% (78.3%); **{1,4} 14.6% (79.0%)**; {0,1} 31.2%.
- **What it means:**
  - With banks 1 and 4 as the display banks, a pad would hold 14.6% of the drawn lines'
    time, mostly bank 2's play-time code (`th_call`: the sound fill and the treasure step,
    11.3%). Moving those into bank 1, 4 or the fixed bank would leave about 3%.
  - The main loop already waits 20% of the drawn lines for the flip, so in most steps the
    held code would run in time that is idle today; heavy steps (blasts, level starts) would
    still run late more often.
  - It frees no CPU bytes. The other banks' MARIA windows could hold only art for screens
    drawn while that bank is in. The gain is choosing a display bank (and its art) per kind
    of level, and per area on a bigger cart.
- **Caveats:** one sample a line, so a line weighs the same whatever its DMA; random input,
  not the regression's runs. This MAME's Lua has no `vpos`: the line comes from
  `time_until_vblank_start():as_double()` (an attotime divided by a number crashed MAME).

### Routines, the free lines and the pad's real cost (2026-12-20, measured)

The design is written up in docs/DISPLAYBANKS.md (parked until the Mines are done). Same
cart and seeds; the probe now also logs every drawn line's PC, the free lines (rasters
16-40, 233-258), and each frame's lines with a bank outside {1,4} plus its window-art lines.
`build/harness/bankroutines.py` (new) builds the cart with the assembler wrapped, so it has
each bank's own symbols; its build is byte-identical to KEEP_g1look's.

- **Bank 2's per-step trees:** the sound fill (`snd_fill`) reaches 3,480 bytes, most of it
  data (the cave song, drums, effects): 5.0% of drawn lines. The treasure step (`tr_step`)
  reaches 2,585 bytes: 5.2%. Together 6,065 bytes and 10.2%. Banks 1 and 4 have about
  2.2K free each, the fixed bank 1,925. **Correction:** my reply called moving them "the cheap
  step". It is 6K that doesn't fit.
- **The pad's cost is how early the first held line comes, not the held code's length.** A
  pad that holds until the free lines would hold 79.0% of frames, from about line 93,
  110.5 lines a frame: about 10,800 cycles a step. That is more than a step's whole idle
  time (about 3,800 cycles in the drawn lines plus about 3,100 in the free lines). With the
  two trees moved it would still be about 7,800 cycles a step; with {1,2,4} about 6,900.
  The first held line comes from many short calls: wrappers with bank 2 in (27% of
  frames), `snd_fill`, bank 3's per-step checks (`sk_theft`, `kz_hsale`), and bank 0's `hud`.
  **Correction:** the earlier figure ("14.6% of the drawn lines held") understated the
  cost.
- **Held only over the frame's art lines** (the builder marks the frames and zones that use
  display-only art), with today's window art as the stand-in, the cost is about 300 cycles
  a step. The pad holds 6.8% of frames, and 22.4% of frames have art. The cost scales with
  how often display-only art is on screen.
- **An art-only display bank** (no code bank in while drawing) is out. 51.5% of the drawn
  lines' work is banked code or fixed code called from it, about 9,700 cycles a step, and
  the free lines have about 3,100 idle.
- **Probe notes:**
  - Lua reads the BankSet window as zeros (`read_u8` at a bank-2 return address gave
    $00), so the JSR test for a banked caller reads the cart file's CPU half instead.
  - `cell_fix` (src/enemies.asm) writes BANKSEL (bank 6) without CURBANK, so the probe
    counts its time under the caller's bank.
  - The cycle figures assume about 49 CPU cycles a drawn line and 113 a free line, and
    the 51 tapped free lines stand for all 70.

### The banked calls by call site: tests in the caller (2026-12-20, measured)

`build/harness/calltap.lua` times every call through `a2_in` from its two CURBANK writes. It
names the call site from the return address above the caller's pushed bank.
`build/harness/callsites.py` maps the sites and the entries' targets to routines.

The runs: five seeds, 9,711 steps. A step makes 15.7 banked calls, about 1,150 cycles of
them in wrappers (about 73 a call).

Four calls run every step and usually do nothing:
- `tr_bank`: adds a zero amount collected;
- `sk_theft`: nothing held;
- `im_lock`: no key held;
- `im_keys`: no press, only the caps and the WHOA timer.

Tests in the callers would save about 550 cycles a step, for bank 1 +12 bytes, bank 2 +11
and fixed +27. The details are in docs/DISPLAYBANKS.md section 6.

**Built the same day (KEEP_calltest):**
- **Room:** bank 1 +12, bank 2 +14, fixed +33.
- **The full regression:** identical.
- **Headroom over the same 139 runs:** median spare +594 cycles a step; late steps 8,631
  -> 8,266 of 25,544; every run gained, and none got more late steps.

Probe note: `INC FRAMES` writes twice (the 6502's read-modify-write writes the old value
back first), so a write tap must count only the increments.

## G2-1 to G2-3: the player's guns, bullets on enemies, jars and skulls (2026-12-20)

GAME.md "G2" has the steps. What was learned on the way:

- **Bullets were never compared before.** Neither log had them, so the shopkeeper's bullets
  had only been judged by their effects. Both logs now write them (the `u` field), and
  every older run with his gunfire matches (the full regression,
  `build/harness/fullreg_g2_3.txt`).
- **dmsteal2 now matches every step.** It used to differ from step 59 on items and treasure:
  the angry shopkeeper's bullets broke a jar (504, 122) in the original. The jar's own
  collision with oBullet was never ported. G2-3's jar break fixes it.
- **The original's quirks kept:**
  - The player is hit by his own shotgun when firing while running forward: the bullet is
    made at x + 8 during his step, he then moves 3 into it, and its collision event runs
    the same step (g2_sgrun).
  - Firing while falling onto the bullet does the same (a try from 500, 168).
  - The cart matches the original in both.
- **8.8 precision, as the rule allows:**
  - random(1) - random(1) is exact in 1/65536s in the twin. The cart keeps 8.8.
  - Two of one volley's six bullets sat within 0.01 px of a pixel boundary (y 247.990 after
    nine steps, 245.018 after ten), so one shows a pixel off for a step or three, cut or
    rounded.
  - The player's are rounded (half the error); the shopkeeper's are still cut.
- **A fall-through broke the solid test.** skc_hs (a bullet meeting a solid: the smoke, the
  sound) falls into skc_gone, which removes the bullet. skc_en, first placed between them,
  ran instead, and every bullet passed through bricks.
  - It showed as 79 differing steps that stayed when skc_en was never called. Padding of
    the same size didn't break anything: $00 is BRK, the cart's irq is an RTI, and each
    BRK skips two bytes, so the padding slid into skc_gone.
  - Found by bisection: a call removed, then the routine, then padding, then a probe of
    `ebase`'s neighbourhood (solid: NB+4 = 1, yet the bullet survived).
  - skc_gone now carries the comment "(skc_hs falls into it)".
- **SPL_CARRY with --start:** the twin makes the carried item at the level's start, not at
  --start, and some starts kill the twin's player at once (170, 232; 190, 232). Pick
  starts where both agree, as g2_skull's.

## G2-4: the dice house's tools (2026-12-20)

- **The still dice's values were never compared.** The test carts preload the original's
  level (levelbuild.from_twin), and it wrote 0 into each die's GOFF byte, where the cart's
  own generator writes the value (gen.asm t_d, OVAR = rand(1,6)). gencmp leaves the dice's
  byte out of its things test (only "forSale" is read from it), so the generator's value
  was checked only through the level stream staying in step. Now from_twin writes the
  value, and the logs show it (D<value><rolled><rolling>x,y), so the first comparison in a
  dice house (g24_still, seed 2 level 2) checks both dice's faces: 1 and 2, as the twin.
- **The bet is BCD**, as the money (MONEY0-2): PBET $7EA4-$7EA5, four digits, low byte
  first, so the bet's take and the win's collect are SED adds and subtracts. The log reads
  it back as a decimal number.
- **The dice wait in a LATER list** in tools/g1kinds.py: the logs' letter maps include
  them, stbuild.py's kind tables don't, so game.a78 stays byte for byte until G2-5 makes
  them items.

## G2-5: the dice as items (2026-12-20)

- **oDice's step replaces oItem's whole step**, and its flight differs in small ways
  (no "inside a solid" branch, gravity only under 6, no cap, hits over 3, the damsel test
  without hit timer or anger, velocities kept while held). Each is a type test on
  ET_DICE in the shared code (bm_body, bomb_hits, dm_struck, im_hold, hv_step), not a
  copy of the flight: about 100 bytes in bank 1.
- **A die's value shares the goods' byte.** im_conv read the thing's byte as "for sale"
  (bit 0), so an odd die would have been goods. The die takes its own branch there; no
  other code reads that byte as the mark (the rest read a moved thing's slot number).
- **The faces as offsets:** the six faces side by side, two columns each, so a face is
  sDice1's look + 2 (value - 1) for the builder and the slot alike, with no face table.
  The art sits in the parlour's room of MARIA's RAM block $40 (one shop type a level),
  copied at the level's start when the shop's sign is Craps; sDice1 stays in the palette
  grouping, so no palette changed.
- **The type tables were hand-typed at 40 and 56 entries** (ITB*/ITO*, ETB*, ETA*); a
  new slot type needs a row in each. Found by a scan for tables of those lengths; the
  rows come from build/harness/g1_typetabs.py's rules.
- **Levels 2-4 lay out the same** from one cart seed (lbcmp's level 2 and 3 runs gave the
  same 40 levels, 6 of them dice houses): currLevel changes only prices and the like.
- **The MCP's MAME doesn't run these carts** (PC $FFFF at once); pictures come from the
  fork with build/harness/shotwrap.lua (playerlog.lua plus snapshots at SHOTS frames).

## G2-6: the dice's roll (2026-12-20)

- **The roll matched at once**: the die's value is drawn from the level stream on every
  fast step (|xVel| or |yVel| over 2), held or flying, in view or not, and the cart's
  draws stay in step with the twin's through the throw (g2_dthrow: values every step).
- **Two parts beside the flight, not inside it:** the anger out of the shop runs in view
  before the flight (oDice's step tests the place before moving); the roll after
  hv_step, every step but the one its slot is made in (hv_step's own skip, ESTAT bit 7).
  On a die at rest the roll changes nothing, so hv_step's at-rest shortcut needs no
  special case.
- **The roll's frame lives in ERNL**: EANL holds hv_step's at-rest mark for items, and a
  die never uses its own random stream.
- **The halved faces:** 160A's halving averages each pip with the white beside it, so
  faces 3-6 lose their pips (build/shots/g26/faces_halved.png). Fixed the same day
  (the user: "They need to be readable"): the faces are hand-drawn at 8 pixels
  (tools/area.py dice_face). The original's front is 8 pixels with 2-pixel pips and
  gaps; at half width three pip columns need a 7-pixel front, so the grey side shrinks
  from 4 pixels to 1. The pips were first left transparent (the die's palette, P5:
  red, grey, white, has no black), but colour 0 shows whatever is behind the sprite, not
  the background: crouched behind a die or holding it, the player's brown and skin
  showed in the pips (build/shots/g26h/held.png). Now they are the palette's dark red
  ($34), the darkest it has (the user's choice over grey, which read washed out). A
  sprite's colour 0 is only "black" over the empty background.

## G2-7: the bet (2026-12-20)

- **The bet rides the parlour's pay path:** up + button 2 with empty hands asks kz_near
  (bank 3), which now passes in a dice house too; the pay key then reaches kz_pay, which
  hands the dice house to dc_bet. The shop's type is cached at the level's start (SKSTY,
  by kz_art's msh_sign), since sk_idle tests it every step.
- **Still dice become slots when the bet is taken**, so the marker can be drawn with the
  slots (en_draw's dm_call 117); the original draws it over every unrolled oDice, still
  or not.
- **Two kinds of noise end the dice's agreement** in the plan's scripts A and C, both
  inside the precision rule, both changing every later roll:
  - 8.8: after a bounce from 504, -1.4 - 0.8 - 0.2 + 0.4 lands the twin exactly on 502.0
    at step 67; the cart's tenths in 8.8 sum a hair under, so it shows 501, bounces once
    more and rolls once more;
  - doubles: -3.4 + 0.6 * 9 is a hair over 2 in the twin's doubles (as in the
    original's), so |yVel| > 2 holds at step 64 and the die rolls; the cart's yVel is
    exactly 2.00 there and rolls a step later. Found with build/harness/lvdraws.py (the
    twin printing each level-stream draw and who made it) and the new debug fields
    SPL_DDBG (the twin's Q: each die's exact x, y, speeds; the cart's log the same from
    the slots).
  The comparisons for G2-8 use scripts that keep clear of both (the seven script does).
- **en_draw's first branches went out of range** when the die's test was added; they now
  go to the explosion's JMP end_next, and the count's end returns at once.
- **The marker hand-drawn:** the original's "ROLL" fills 16 pixels with 3-4-pixel
  letters; at 8 it would be 2 pixels a letter, and a wider marker would overlap the other
  die's (16 apart). "RO" over "LL" in 3 by 5 letters with a small arrowhead keeps the
  word in the same 16 rows, in the die's palette (the user's choice).

## G2-8: the result, and the round(2.5) noise (2026-12-20)

- **The result as the original's**: in sk_idle's IDLE after the welcome, exactly two
  dice, a bet, both rolled; 7, over 7 (collect + 2 bet, collectCounter + 20) or under,
  then no bet and the dice not rolled. A win's money comes in through the counting
  (tr_count: 100 a step after collectCounter's wait), as a treasure's does; the caller
  test before tr_all (`COLL1 | COLL0`) is right as written, since tr_all is reached only
  with COLL2 0.
- **The recurring noise is one pattern: velocities ending in .4.** The original's moveTo
  moves the whole part, plus a pixel on steps where `oGame.time mod round(1/frac) == 0`.
  For an exact .4, 1/frac is 2.5, a tie (GM8 rounds to even: 2). The cart's RINV gives 2
  for its 8.8 .3984, as for an exact .4. But the original's .4s are doubles from sums of
  0.6 and halvings: 3.8 + 0.6 = 4.3999999999999995 and -1.4 + 0.6 * 4 =
  0.39999999999999997 give 1/frac a hair over 2.5 (round: 3), and 2.8 * 0.5 a hair under.
  So the extra pixel falls on other steps, a 1-pixel difference that changes a bounce, a
  roll, or a stomp's timing. Seen in the dice's arcs after a bounce (-1.4, -0.8, -0.2,
  +0.4), the run-and-throw friction (0.108 against 0.1055), and the shopkeeper's drop
  (yVel 4.4 at step 119 of g2_dcheat). Inside the precision rule (no double machinery);
  tests choose scripts clear of it (build/harness/dicescan.py scans timings in the twin,
  then the cart confirms).
- **Debug aids added:** DBGV=s puts the shopkeepers' speeds in both logs' w field (DBGV=1
  stays the cavemen's).

## G2-9: the prize, a byte that means two things, a jar past the edge (2026-12-20)

- **The prize's mark reuses the things' byte**: 2 for the dice house's prize (the
  original's inDiceHouse), set by the generator after item_high and by from_twin for the
  test carts; as a slot it becomes EFACE bit 6 (bit 7 stays "for sale"). Touch pickups
  skip it, since the original's need cost 0 and the caged prize keeps its price.
- **That byte already meant something else**: the Kali head keeps its look there
  (sKaliHead1-3: 0-2), so the first version of the prize scan stopped at entry 0, the head
  with byte 2, failed to make it an item and gave up. The scan now takes the first entry
  with byte 2 that is an item (im_cvp's carry). Found with a new SPL_DDBG field in the
  cart's log (P: entries with byte 2, slots with EFACE bit 6); a Lua probe reading cart RAM
  at frame ends was useless (it read $FF at most frames).
- **A jar past the right edge**: seed 75 level 2 has a jar at cell 42 (680,522), one past
  the border column, as the original's generator puts it. The original never activates
  it. The cart's level-start loose check found no floor under it off the grid, dropped it
  and broke it: 13 level-stream draws before play, so every roll on that level differed.
  im_check now leaves things past the level's width alone. Found with
  build/harness/lrtap.lua (a write tap on LRNH: each draw's step and caller).
- **The new prize never chains**: en_new puts a new slot past every live one, so taking
  the first marked slot finds the won prize, not the new one.
- **Not clean on seed 75**: the plan's shotgun-prize test meets the double noise in every
  first throw tried (20 scripts scanned, 4 compared): from that spot the die comes off the
  wall with yVel climbing to exactly 2.0, a hair over in the twin. The prize code is the
  same for any kind; seed 2's seven checks it on every step.

## G3-1 and G3-2: the idol (2026-12-20)

- **RAM that looked free wasn't**: a scan of the symbols for unused bytes in $7E00-$7FFF
  offered $7FD4-$7FEE. The first build armed the tiki at step 0: bank 4's arrow traps
  (tta_go) keep WRP at $7FD3 as an array of 17 row pairs (to $7FE3), and rp_flags reads
  WRP+1 and WRP+2 past the row pair it starts at (to about $7FE6). Only its first byte had
  a name (in tools/stbuild.py's equates, not in src/). TIKIT and TIKIE went to $7FE8-$7FE9.
  Found with build/harness/wtap.lua (a write tap: each write's PC, step and value). A RAM
  scan has to count arrays, including those defined in the build script.
- **The idol arms the trap at its pick-up only** (oPlayer1 line 1495, the Mines): its own
  step's "not on the ground" rule spends the trigger without arming anything, so an idol
  knocked off its shelf (a blast) is then safe to take, as in the original.

## W2: dark levels, the light (W2-1, built 2026-12-22)

- **The original** (oScreen, oLevel, oPlayer1): the view is multiplied by a surface black
  outside the lights' circles and (1-d, 1-d, 1) inside; the HUD and messages are drawn after,
  undimmed; no darkness once the player is dead. Radii: the player 96 - 64d; flare, flare
  crate, lamp, explosion 96; ghost 64; lit traps 32; scarab 16. d = the player's distance to
  the nearest light / 160, at most 0.9 (a lit trap counts 48 further; the scarab and the
  ghost don't count; a shotgun blast does). With no flare in the level the distance starts
  at 160; an oFlare's own distance replaces it. A red lamp within 96 tints the light red
  (the cart doesn't). The flare key's code (global.flares) is commented out in the original.
- **Ten dark level 2s** (build/harness/darkgen.py: seeds 12, 14, 38, 41, 81, 85, 93, 99, 110,
  114): one flare crate each by the entrance, 0-6 lamps, 0-5 lit traps, 0-6 scarabs.
- **The looks (the user's choices):** whole tiles, a tile lit if its middle is inside a circle;
  and a gentle dimming, each colour's hue kept and 1-4 brightness steps down (from 20, 60, 100
  and 132 pixels off; never under brightness 2). Round edges would need about 100 columns of
  masks for the 96 radius alone (my estimate) and an opaque black, and one circle's mask would
  cover another's light. The exact dimming hardly shows in MARIA's colours: at d 0.9 browns go
  black and greys go blue (build/shots/dark/looks.png, choice.png).
- **How it is drawn** (src/dark.asm; GAME.md "The dark levels"): each zone keeps up to three
  spans of lit columns and its background's runs are cut to them; a sprite whose middle column
  is dark gets no header.
- **Right against the original** (tools/darkcmp.py; 22 runs of six seeds): the lit tiles and
  the dimming match on nearly every step. In the long runs 0-85 tiles a run are wrong, out of
  2,500-55,000: a circle's radius kept to 4 pixels, the light a step old in one of the two
  list sets, and an off-screen crate the original switches off for 2 steps. The flares and a
  carried crate aren't made yet (W2-2): with those the cart is dark where the original is lit.
- **The time** (build/harness/late.sh, work a step, median; steps late):

  | run | before W2, drawn lit | W2-1 |
  |---|---|---|
  | dk_41 | 52,674; 17 of 140 | 56,929; 19 |
  | dk_41r | 54,470; 27 of 163 | 54,304; 31 |
  | dk_38 | 64,608; 92 of 133 | 70,917; 86 |
  | dk_14p | 29,936; 2 of 113 | 25,541; 0 |
  | dk_99 | 64,600; 134 of 143 | 67,024; 97 |
  | dk_81 | 37,397; 0 of 143 | 42,834; 0 |
  | dk_bomb | 31,864 | 25,807; 1 of 117 |
  | df_hud | 41 of 323 late | 44 |
  | df_hud38 | 130 of 303 late | 108 |
  | df_bomb14 | 27 of 147 late | 16 |

  Seeds 38 and 99 were late on most steps before the light (their enemies' logic is about 30K
  cycles a step); the light doesn't fix that, and its worst single steps are longer (seed 38:
  173K). Lit levels cost what they did.
- **What made it fast enough:** the first version made every light every step. Kept: the still
  lights' spans (crate, lamps, traps) for a window 2 columns wider than the view each way, till
  a cell changes; a zone's headers when its spans are its last build's (only their x moved);
  all of it when nothing that gives light moved; and set B's step takes set A's spans when the
  camera kept its column and row. A light on a tile's middle uses a table of half widths in
  tiles (DTW), not the circle's.
- **The DLI under the HUD had no cycles to spare** (build/harness/ctrltap.lua, ctrlrun.sh:
  each write's raster): it comes on line 57, after that line's DMA, and its first
  WSYNC, after the saves, was missed in 40 of 413 frames with a message in the committed
  build too: the playfield's first line drawn in the message's mode (320A), a flicker. Six
  cycles more (the first version's test for a dark level) changed which frames. Now that
  WSYNC comes before the saves, and a dark level has its own way (DLIV $20, through nmi_bot):
  every write on line 59 in 1,927 frames, lit and dark. The dark's writes between the two
  WSYNCs must fit what the first zone's DMA leaves: 71 cycles missed 7% of the frames, 51
  none (with a message the icons' palettes stay dim, so there is less to write).
- **Don't measure this with the logs' spare time (s):** a step that misses its deadline idles
  through a third frame and looks quick, so a slower build can show more spare. Take the
  steps' lengths (steps.txt; late.sh).
- **Dead ends:** "drawn lit" by forcing the lit builder in this build overstated the lit cost
  (DKSET stayed set, so every step rebuilt); the committed tree is the fair baseline.
  `LDX #0` before a `BEQ` on GDARK's value in dk_start changed the flags, so the lamps were
  never found and every still light was missing.

### W2-2: the flares (built 2026-12-22)

- **Right against the original** (build/harness/flarerun.sh, 11 scenes: opened, thrown, carried,
  opened in the hand, the crate thrown and blown up, a flare carried in through the exit on dark
  and lit levels): the player, the items and the level's numbers match but for one flare's
  bounce a pixel off (8.8 against double) and a jar's edge known before; 0-15 wrong tiles a
  scene out of 16,000-38,000. The logic of 19 dark runs without the crate in play is the
  committed tree's on every step (build/harness/logicdiff.py).
- **The time** (build/harness/flaretime.sh; seed 41, work a step, median, even/odd steps):

  | | cycles |
  |---|---|
  | no flares, standing | 47,000 / 54,500 |
  | three flares at rest | 55,300 / 61,800 |
  | three flares flying (steps 10-30) | 81,700 / 99,100 |

  So the game runs slow for about two seconds after a crate is opened. At rest, 6 of 54 steps
  are late (30 before the two savings below).
- **What a flying flare costs:** 5,300-5,900 cycles a step without DMA, all of it the shared
  item flight (bm_body: five collision tests, the hits, the origin shifts; flyprof.sh). No part
  stands out, and any three loose items cost the same, so it stays. Skipping the origin
  shift for a 4,4 origin saved 400 a flare. Making the light only every other time
  while a flare flies would save about 15,000 on those steps and show as light that lags.
- **What made resting flares cheap:** kept with the still lights, and an item at rest skipped
  before its slot is loaded (this helps every level).
- **Dead end:** a hash of every flare's place to say "nothing moved" saved nothing on seed 41:
  a live scarab there makes the light again each time anyway.
- **The first step's light must not be reused:** set A's first build comes before the level's
  first step, with no traps' boxes and the crate not active yet. Letting set B take its spans
  early (one of the savings) showed a wrong light for one step at each level's start, 40 tiles
  on seed 41's trap scene; found by the regression's light section. DKSV's bit 2 now guards it.
- **A known small risk:** the resting flares' places are kept as a one-byte hash, so about 1 time
  in 256 a flare coming to rest isn't noticed and gives no light till the view moves on or a
  cell changes.
- **The nearest palette isn't the best look:** by colour distance the flare goes peach. Red and
  white is nearer the original's picture, but at 4 by 8 pixels against the brown it reads as
  rust; orange and cream reads as a light (build/shots/dark/flarepal2.png). The user chose red
  and white (2026-12-22), so that is the build's; the other two stay as SPL_FLPAL=7 and 6.
- **A new kind in the log makes every step differ:** logicdiff.py leaves the flares (letters q,
  f) out, since older trees log none.

### W2-3: the lamp that falls (built 2026-12-22)

- **Which blocks drop it:** the fall and the shopkeeper's anger are both in oSolid's destroy
  event. Only oBrick, oBrickSmooth and plain oSolid (a shop's ice block) run it; oBlock, signs,
  arrow traps and altars have events of their own that don't call it. So a lamp under an
  oBlock stays in the air when the block goes, and breaking a shop's oBlock angers nobody.
  The cart had the anger wrong before.
- **Right against the original:** seven falls on dark levels, six on lit ones (white and red;
  brick, smooth brick, oBlock), two by the boulder; picked up, carried, put down, thrown. Every
  fall by a blast takes the original's path but for a pixel at some rests; of the boulder's
  two lamps one is exact and one ends a pixel to the left.
- **The step it starts on:** items made by a blast step first on the next step in the original.
  Explosions act after the slot loop here, so the "made this step" flag (ESTAT bit 7) made the
  lamp fall a step late; a blast's lamp has it cleared. The boulder steps inside the loop and
  keeps it.
- **The red item gives no light:** oScreen draws circles for oLamp and oLampItem only (the
  red ones tint the picture, which isn't ported).
- **Four spans in a zone:** with the player, a crate, a trap and a lamp apart, a zone can want a
  fourth span. Dropping the last made left the lamp's 12 columns dark for one far trap's
  tile (524 wrong tiles in one scene, 27 now). A wider span now takes a narrower one's place.
- **An older gap, found by a lamp:** a falling lamp set off an arrow trap in the original and not here.
  Rocks, jars, crates, bags, dice and the damsel never did either, and now do; the arrow then
  matches step for step (traprun.sh; seeds 92, 96, 34, 131).
  It was also why dmsteal2 differed: the damsel thrown there should have met a trap.
- **Nothing else moved:** the full regression's older runs are W2-2's line for line but dmsteal2
  (now right) and seed 38's light (32 wrong tiles, now 5); 8 dark runs' logic is e684a25's on every step; 10-80 cycles a
  step more, the same steps late; the DLIs' writes on their lines. The stack's
  deepest write is $01D0, in the boulder's run ($01E5 in the bomb runs); the dark level's
  variables end at $019F.
- **Where lit lamps are:** in shops only, under a ceiling three blocks thick with no way over it
  (lampfind2.py, 400 seeds), and the shopkeeper kills a bomber before the fuse ends. So the
  lit falls are tested with the lamp moved (SPL_LAMPAT).
- **Dead end:** SPL_CARRY=oLampItem first compared a lamp in the cart's hand with none in the
  original's: scrHoldItem doesn't know "Lamp". The test hook in tools/levelgen.py makes it now.
- **Older, seen on the way:** a shopkeeper killed by a blast in his shop lands 2 pixels off
  (seed 3; the same on e684a25). Two lamps side by side aren't handled.

## G3-9d: the transition's room (built 2026-12-21)

- **The original** (rTransition1; build/harness/roomview.py lists its 303 instances): bricks
  round a framed black box (its white line x 17-302, y 37-130), a tunnel (x 32-287, y
  144-191) with the back wall bgCave showing, two doors, the floor from y 192.
- **Two looks, compared** (build/harness/roomprev.py, build/shots/g39d/rooms.png): 320C
  everywhere (the user's choice, the people touched up by hand), or 160A below the box with
  the levels' own art (less art, blockier, a change of mode down the screen).
- **320C gives 4 colours a header and 8 a line**, and one lit pixel of a pair draws its
  partner black. The bricks beside the box take whichever four palettes the icons there
  don't: 0-3 above y 91, 4-7 to y 111. The side bricks of lines 90-91 are left black (all
  eight palettes are the icons' there); a grey pixel beside a brown one in the floor's
  stones (94, y 188-191) is black. A pair with neither lit is see-through, so the wall's
  grey shows through a few of the people's black pixels.
- **The art sits in MARIA's hole pages**: every zone of play has the 16-line holes, so
  MARIA never reads $B000-$BFFF or $F000-$FFFF then, and those pages were empty in her half
  (426 of their 512 columns used now, the window's copy in banks 0-6). The room's zones have
  no holes. No CPU ROM but the lists (tools/roomart.py builds art, lists and DLL).
- **The palettes change down the screen**: five DLIs (nmi_tn, TNDS their stage).
- **A palette write in the picture spoils a pixel.** MARIA's colour RAM has one port: a write
  shows the previous pixel again at the beam (the fork's model, from the schematics). It
  took one gold pixel off line 90, for about 14 steps in every 60 (the
  WSYNC's phase drifting, I think), and one off MONEY's digits every other frame. So: **each store in a line's blank,
  at most two a line** (they land 1-5 cycles after WSYNC, before the DMA at 8), with A and X
  loaded before the WSYNC; or on lines that are dark where they land (y 111, 224). To
  find them: build/harness/palwrites.lua logs the line and cycle of each write.
- **A NMI's store may land a line late** after a wide line's DMA: the wall's grey is set from
  a zone at y 136, not 144 (white specks on the tunnel's top line before).
- **The text flickered while the heart rose** (found by looking at every frame, not one a
  step): tn_draw cleared the 192 characters and wrote them again each step, and the
  heart's drawing before it pushed that into the picture. The rows
  are now written over themselves and only each row's rest is blanked (tn_rest), so a late
  draw shows nothing. The lesson: a snapshot a step hides what happens in the other frame.
- **The people** (oPDummy, oDamselKiss, oSmoochHeart; tn_act, tn_heart): the walk from x 40 at
  2 a step, the stop at x 170, the kiss with its heart and sound, MY HERO!, the exit's 15
  frames and the steps' sound. oPDummy's jetpack and held item are not drawn.
- **Checked** (build/harness/roomrun.sh: the damsel, 188 icons, no damsel): the logic, the
  people and the text equal the original's on 253, 342 and 223 steps; every pixel of every
  frame equals the approved picture. The sounds are asked for at steps 78 (kiss) and 150
  (steps). Level 2 after the room: the same generator state, MARIA's 16K identical. Level
  2's music the same (musloop.lua, 167 frames). Play (oldnew.sh, the committed version
  against this one): three runs' pictures the same; the trap bomb's explosion shows a frame
  later: its step had 28 cycles to spare, and moved code costs a few dozen cycles more or less
  (page crossings). The steps' logic is the same (the full regression, identical).
- Dead ends: the comparison's nearest-colour match took $23 for $34 (it now learns each
  colour from where it is drawn); my own mask read the art's 0 (palette 0's colour) as black.

## G3-9c: the transition's icons (2026-12-21)

- **Two ways, compared** (build/harness/iconprev.py, build/shots/g39c/icons.png): the
  icons share their lines with "LOOT  =" and "KILLS =", and a line has one read mode.
  - 320C: every pixel, a colour a pixel pair, 4 colours a header; text and icons in one
    read mode. The user's choice, touched up by hand.
  - 160B: half width, 12 colours; needs the labels in a 3-wide font and the read mode
    switched partway down.
  - Both cost the same bitmap: 48 bytes a line (x 88-279).
- **Colours:** the loot's lines use palettes 4-7 (gold $1C, green $C8, blue $98, red $36),
  the kills' 0-3 (white $0F, tan $39, green $D9, purple $67). The title's yellow is the
  loot's gold, which frees the fourth kills colour (purple: without it the bats vanish).
- **By hand** (tools/icons320.py, its pairs checked): the gems, the chunk, the nugget, the
  damsel (one for each row's colours), the shopkeeper, the giant spider. The rest are
  converted. Small gems have a black right edge, or a row of them 4 pixels apart is a bar.
- **Built as a bitmap, each icon drawn into it once** (src/transition.asm tn_icon): up to
  44 loot icons 4 pixels apart would be far too many headers.
  - The CPU can't read MARIA's RAM, and a new icon goes over the old ones, so the CPU
    keeps a copy at $6000 (the level grid's place, free between levels) and stores each
    byte in both. An icon is two planes: the bits kept (AND), the bits put (ORA). A
    see-through pixel keeps what was there; a pair takes the newest lit pixel's colour.
  - The layout is the same in both RAMs: five rows of 8 lines, 48 bytes each, side by side
    in one set of 8 pages (240 bytes of each page), so one offset serves both.
  - The palettes change at y 91, in the middle of a row of 8 lines. Its zone is split in
    two (3 lines, 5 lines) reading the same bytes: the upper zone's page is 5 more.
  - Every icon's left edge has one value mod 4 for its kind, so the shift is done by the
    build. The tables are 1.8K; bank 0 grew 2,080 bytes in all (11,141).
- **MARIA's $4000 pages are the level's characters**, so the room clears the bitmap when it
  ends: columns $D6-$EF there are otherwise zero from the boot on. Level 2 after the room:
  MARIA's 16K byte for byte as before the change.
- **DMA off in the blank at the room's end** (one more frame). The write mode stays as the
  last 5-byte header left it; cut off below an icon line it would be 320C in the next
  level's first frame until its first 5-byte header.
- **Checked** (build/harness/iconcmp.py: a snapshot of every room step, each pixel's
  palette entry against the approved preview's renderer): 49 icons of all 21 kinds, 192
  steps; 188 icons, both rows wrapped, 281 steps. No pixel differs.
- **Differs from the original on purpose:** past 44 loot icons the row wraps 2 lines lower,
  and what it draws at y 91-95 shows in the kills' colours.
- **Harness lessons:**
  - Compare palette entries, not RGB: the fork's palette is up to 42 off the preview's
    table on a channel. The check is that each colour seen maps to its own entry.
  - A snapshot's row is the original's y less 16.
  - The regression waited for each batch of four on a 16-core machine. Its `wait` now holds
    only while 8 runs are going, and the battery runs 8 at once, printed in order.

## G3-9b2: the player's image_index, and the exit's length from it (2026-12-21)

- **What the original keeps:** one image_index and one image_speed for the player, in
  every state. image_speed is set only in some states and kept in the rest; GM8 adds it
  to image_index after the end step, whatever the sprite. The writes, all of them for the
  Mines' player:
  - characterStepEvent lines 1011-1031: running or looking up, |xVel| * 0.1 + 0.1;
    climbing, the speed * 0.4; |xVel| >= 4, 1 (in any state); whipping, 1; the ledge-flip,
    image_index 0 and 0.8; then at most 1;
  - lines 706 and 726: ducking, 0.8 (both of its branches without downToRun);
  - characterSprite: teetering (sWhoaLeft), 0.6;
  - oPlayer1 line 518: stunned (sStunL with stunTimer > 0), 0.4;
  - line 1453: the attack, 0.6 and image_index 0;
  - lines 1005 and 1143: the exit, sPExit and 0.5, image_index kept;
  - a new level's player: image_index 0, image_speed 1 (GM8's default: neither create
    event sets it);
  - scrUseItem's machete (1) and mattock (0.2) attacks: not ported (the cart has no
    attack with them yet).
- **GM8's wrap takes the sprite's frames off once:** past image_number, image_index loses
  image_number and fires Animation End; it is not taken modulo. An index carried from a
  longer sprite can stay past a shorter one's end: running at 5.9 then jumping (1 frame)
  gives 5.2, then 4.5, and so on. The cart does the same (pl_wrap, by the step's last
  sprite).
- **The rope's climb is its own sprite:** sClimbUp2 (sClimbUp3 with down) has 12 frames,
  not the ladder's 6, and its box is 2 pixels higher (y -10..7, origin 8,16). The cart
  now has SP_CLIMBR (20) when a rope is at the player's x, y (collision_point), with that
  box for instance_place, drawn with the ladder's frames.
- **The exit's length:** sPExit has 16 frames at 0.5, starting from the frame carried
  over. With i the index before the exit step's advance, the step makes it i + 0.5 and
  the Animation End comes 31 - floor(2i) steps on. dmexa: i = 4.31, 23 steps (the cart
  waited 32, one too many even from frame 0). pe_len takes i as ANIM - image_speed plus
  what the step's wrap took (AWRAP).
- **The cart's changes** (RAM: IMS in the old DTHL/DTHH, $1F06,
  AWRAP $215C):
  - ANIM is image_index in every state; the ledge-flip uses it instead of DTH (and the
    arrow traps' "past frame 6" test reads it);
  - the advance stays at line 1011's place (pl_adv; the stunned and dead steps and the
    flip add it where the engine would), the wrap at the step's end;
  - 0.1 was 26/256 (0.1016), which drifted 0.006 a step while running: now
    (|xVel| + 1) * 205 / 2048, plus 3/8 to round (with 4/8, 0.4 came to 103/256: 205 is
    a hair over 204.8). Each speed is then the nearest 1/256: 0.1 26, 0.16 41, 0.28 72,
    0.4 102; 0.8 is 205/256, the stun's 0.4 102.
- **A bug the field showed: the attack while dead or stunned.** oPlayer1 line 1223 skips
  every item action, the attack included, while dead or stunned. The cart took the
  press (sprite, image_index 0, speed 0.6, whipping) and only then stopped the whip, so
  nothing showed but the image: gspwhip's dead player kept 7.6 at speed 1 in the
  original (sDieLFall: 7.6 + 1 - 1 each step) and restarted at 0.6 on the cart. pl_attack
  now returns first when dead or stunned.
- **What stays (8.8):** the drift is about 0.0015 a step at worst. A 1-frame sprite
  (standing, jumping, falling) wraps at 1.0, so a drift there can wrap a step sooner and
  leave the run's frame one behind until the next wrap catches it: the battery's default
  run, 0.07 ahead after 70 steps, then a frame behind from step 105. blastpush stood 150
  steps at 0.1 and was 0.23 ahead when it ran. Only the frame drawn and, rarely, the
  exit's length by a step can follow from it: the whip, the ledge-flip and the arrow
  traps' flip test start from image_index 0.
- **The check's own traps:** the twin printed 0.1 added ten times (0.99999...) as 1.0000;
  it now cuts the index, not rounds it, and gives the sprite's frames, so the frame is
  compared modulo them and the gap is taken around them. The battery kept each run's
  first 5 lines, and the new line pushed batlr's items line out: 6 now.
- **Checks:** the logs' a field (image_index, image_speed, the twin's frames; "-" during
  the exit) compared by playercmp: the frame shown and the largest gap. transcmp compares the
  exit's length (the cart's repeated last step against the twin's sPExit until its index
  wraps). dmexa and g3_room: the frame matches every step (the largest gap 0.04), the exit
  23 steps on both, the room's 233 steps equal.
- **The full regression** (build/harness/fullreg_g3_9b2b.txt): every other comparison
  as G3-9b's (the rope run's log one step shorter: MAME's fixed frames, the code a little
  slower). The frame matches on every step in 157 of 177 runs; the other 20 differ on 1
  to 21 steps, all drift at a frame's edge: dseven (the original's ten 0.1s are
  0.99999..., under 1; the cart's 26/256 wraps a step sooner, then runs a frame behind),
  blastpush and brick (150 steps standing at 0.1), spwalk (0.3984 against 0.4 into the
  stun). The exit: 23 steps on both in g3_room and g3_roomx.
- **Room**: fixed $C000-$FAF2 (+221 bytes), bank 0 9,061.

## G3-9b: the transition room's screen and clock (2026-12-21)

Patch build/harness/patch_g3_9b.py and src/transition.asm (bank 0, entry 84). Step plan:
build/team/g3/w4plan.md (step 1 of 3; the icons and the room's art and actors follow).

- **The room is its own screen**, like the title's: no DLIs, 24 rows of 8 lines, the
  320A font at $D000. The original's room y 32-224 is exactly the 192 lines of the safe
  area: the box, the tunnel row and the floor's first row (where "MY HERO!" goes).
- **oTransition ported whole**: alarm[1] steps drawLoot -2 -> 0, alarm[0] the icons
  (each counter taken down in oTransition's order, drawPosX and drawPosY kept for the
  icons to come), the money climbing 100 a step to xmoney, either button hurrying until
  drawLoot 2 and the money are done, then the next level. The text: "LEVEL n
  COMPLETED!", TIME m:ss / m2:ss2, LOOT/KILLS NONE, MONEY $count / $money.
- **A 21st counter, damselsKilled** (G3-9a missed it: the transition's kill list has it
  before the shopkeepers). Counted when she's crushed in a solid with hp > 0, or dies the
  first time (DF_DEAD is the original's `dead`, which the spikes set too).
- **xmoney** is not "the money made this level": oPlayer1 adds the collected at the exit
  (line 1137) and any change to the money between line 2224 and its step's end (the
  collected trickling in). Shop buys, bets, kisses and the idol carried out by pressing
  up (line 1047) change the money without it. The cart counts it in tr_bank and tr_100.
- **The level's minutes and the game's clock**: the cart kept the level's living steps
  mod 2000 only (enough for noDarkLevel). Now LTM counts its minutes (2000 steps are 60.000
  seconds exactly), and GTL/GTH/GTM keep global.time the same way.
- **RAM between levels is full**; the counters and clocks moved to the stack page's
  bottom ($2140-$215B; the room's state $2160-$2174). The stack's deepest write over
  four heavy runs and a generated level was $01D4 (build/harness/stackmin.lua), so the
  stack keeps $2180-$21FF (128 bytes for a measured 44). sh_clear leaves the page alone;
  gn_init clears the counters and clocks. $5FE4-$5FF7 are free again for the RAM tables.
- **Checked**:
  - tools/transtwin.py runs rTransition1 itself (gmrun: the room's instances, its alarms,
    steps and draws; draw_text captured), from the state at the level's end.
  - tools/transcmp.py runs a level (playercmp), then compares the cart's room
    (playerlog's trans.log, a line a room step) with the twin's room.
  - dmexa's level (the damsel carried out) with a press at the end: all 233 room steps
    equal.
  - With 20 counters, xmoney 3,750 and money 4,100 preset (SPL_COUNT, SPL_XMONEY; both
    sides): all 159 room steps equal (the drain, NONE, the money, the hurry, the press).
  - The game cart through level 1's exit (build/harness/looptest2.lua, --genseed
    0x12345678): XS at the room is $45D318CD, so level 2 is made as before.
  - Screenshot: build/shots/g39/room0_3x.png.
- **Harness lessons**:
  - A write tap sees a read-modify-write's dummy write, so `INC` logged each step twice.
    The step counter is written once (LDX/INX/STX).
  - The cart's clock (oGame.time) stands still during the exit's animation (step 41
    repeats 32 times in its log): the room's keys are at time() - 1, as the player's.
  - The test cart restarts the level with the player beside the exit, and its clock
    restarts, so the script replayed from the top and the player left again and again
    (dmexa's 124 damsels in G3-9a). The logger now stops MAME when the room ends.
  - Free log letters were scarce: k, j and w were taken; the new field is l (xmoney, the
    game's steps, the level's steps).
  - The twin called scrClearGlobals at the exit's end: `global.testLevel != ""` is true
    for an undefined global. playertwin sets it to "".
- **A difference found (fixed in G3-9b2, above): the exit's length.** GM8 keeps image_index when the
  sprite changes, so sPExit (16 frames at 0.5) starts at the run's frame: dmexa's player
  enters it at 4.81 and the room starts after step 64, not 73. The cart waits a fixed 32
  steps. It moves the room's start, the TIME shown and noDarkLevel's seconds. Fixing it
  needs the player's image_index tracked in every state (the cart's ANIM follows only
  running, looking and climbing). Until then transcmp feeds the original's room the
  cart's own level-end state, so the room's logic is compared alone. (Correction: 4.81
  is the index after the exit step's advance; the frame carried over is 4.31.)
- **Room**: bank 0 9,057 bytes (the room 1,408), fixed $C000-$FA15, bank 2 13,585,
  bank 3 15,328.
- **The full regression** (build/harness/fullreg_g3_9b.txt, with the two room runs
  g3_room and g3_roomx added to fullreg.sh): as G3-9a's apart from the counters' 21st
  value, which matches wherever it is counted (the boulder runs crush a damsel), and the
  xmoney and clocks (l) match in every run. dmexa now ends at its room: the damsel matches
  on every step, and only the exit's invincible 999 differs (old). dmsteal2's cart counts a
  killed damsel at step 83: her flight has differed since step 63 (hp -5 against -4, old),
  and the cart's lands first.

## G3-9a: the loot and kill counters (2026-12-21)

Patch build/harness/patch_g3_9a.py. The transition room (G3-9b) counts these down as its
LOOT and KILLS icons, so they are built and checked first, on their own.

- **The original's globals**: gold, nuggets, goldbar, goldbars, emeralds, bigemeralds,
  sapphires, bigsapphires, rubies, bigrubies (treasure by kind), xdamsels, scarabs, idols,
  bats, snakes, spiders, skeletons, cavemen, giantspiders, shopkeepers. scrClearGlobals
  zeroes them at a game's start; the transition takes each back to 0 as it draws its icon,
  so nothing else resets them.
- **Where they are counted**:
  - Treasure, by kind: tr_value (bank 2) through TKCNT.
  - A damsel saved: dm_door2, which the carried and the walking damsel both reach. It
    already counted DMSAVED.
  - A scarab: scr_col.
  - An idol carried out (im_idcol) or sold (the sale in id_sale).
  - Kills: each enemy's death (en_bleed by type, bat_die, the giant spider's two, the
    skeleton's gone, the caveman's and the shopkeeper's first deaths).
- **countsAsKill** (oEnemy) is a byte a slot, kept in EN0T (a level-start table, free in
  play):
  - The spikes set it while the enemy's hp is above 0; the whip's hit clears it. en_new and
    en_init clear it.
  - kc_kill counts only while it is 0; kc_inc counts always.
  - The hanging spider always counts.
  - The shopkeeper counts when crushed in a solid with hp above 0, and on his first death.
- **The original's quirk kept**: a crushed caveman isn't counted. Only "dead the first
  time" counts him, and a crush skips that path.
- **RAM**: CNT $5FE4-$5FF7, beside EQF. The RAM tables are 4,068 bytes ($5000-$5FE3),
  not 4,060 as the screen shake's note above has it: they have grown since, so the first
  choice ($5FE0) overlapped them. The build now refuses tables that reach $5FE4. There is
  no slack left there: a table that grows has to move the counters.
- **Two branches out of range, fixed by trimming instead of a JMP**:
  - en_init's loop (bank 4): its repeated `LDA #0` and `LDA #$FF` are folded into the
    groups already holding A (6 bytes).
  - en_spikes (bank 1): the opening tests end in their own RTS.
- **The logs' c field**: the 20 numbers in the cart's order, from the twin's globals and
  the cart's CNT. playercmp reports "counters match every step" when any is counted.
- **The first regression found two hooks in the wrong place** (build/harness/wtapc.lua:
  a write tap with the return addresses on the stack, found them both):
  - id_sale is the idol's per-step test, not the sale: the count went up on every step
    of an idol's life. It is now at the sale itself.
  - The shopkeeper dies in his own step (sk_dead, bank 3), not the caveman's cv_dead. His
    count is now at sk_dead's first time, beside sk_murd; cv_dead counts cavemen only.
- **dmexa's 124 damsels are the harness, not the count**: the player carries the damsel
  out at step 42, then the test cart restarts the level with the player beside the exit,
  and each restart saves her again (once every 181 frames). The first count lands on the
  original's step. This restart is dmexa's old divergence at step 42; the transition room
  replaces it.
- **arrthrow's snake** is counted a step late because it dies a step late on the cart, a
  difference older than the counters.
- **The full regression** (build/harness/fullreg_g3_9a2.txt): identical to the ghost's
  apart from the new c lines; the counters match on every step of every run but dmexa and
  arrthrow (above).
- **Room** (KEEP_g3count9a): fixed $C000-$F9E4 (+27), bank 0 7,649, bank 1 15,506, bank 2
  13,556, bank 3 15,301, bank 4 15,692 (about 690 free).

## G3-8: the ghost (2026-12-21)

Patches build/harness/patch_g3_8a.py (tools) and patch_g3_8b.py, src/ghost.asm (bank 0).
Seed 79191 L2 with the level's time started at 4990 steps (SPL_LTIME, both sides) matches
the original in every field on every step but 5: the chill's message, the ghost made at
step 10 past the view's right edge, its drift toward the player, the kill at 85 (life
-99, invincible 9999, hidden), the skull's flight and the ghost's disappear. The 5 are
its y a pixel off (steps 33-37): the user's choice of an angle table and 8.8.

- **The twin had no ghost clock**: oGame's step adds room_speed to global.xtime while the
  player lives, and room_speed was a missing variable in the twin (0). It is 30 now; the
  only other reader is global.time.
- **Its numbers**: the ghost is an oDrawnSprite, so the skull it throws drew from Python's
  random in the twin; oGhost is in level_objs now (the level stream, the cart's too).
- **Its step**: the newest instance, after the enemies'; not in the step it is made (the
  twin's step phase takes its order first; the ghost's frame and collision do come in
  that step: GHE bit 7 for the one skipped step).
- **Its maths**: the distances to the player in 1/256ths (24 bits: its fractions kept;
  with whole pixels its y was off on 14 steps), both shifted to a byte, the ratio by a
  restoring divide, then KTC/KTS (cos, sin of atan(r / 256) in 1/256ths) as the major and
  minor steps, signed by the distances'.
- **Its skull** is made in the collision phase, after the steps: im_make's "new this
  step" bit is cleared for it (jar_step, since G3-7, honours that bit: right for the
  skeleton's skull, made among the steps).
- **invincible 9999** is $FF on the cart (one byte): it is never counted down while the
  player is dead; the log prints 9999 for it.
- **Art**: 19 distinct frames (the disappear every other frame: the user's choice), two
  parts each, in the sprite palette nearest its first frames' colours.
- **Room** (KEEP_g3ghost8): window block $80 202 of 214 (the ghost 114: 12 left), bank 0
  7,641, bank 1 15,434, bank 2 13,531, bank 3 15,283, fixed $C000-$F9C9. The full
  regression: identical apart from the ghost's run.
- **Not built** (the first two since: "The bones and the ghost's music"): the music's fade
  (oLevel.musicFade: the cave song's pitch lowered over 100 steps), the bones the kill
  scatters (cosmetic), the ghost from a third defile or a
  dark level's punishment; the HUD hidden at the kill (global.drawHUD).

## G3-7: the skeleton (2026-12-21)

Patch build/harness/patch_g3_7.py, src/skeleton.asm (bank 0) and bank 1's skel_step. Seed
56 L1 --start 300,232 matches the original in every field on every step: the fake bones
rising (the player near at step 0, the skeleton at the end of step 5), its 20 idle
steps and its walk ('20:-;30:r;200:-'), and killed by the whip ('20:-;1:r;20:-;1:a;150:-':
it hurts the player at 41, dies at 47, its skull thrown and broken), and killed by a
trap's arrow ('60:-;6:d;1:da;5:-;30:l;150:-': at step 106).

- **The fake bones** stay a still sprite; bank 0's sk_step (after the player's step: the
  player is the oldest instance, the bones step after it) triggers the rise and swaps the
  still sprite's frame (its table entry by x / 2, y); sk_anim (the animation phase, where
  GM8 advances image_index after the end step) counts the 6 frames and makes the
  skeleton at the 6th, its stream the level stream's state then, as a jar's spider.
- **The skeleton** (ET_SKEL 10, bank 1) is the snake's step with oSkeleton's rules; its
  boxes, bounds and activation box in the type tables (EBOXB 35, 36). Its frames in
  window block $80: the user's choice, every other frame (the rise's 0, 2, 4, the stand
  and the walk's 0, 2, 4 each facing both ways: 11 frames, 44 columns).
- **The skull** (the bones are oDetritus: cosmetic, not made) is im_make's, its speeds
  from the skeleton's stream. Two older bugs showed:
  - jar_step didn't skip a skull's first step when it was made among the steps (ESTAT
    bit 7, as hv_step does): it moved a step early;
  - it_gone cleared an item's GOFF entry by ECNT with no "no entry" test ($FF: made in
    play), as im_gone has: a broken skull stored into GOFF + 6 x 255 = $803A, inside the
    bank window: a bank switch, and the cart hung (CLAUDE.md's stray-store rule).
  - a thrown thing's hit (oItem lines 318, 405: obj.xVel = xVel * 0.3) was left out:
    the ported enemies hit die in their next step anyway. The skeleton's skull is made
    where that step moves it (an arrow: 2.4, 3 pixels), so the hit sets its xVel now
    (the item's x 77/256).
- **The art's room, measured**: 22 columns of window block $80, not the 44 estimated: a
  16-pixel frame halved for 160A is 2 bytes wide, not 4. The window's use is 74 of 214
  (140 free): the ghost's planned 96 fit, and so would the skeleton's every frame (44).
  The user's every-other-frame choice was made on the wrong estimate (mine); told the
  real cost, the user chose every frame (patch_g3_7b: 18 frames, 36 columns with equal
  images placed once; window $80 88 of 214). The three skeleton runs still match.
- **Room** (KEEP_g3skel7): bank 1 15,403 (981 free), bank 0 5,728, fixed $C000-$F9A4.
- **The full regression**: identical apart from the three skeleton runs, except dmexa
  (diverging from step 42 already) comparing a step fewer at its end.
- **Not built**: the bones' fall (they lie on the floor they were made on), more than
  one rising at once, the bones' pieces (cosmetic; built 2026-12-29).

## G3-6: the altar defiled (2026-12-20)

Patch build/harness/patch_g3_6.py. A bomb dropped on the altar (seed 54 L2 --start
408,472 '10:-;6:d;1:da;5:-;40:l;150:-') matches the original in every field on every step:
the message, favour -16, the head's alarm a step later, its hole, its six spiders and
their whole flight.

- **Where**: bank 4's ex_solid (a blast's, the boulder's) ends with ex_altar for a
  GK_SACL/GK_SACR cell: bank 0's kd_defile (message, scrShake(10), favour - 16, kaliPunish
  0: the head's alarm 0 = 1, then kaliPunish + 1), then the other half's GSOL entry found
  and ex_solid run on it, guarded (KBUSY) so its defile is off. The head's alarm in
  en_alarms after the tiki's; bank 0's kh_alarm makes the spiders as a jar's spider is
  made, the hole drawn as the tiki's (bl_ent: bl_tiki's GOFF entry part, shared).
- **The head's numbers**: oKaliHead is an oDrawnSprite, so the twin drew its spiders'
  speeds from Python's random. The twin's level_objs now has it: the level stream, the
  cart's too (as the jars and skulls).
- **36 rubble numbers, not 24**: the twin's runtime runs a destroy event before it marks
  the instance gone, so "with oSacAltarLeft" in the defiled half's destroy event meets
  that half again: its destroy event runs a second time (defile now off: 12 more rubble
  numbers), then the other half's. ex_altar burns the 12. Followed as the reference has
  it; whether GM8 itself does this is not checked.
- **An assembler trap (the toolkit's asm.py)**: `LDA (EXSL),Y` with EXSL at $4E39
  assembled as `LDA ($39),Y`, no error: an indirect operand must be zero page, and the
  high byte is dropped silently. The first build's search for the other half read the
  wrong pointer, so the blast's own walk destroyed it later, unguarded: two defiles, favour
  -32. The search uses PTR2 now. The assembler now refuses it on the toolkit's branch
  asm-operand-checks (8aac6a9, local: operands that don't fit their mode are errors; a
  forward zero-page name stays absolute). Spelunky's carts build byte-identical with it;
  it stopped Triangulum's build at a real bug (its FINDINGS, 2026-12-20).
- **An older spider bug**: spd_hop kept its test's x offset (+8) in ET0, which en_rand uses
  as its range, so the hop's "player left of x + 8" became "left of x + something". It
  showed when a head spider hopped with the player 6 pixels to its right. The offset is
  kept on the stack now.
- **The log's n field**: every live ported enemy, sorted. The e field shows only the
  level's own slots, so enemies made in play (a jar's spider, the head's) were never
  compared.
- **What the n field found in older runs** (open, none of it G3-6's): enemies outside the
  level's own slots were never compared, and ten fullreg runs show differences there:
  shopkeepers made from the level's things a pixel apart for 5-67 steps (g2_dcheat,
  g1b_swap63, g0gun, shopbomb, crime2), test-carried cavemen a pixel apart in y for 9-32
  steps (carry1, carry3, carry5), and an enemy made in play a step early on the cart
  (g1_crateblast's spider, arrthrow's snake, one step each). And one difference gone: a
  run's spider (slot 2, step 131) now matches, the spd_hop fix's doing.
- **With the damsel next to the altar** (--dmat 420,472), one step differs: her fall's
  yVel crosses 2 (0.2 + 3 x 0.6) a step apart, so she turns THROWN again at step 160, not
  159 (double noise).
- **Not done here**: kaliPunish 1 (the ball and chain) and 2 on (darkness and the ghost),
  built 2026-12-31 ("Kali's punishments"). The altar's own step (no solid
  under it, in view: destroyed and defiled a step later): built 2027-01-01 ("The altar that
  loses its floor"). The head's alarm counts even off the
  activation region.

## G3-5: Kali's sacrifice (2026-12-20)

Patch build/harness/patch_g3_5.py and src/kali.asm (bank 0). The damsel put on the
altar (seed 54 L2) and the shopkeeper's body moved onto it (seed 1 L2, injected by
build/harness/sactwin.py and saccart.lua) match the original in every field on every
step: the 20 still steps, the messages, the favour and kaliGift (the new `f` field), the
gift (a compass, a mitt), and with SPL_FAVOR presets every line 2 and gift: pleased,
happy, the Kapala, the full satchel (bombs 99), ecstatic, invigorated (plife +
rand(4,8)), devoured at -8 (the favour unchanged), and the first gift's search falling
through to the jetpack and the bomb box (SPL_EQUIP).

- **Where it runs**: oDamsel's last part (after her whole status chain, held included:
  a held damsel restarts her count) and oEnemy's between the spikes and the "moving
  projectile" (a stunned or dead caveman's or shopkeeper's body; no other Mines enemy
  reaches status 98 or 99). Both in bank 0 (ks_dm, ks_en: entries 48, 51), hooked from
  bank 3's dm_step and bank 1's cave_step.
- **The favour is whole in the Mines**: a body adds its favour stunned and half dead
  (caveman 2 or 1, shopkeeper 12 or 6), the damsel 8 (her x1.5 is for a status she never
  has). So a signed 16-bit favour, no halves. global.favor, kaliGift at $5FFA-$5FFC beside
  EQF (kept across levels, cleared by game_new).
- **sacCount needs a byte a slot**: EN0VXL, a level-start table nothing reads in play
  (PLAN: "a freed EN0 table, not EN0F"), counted up from 0 (en_new and en_init clear it).
- **The altar's place isn't stored**: the point that meets the altar is on one of its two
  cells, so oSacAltarRight.x is that cell or the next (GK_SACL's). The gift's y is the
  sacrificed instance's y - 8 (scrGetFavorMsg's `y` is the caller's: a quirk, kept).
- **The gifts' numbers are the caller's**: the damsel is an oItem, so the level stream;
  a body draws from its own stream. The flame, the blood and the poofs draw from the
  twin's non-level random, so they're cosmetic here (particles: DZ_FLAME, DZ_BLOOD,
  DZ_SMOKE for the poofs).
- **Messages**: KACC and KDEV with two new parts, $F8 (YOUR or THE) and $F9 (line 2 by
  favour), as $F0 puts the shopkeeper's name. A trap: MSGWH is a fixed-bank name (a zero
  page byte), so the assembler's first pass sized `LDX MSGWH,Y` as zero page and the
  second drifted a byte; the tables are MSKW/MSKL, read with `LDX.w`.
- **Sounds**: sndSmallExplode (voice t1) and sndCrunch (t0, the boulder's bricks and
  blocks: SN_BREAK stood in for it) from the original's WAVs, both LATE in sfxconv so
  the other effects keep their levels (the regenerated sfx.asm is otherwise identical).
- **Room** (KEEP_g3kali5): bank 0 4,693 bytes (+915), bank 3 15,179 (+431: the message
  parts and tables), bank 2 13,363 (+140: the two sounds), bank 1 +24, fixed +3.
- **Not done**: the defile (the altar destroyed: Kali's punishments; PLAN's
  kali-defile row). A stunned body and a dead damsel on the altar take the same code with
  another favour and weren't run. The shopkeeper run's shotgun, thrown by his injected
  death, lands a pixel apart (item friction, not the sacrifice).

## G3-4: the boulder as a solid (2026-12-20)

Patches build/harness/patch_g3_4a.py to patch_g3_4g.py. Four runs on seed 3 L2 from
104,376 match the original in every field on every step: the trap (the player crushed),
the walk away (the boulder rolls on, breaks the shop's wall, falls into a pit), and two
blasts (a bomb thrown at step 28 or 30 goes off against it; the second blast makes a
rock). Three more break push blocks (seed 21 L2, 28 L3, 10 L4, found by
build/harness/bscan.py): the boulder, the blocks and the solids match every step there;
what differs is listed below.

- **In everyone's solid tests**: box_solid and blk_query test the boulder's box (its slot
  .. + 31 each way) after the push blocks (BKHIT $FF); the enemies' fast tests fall
  through to the slow ones while a boulder exists (ORA BLS); the player's sideways moves
  stop at it; the k count includes it. Its own tests leave it out (BLS 0 while they run).
- **The crush** (pl_crush): the boulder in the player's place: life - 99, yVel -3, the
  death's sound, his gibs.
- **The second move pushes and carries the player pixel by pixel** (bl_ms): only when
  his box, widened by the move's pixels + 3, meets the boulder's; otherwise one plain move.
  Right and left push him unless a wall stops him; down carries him if he stands on it,
  else pushes him down; up lifts him and, with jumpTime under 10, gives him yVel -2.
- **approximatelyZero first**: a speed under 0.1 is zeroed before the move. Without it a
  spurious bounce came 1 step early.
- **Friction drift, two dead ends, then a 24-bit multiplier**: x 0.99 as 64881/65536 drifted
  high (the shop's wall broke at step 160, not 161); truncating drifted low (step 174).
  bl_mul is now a 24-bit fraction with rounding (+2^23), constants 0.99 ($FD70A4), 0.8,
  0.3, 0.2: both runs match.
- **Things at rest step again when it moves** (rest_clear), or the items on its path
  never notice it.
- **oLevel keeps the region about it active**: instance_activate_region(x - 32, y - 32,
  64, 64) every step. Slots (lva_bl) and the arrow traps (lv_traps' cell and box bits,
  now run every step while there is a boulder) count as active inside it. Missing at
  first: the damsel off the view survived being rolled over, and the arrow trap at
  576,464 didn't fire when the boulder fell past it at step 257 (both off the view).
- **oArrowTrapTest meets the boulder** while it moves: traps_coll's slot pass takes type
  58 with its sprite box.
- **Its own step comes after the level's treasure**: it moves twice a step (gameStepEvent,
  then its own step in instance order). It is made in play, so the level's treasure, made
  with the level, steps between the two moves. A loose treasure becomes a slot only when
  it moves, past every live slot, so after the boulder's. en_step now holds the boulder's
  step back (EAL1 of its slot) and runs it before the first slot after it that is not a
  level treasure (rank under 48), or at the loop's end. The gem at 344,360 is pushed on
  steps 165 and 166, not once. First read as a box-edge question in the treasure's
  right-side test; the twin's exact positions (SPL_DDBG's new X field) showed whole
  pixels, so it was the order.
- **The explosion destroys it** (ex_boulder after ex_damsel, the original's event order;
  bank 0's bl_blast): 3 x (4 numbers, rand(1,3), on 1 a rock with 4 more), 24 numbers, the
  slot gone, BLS 0, EXCHG set. oSolid's destroy event (spikes, torches, graves, lamps at
  x + 8 by it) left out: nothing of those can be in its place.
- **Push blocks among its solids** (bl_pblk after ex_gsol, the blast's order): not
  invincible, so under 1 a bounce, low a lift, else destroyed (their rubble's 12 numbers,
  the spikes at x + 8, y - 1 first) and xVel 0.1 nearer 0.
- **The twin takes each collision pass's box once**: playertwin's collision phase
  computes the instance's box before walking the targets, so a low brick's y - 1 earlier
  in the pass doesn't bring a push block into it. The cart's grid walk already used the
  starting box (its cells worked out first); bl_pblk now tests against the y kept at the
  pass's start (EAL0/EAL1 of the boulder's slot). Seed 10: the block at 304,224 goes at
  step 163, not 162.
- **The caches after the boulder breaks something**: bl_col now resets them as a blast
  does (ENVG + 1, NBCX $FF, no block rests). Before, only a blast's own pass did, so a
  block or a thing on a brick the boulder broke stayed up until something else moved.
- **A G3-3 bug: the side nudge's boxes missed their middle row.** box_map looks at 2 x 2
  cells at most, and the nudge's boxes are 8 x 32 (33 rows: three cells). Seed 10 L4 step
  170: a brick in the middle row on its right, no nudge, the boulder a pixel off for 12
  steps. Each box is now tested in two halves of 17 rows. Found with build/harness/
  bstap.lua (opcode-fetch taps in bank 0; cart RAM reads $FF from Lua, so the left
  result had to be inferred).
- **Spikes on the bricks it breaks** were already right: its bricks go through ex_solid,
  the blast's routine, which takes the spikes above (ex_spk now, shared with the blocks).
  The boulder breaks only bricks in its upper half (lower ones lift it), so a spiked brick
  needs a two-high step under spikes; no run has one.
- **What still differs in the push-block runs, none of it the boulder's**: seed 21's arrow
  bounces at -2.4 (frac 0.4: the round(2.5) double noise) and a treasure follows it a
  pixel off; seed 28's damsel counter (from step 64) and a jar (2 steps), and seed 10's jar
  at the level's start, differ on the last commit too (checked in a worktree of a1348bc).
- **A start point 4 pixels in the floor**: the idol's y (252) is its origin, 4 below a
  standing player's (248). The twin climbs out on its first move; the cart's player stays
  stuck. Start tests at the idol's y - 4.
- **Pushing a block that can't move, seed 10 L4 step 58**: the cart's player creeps into
  the block (the original's quirk, kept: FINDINGS 2026-12-03), but the twin's stays put.
  On the last commit too. Open: something in that spot stops the twin's moveTo; avoided
  in the test by walking 25 steps, not 40.
- **Not done**: things made in play before it (treasure ranked 48 on) step after it;
  oSolid's destroy extras.
- **Room and time** (KEEP_g3boulder4): fixed $C000-$F98A; bank 0 3,778 bytes, bank 1
  14,780, bank 4 15,455 (929 free), banks 2 and 3 unchanged. Headroom over the same 151
  runs against G2's (build/o1/headroom_g2.txt -> headroom_g34.txt, all of G3 so far: the
  tiki's alarm, the idol, the boulder's tests): median spare -552 cycles a step (-108 to
  -4,636), late steps 8,889 -> 9,349. The likely part of it: the enemies' fast tests now
  read BLS beside NNEAR on every call (an ORA each); folding BLS into NNEAR where it is
  worked out would take that back. Not measured apart yet.
- **The full regression**: identical to G3-3b's, plus the seven boulder runs
  (build/harness/fullreg_g3_4g.txt).

## G3-3: the boulder's own step (2026-12-20)

- **Its speeds at 8.16, checked against the doubles first** (a Python check like
  tools/scarab.py's): the fall from rest with + $9999 a step gives the doubles' pixels on
  every step (the one difference, 3.0 against 2.99997, moves 3 either way); the roll's
  x 0.99 at 8.16 (64881) misses 8 of its 218 steps by n = round(1/frac), 8.24 none. 8.16
  taken (the scarab's scr_steps, no 32 x 24 multiply a step): a miss moves a pixel only
  when the time lands on it.
- **Two moves a step, one pixel count**: gameStepEvent moves the moving solids by the same
  xVel, yVel and oGame.time as the boulder's own moveTo later in the step, so bl_ms works
  the pixels once (TIMEL + 1: the cart's pl_step counts the time after it) and bl_step
  reuses them. The first move tests no solid: the boulder sinks 4 pixels into the floor
  on landing and its collision event lifts it, as in the original.
- **A 32-pixel slot needs EBIG**: the first build's boulder fell through the floor; the
  fast solid tests assume a 16-pixel slot. en_load now sets EBIG for the boulder too.
- **Bank 4 can't hold it**: the boulder's code is 1,737 bytes and left bank 4 with 451
  free. G3-4 moves its step, moves and draw to bank 0 (PLAN puts G3's other rows there);
  its collision stays beside ex_gsol.

## G4: the shop measured before building (2026-12-22)

- **The plan's rows had gone stale:** two of G4's six (bullets against jars, the dice art)
  were built in G2. Check a plan's row against the code before estimating it.
- **The wall hurt is real:** seed 17 L2, SPL_CRIME=2, --start 640,416: his throw into the wall
  costs a life in the original (4 -> 3 at step 72), none on the cart.
- **His throw ends early on the cart** (--start 624,432: step 10 against 13), then he attacks 3
  steps sooner. The other run's throw doesn't show it. Cause open: his image_index isn't logged.
- **SPL_CARRY with --start can't test a dropped item:** the twin's item stays where the level
  made it, 424,40, until he throws the player. Pick one up in the run instead.
- **A second shopkeeper rarely matters:** `with oShopkeeper` skips a deactivated one, and only
  25% of shop levels (290 of 1,170) have the exit within a view of the shop, on a crime level.
- **A calm shop is already late:** seed 17 L2 with four bags, a median 62,185 cycles a step
  against two frames' 59,736. The goods' sparkle has to be drawn as one strip.
- **The sparkle's art:** the original's frames halved read as a "$"; the one drawn by hand at 4
  pixels reads as stripes (build/shots/g4/sparkle.png).

## G4-1 to G4-4: his throw (2026-12-22)

- **The throw's length was GM8's animation wrap:** past a sprite's end, image_index loses the
  sprite's length once a step. sShopLeft has one frame, so while he stands the count stays above
  it, and the throw begins at a later frame. The cart wrapped fully. One subtraction fixes it.
- **Everything held is let go as in the original:** the rock, the gun, the damsel and a caveman's
  body match on every step; the idol is 1 pixel lower from step 16 (8.8).
- **What still differs in g4a_wall2, g4b_rock, g4b_idol and g4b_dam** (one start, 624,432):
  the stunned player is 1 pixel lower from step 38 and bounces a step earlier (8.8: his speeds agree
  within 0.01 to step 42), so his state differs on 7 steps. The places meet again.
- **His dropped gun** (g4a_wall, g4b_gun, step 71): in the original he takes it back in the step he
  throws the player; on the cart the throw comes first and the gun waits 8 steps. Left as is.
- **g4b_dam's hp and counter** come from the test hook: her slot is made with hp 1 (the original's
  4). The game never carries her into a level.
- **An old fault found on the way: his bullets went through push blocks.** ept_solid only looks at
  blocks when NNEAR is set, and the bullets' pass never set it for the bullet: it used whatever the
  last enemy left. Seed 171 L2 shows it (a block at 544,496). Any new user of ept_solid needs
  en_near first.
- **A dead end:** the injected body at step 1, or with its status not yet 99, doesn't stay in the
  twin's hand (oEnemy lets go of anything under status 98). Inject at step 2, status 99.

## G4-5: each shopkeeper's anger (2026-12-22)

- **`angered` is set by his own ATTACK step, not by the call**, so a shopkeeper who isn't stepping (out
  of view) and is called every step adds + 3 crime every step while a bomb lies in the shop: seed 71
  L2, thiefLevel 128 at step 42 in the original. The cart does the same up to 127; past it the
  sum ran into the murderer's bit. Only "over 0" and the count down by 1 a level are ever read.
- **Which one attacks matches step by step** in six crime levels with both near (seeds 69, 71, 78, 101,
  120; build/harness/twoshop.py finds them), the crime too. They need the bomb thrown on the first
  step ("1:da"): the shopkeeper shoots the player before a later one.
- **A simplification:** two shopkeepers both over 160 pixels away from the caller on either axis: the
  first is angered, not the nearest.

## G4-6: the sparkle (2026-12-22)

- **Goods stand 16 pixels apart, so a run of them is one sprite**: n goods, 2n - 1 columns, every
  second one empty. Four sprites would cost four headers and four spr_emit calls.
- **The first version took 1,300 to 4,000 cycles a step** (it read the goods' list every step) and
  600 bytes of bank 3. Kept as a mask that is only made again after a pick-up, with its setup in
  bank 2, the same pictures take (median cycles a step; build/harness/spktime.py): a still shop
  1,074, the dice house 1,094, a parlour 792, after a purchase 1,895, a bag in the hand 3,294.
- **After a pick-up it is dear, and most of that is MARIA's.** Runs that lift a good take 2,900 to
  3,650 more a step (g1b_goodsthrow, g1b_l3names, shoppoor), but the routine itself only 1,400
  (build/harness/spkprof.lua times it and its parts). The rest is DMA: a strip lies across two zones, 32
  lines, in each of the step's two or three frames, and a gap in the run makes two strips.
- **What it does to play:** g1b_goodsthrow stood right at two frames a step (median 59,916 of 59,736), so
  its late steps went from 49 to 73 of 85; shoppoor and g1b_l3names were at three frames already.
- **A small saving kept:** the search for loose goods ends once as many are found as have left the
  shelf (150 to 450 cycles); the pictures are the same.
- **A garbled last sparkle, seen only in a close-up:** the strip's 21st column (186) is the
  parlour's first, and kz_art copied the parlour's frames in every level that wasn't a dice house.
  Only a parlour uses them, and it has one sparkle (column 1), so it copies them there alone now.
  The logs can't see this: a look needs every picture of every place checked by eye.
- **In a parlour the damsel isn't marked for sale at the first step**, so a check that finds nobody
  must wait, not switch the sparkle off.
- **What differs from the original:** a run is at one height and one phase; there, each good's
  height depends on its sprite's origin (up to 4 lines) and each counts its own frames.

## Room work before G5 (2026-12-22)

- **What is only read at a load packs well, and the unpacker was there already:** the RAM sprite
  block 4,096 -> 1,932, a test level's block 2,433 -> about 1,150, its characters 4,096 -> about 1,150,
  the level-complete icons 1,640 -> 1,286. The room's list images (512 -> 464) and the ghost's angle
  table (256 -> 230) don't pay.
- **The unpacker reads its own output back**, so it can't write MARIA's RAM directly: the CPU's
  $6000 (packed) and $6800 (unpacked), then a copy. Nothing at $6000-$77FF outlives a level.
- **MARIA's block $60 differs from level to level only in columns 215-254**, which are the character
  map's rows (they lie in the same pages). So the sprites could be unpacked once, at the boot, and
  a load would be 7 frames shorter. Left as it is: a tenth of a second, and a load starts clean.
- **dz_rand's low table repeated every 32 bytes**, and the high one is y EOR a function of y >> 2:
  checked for all 256 before the tables were cut (patch_r2.py).
- **--measure didn't build since the dark levels:** its digits are in palette 1, which the dark dims, and
  the build refused that. It is only a test build's look: allowed now.
- **A picture can differ by one pixel at (146, 32)** between two builds with the same art: a palette
  write under the message row lands a pixel later or earlier with the DLI's timing.
- **The regression in a copy:** build/harness/regtree.sh OUT copies src, tools and the harness to
  build/regtree and runs everything there, so the project can be edited meanwhile.

## A1: the enemy block's art by level (2026-12-22)

- **The block has two runs big enough for the boulder and the skeleton together (68 columns):** the
  caveman's, exactly 68, and the giant spider's, 112. So one base column a level does it, and
  no art moves. Three kinds at once are what doesn't fit, not a count of columns.
- **The caveman and the giant spider come only from the generator**, and a held caveman is dropped at
  the exit, so what a level's list holds at its start is all it will need.
- **The hole under the boulder can't move with it:** the Kali head draws the same 8 columns.
- **CPU RAM nothing touches after a load:** $65B6-$69FF and $6FB6-$733F (gapuse.lua, taps on every
  write and read in play). The unpacker needs its output readable, so it unpacks there.
- **How often a level is over:** 6 of 399 (1.5%), against the 4.6% estimated on 2026-12-04, which
  also counted the dice and the caveman and spider as movable pieces of any size.
- **Pictures against the build before:** 372. The boulder's and the skeleton's runs the same;
  Kali's run 7 with 1-3 pixels at (166, 32), the interrupt's timing again; the seed 3 trap run 2
  whole pictures, the same scene with the view about 3 lines further: a snapshot at another point of
  the scroll, no boulder in them. The runs' logs are the same.
- **Two traps in the checks, not in the game:**
  - gencmp.py runs side by side shared build/gen/s0 and compared one seed's cart with another's
    twin ("DIFFER" on everything). `--tag` gives each its own folder.
  - looptest3.lua moved the player at frame 201; a level made twice is ready at frame 259, so the move
    was lost and the test timed out. looptest4.lua waits for the level.
- **stbuild.py's --verify, --measure, --prof and --fixed do nothing without --game**: the scroll test
  comes out, with no message. Compare the checksums.

## A2: the ghost streamed (2026-12-22)

- **The plan's figures were too high:** a slot is 6 columns, so two take 12, not 24; the art is 1,368
  bytes (19 different frames of 72), not 5,184; a copy is about 900 cycles, not 2,000-3,000.
- **Packing isn't worth it here:** 1,003 bytes at best (by columns; 1,107 by rows, frames as
  differences worse), which saves about 300 after the code, and needs 1,368 of RAM.
- **Every left frame is a right one mirrored** (6 pairs), but the mirror table costs 256 bytes: 176 saved.
- **The cost in three scenes** (this build against the one before, step by step): median -20, -64 and
  -17 cycles, mean +201, +92 and -26, 95% under 1,500, the most 2,524.
- **Pictures that differ are snapshots one step apart** (a web's flight, an arrow's, the scroll):
  the art in them is the same.
- **scar1 is a dark level** (fullreg.sh's run2 passes --dark): without it there is no scarab in the scene.

## G5's plan: what the equipment lacks (2026-12-22)

- **The twin plays every piece of equipment already** (SPL_EQUIP, SPL_CARRY): nine scenes run, each
  differing from the cart exactly where the effect is missing (build/team/g5/plan.md).
- **An unbracketed `a or b and c`** is in three lines of the whole source: paste's two (oItem 532, 568) and the
  Tomb Lord's (scrEntityGen 452). gml.py takes `and` first. For paste that can't be right: every
  bomb thrown sideways would latch onto the nearest enemy, touching nothing. GameMaker 8's own rule isn't
  confirmed: its manual page couldn't be read, and the Studio one lists the three operators on
  one line, but `+` and `*` too.
- **The cart shows what is inside bricks** (gems, items), which the original hides without spectacles.
- **Long falls for the parachute:** L2 seed 28, column 7, 24 cells; L1 seed 31, column 35, 20.

## G5-1 and G5-2: shoes and gloves (2026-12-22)

- **Two old gaps found on the way, neither from G5** (both the same in the build before):
  - **Webs stop only enemies, bombs and arrows** (fixed the same day: below). `wb_coll` (src/mines.asm) skips every type from ET_TRS (20)
    up: right when only treasure was there, wrong since the items came (24 up). In the original
    oWeb stops treasure and every item not held but a rope. A rock thrown at L1's web (seed 79191,
    `SPL_CARRY=oRock --start 200,328`, `5:-;2:r;1:a;40:-`) stops at x 213 there and flies on here; the gems
    of a giant spider stomped dead in its own web stay in it there and scatter here. The bomb scenes
    never showed it: the blast takes the web first.
  - **A giant spider leaves no paste** (gl_die, "not yet" since 2026-12-02; oPaste exists since G1).
- **The shopkeeper's flight is a pixel lower for a few steps** after some stomps (g5_spsk, step 31), so he
  may take his gun back a step or more later. The same without shoes, on the build before.
- **A jump straight up under a ceiling** can differ by a pixel (the start position, `10:-;10:j;30:-`, step 13):
  put down to 57 being just under itself in doubles. **Wrong, and fixed in G5-3:** it was the -3.4, in
  any jump, ceiling or not ("G5-3: the jetpack, and x.4 going up").
- **playercmp.py never ends when the player dies well before the script does:** the cart goes on to a new
  level and its step count starts again. Cut the script a few steps after the death.
- **looptest4.lua needs a `--genseed` cart** (no title screen); on the plain game it times out in phase 0.

## The webs and the things (2026-12-22)

- **The fix:** `wb_coll` names the types it leaves out instead of stopping at ET_TRS, skips the held slot,
  and for a thing clears only the 8.8 speeds (`cv_ysetx` writes ECFL, which the damsel and the guns
  use for their own flags). 36 bytes of bank 1.
- **Where a web test must start:** L1's web is at 216,328. A start at 188,328 is in the wall and at
  232,328 a throw falls under the web; `--start 216,324`, inside it, tests every thing.
- **The damsel's hp field** differs in web_dam from step 0: `SPL_CARRY` gives the twin's no hp. Her path is
  the original's; the build before let her fall out.
- **A rock's later bounces** differ by a pixel after it leaves a web (as on the build before).
- **Cost:** things in a row with a web are now tested too: 16,867 -> 17,026 late steps of 29,150 over
  the same 227 runs.
- **Checked:** the 1,685 earlier regression lines unchanged; every kind of cart; the loop test on three
  seeds.

## G5-3: the jetpack, and x.4 going up (2026-12-22)

- **Half of all jumps were a pixel off for a few steps,** and had been since the first player tests,
  accepted as float noise. moveTo moves a speed's fraction as one pixel every round(1 / frac) steps. At
  x.4 that is 2 or 3 by the last bit of the double: every rise begun at -4 or slower (a jump, a hang's
  jump, the jetpack's -3) passes -3.4, -2.4, -1.4 or -0.4 a hair under x.4 (3 steps); one begun faster
  (spring shoes -6, a web's -7) a hair over (2 steps). The cart always took 2.
- **The rule was found by listing them** (build/harness has the patch, patch_x4b.py): seven starting
  speeds (-1 to -7) with 0-13 steps of held jump, 28 kinds of x.4. The one exception is a start at -1,
  which nothing does (the thrust's -1 has yAcc -2 with it). So one byte is enough (`RISEV`: how the rise
  began), and 29 bytes of the fixed bank.
- **Why it hid:** the difference shows only when the time at that step is a multiple of one of the two
  and not of the other, and most scenes jump once, at one moment. jt_10 to jt_15 are the same jump at six
  moments: 4 of the 6 differed before, none now; six with spring shoes, none.
- **Left:** after a head bump the speed comes from * 0.3 (0.9, 1.1, 1.4 ..), a hair off the other way
  (jet_refill, step 180: a pixel for the fall). Rare noise, accepted.
- **The level's stream proves the spark's draws:** jet_blast flies, then blows up a wall; its rubble and
  loot are the original's only if the sparks took their seven numbers each, in order.
- **A web's jump hides its start:** -7 is cut to -1.4 by the web's friction before move_y sees it, so it
  looked slow and gspjump came out a pixel off (it matched before). `pl_webjump` marks the rise itself.
  Six web jumps at six moments (jw_10 to jw_15 by hand, `--start 216,328`): every step.
- **Things at rest skip the web pass** (nothing to stop). Not measured apart; it didn't show in the late
  steps (below).
- **Branches at their limit:** the inserts in ps_jump and wb_coll both pushed a branch past 127 bytes; each
  now goes through a JMP.
- **playercmp's rope at 200,120 never reaches the player** (its foot is at y 116): "up" there only looks
  up. For a climb: `--start 613,104 --script "10:-;24:u;..."` (L1's ladder at x 616).
- **Checked:** the full regression (16 new scenes). Of the 242 earlier ones only these changed: the
  jetpack's own lines now match (g5_jet, g1b_swap63, g1s_jet, g1s_swap, g1s_swap2; g5_cape as far as
  kJumped goes, its cape is G5-4's), web_gems lost its last pixel, and w23_pick's log ends a step
  earlier. Every kind of cart; the loop test on three seeds. Late steps over the same 227 runs: 16,867
  (G5-2), 17,026 (the web fix), 17,038 of 29,150.

## The damsel's kiss hung (2026-12-22)

- **Reported by the user:** a note hangs in the room at a level's end when the damsel is there.
- **Cause:** effects on POKEY's channel 4 left its silence to the music, whose player writes the channel
  every frame. The room stops the music (`MU_STOP`), and sndKiss is its only POKEY effect. Its ninth and
  last frame is a tone at volume 1 (`AUDC4` $A1), and nothing wrote the channel again until the next level's load.
  The steps' sound (TIA 0) never hung: the TIA's voices are silenced at their end.
- **Fix:** `sp_mu` in src/sound.asm: with `MU_ON` 0, the end of an effect on channel 4 writes 0 (9 bytes of
  bank 2). With the music on, as before.
- **Seen in MAME** (build/harness/hungnote.sh and .lua: both chips' volumes a frame, in the room with and
  without her): $A1 from step 83 to the end before; $00 one frame later now. The room still matches the original
  on all 233 steps.
- **Any new sound for a screen without music** would have hung the same way; now it can't.

## G5-4: the cape (2026-12-22)

- **The palette:** by its kind the cape fell in the player's palette (7: two oranges and a cream) and
  was lost against him. The original's is bright yellow. Palette 0 (the bricks' browns and the veins' gold) is
  nearer in all five frames measured and sets it apart; the highlights' white goes. The item on the
  ground keeps palette 7.
- **Open, 0.7% of the steps round the other way:** yFric 0.5 on the fall's speeds gives doubles a hair
  over or under, over a dozen speeds with no one rule (build/o1/wt/build/x5.py). Left, as noise: a pixel in
  cape_tog (step 31), cape_hang (103) and cape_boom (62, after a head bump), a landing a step apart in
  the last two (so the open flag differs there for that step). The other five scenes match every step.
- **g5_cape never opened it:** the player lands before the second press, so it passed without a cape too
  (written before the cape was). Six of the new scenes open it (5 to 40 steps each); cape_web checks that a web's
  press leaves it shut. Look at the `y` field before trusting a scene.
- **A start in a wall:** `--seed 31 --start 568,40` kills the original's player at step 0; no scene there.
- **Contact sheets shrunk by a viewer change colours:** thin yellow veins looked red in one frame of 24. The
  full-size frames had the same counts of each colour.
- **Checked:** the full regression (7 new scenes; no earlier line changed). Late steps over the same
  227 runs: 17,038 (G5-3), 17,138 of 29,150.

## The dice's scraps: MARIA reads below $4000 (2026-12-23)

- **Reported by the user:** corruption above and below a die in its zone, and over the shop's dollar signs.
- **Cause:** the shop art was in MARIA's RAM block $40. A sprite across two zones has a header in each, and the
  lower one's lines past the art read the 16 pages below its block: here $31-$3F. This cart has nothing
  there. A console reads whatever is on its bus; MAME reads zeros, so it never showed here. Dice at rest
  are on the zones' lines, and clean; held, flying or rolling ones not. The sparkle always straddles (goods'
  y - 12), and the parlour's heart rises through the lines.
- **Shown in MAME** with build/harness/openbus.lua (PC_LUA): MARIA's reads of $2800-$3FFF answered with junk, and
  counted by page. Before: thousands in the dice house, the parlour and both plain shops tried. Now none, in
  six shop scenes and in three runs of the loop test.
- **Tried first and wrong:** pages $70-$7F, columns $D6-$FF, taken for free. They aren't: the character map is 34
  rows from page $50, so it runs to page $71. The bottom of the terrain went blank. playercmp saw nothing (it
  compares the game, not the picture); a look at the snapshots did.
- **The rule:** a block for sprites that move needs zeros in its columns 16 pages above and below. Of MARIA's RAM
  only $60 has that (columns 0-213). The dice, ROLL and its arrow, the heart and the sparkle's strips (51 columns)
  went to window block $80 (111 of 214 used). The kiss's frames stay in $40: she stands on a tile.
- **It gave room back:** no copy of the dice's and the sparkle's pictures. Bank 2 went from 299 bytes free to 726,
  with the damsel's fixes below in it.
- **Check:** build/harness/buspics.sh and .py: the old cart, the new one, and the new one with junk, frame by frame.
  With and without junk every frame is the same; so are the old and the new but for one pixel.
- **That pixel is not from this:** on raster 32, the playfield's first, one pixel at the HUD's end comes and goes in
  both builds, on different frames (an interrupt's jitter by a cycle or two). Seen, left.

## The damsel left lying on the door (2026-12-23)

- **Reported by the user:** carried to the exit still dazed, she fell down there and disappeared later; then,
  thrown down from the ledge twice and picked up at the door, she lay a while before walking in.
- **Cause:** `dm_pdoor` (carried onto the door) moved her to the door's middle and called `dm_door2`, which marks
  the slot in EK as saved and leaving. It never set EK: that was whatever slot the last step ended on. When
  that was hers, all went well (every scene till now). Else she lay there THROWN till she woke and ran in, and
  another slot got status 4, no speed and the "gone" flag. She was also counted twice as saved. Fix: `STX EK`.
- **Why the scenes missed it:** they had her in the slot worked on last. build/harness/ledgefuzz.py (random throws from the
  ledge by a door, pick-ups, then onto the door; ledge.py finds the levels) hit it in 9 of 70 runs (one more
  differed by a landing a step apart, left as noise). After the fix, 59 new ones: none ends another way. lf103, lf117 and
  lf225 are in fullreg.sh.
- **Found on the way, the hurt hands:** an arrow hitting the player with her in hand: the original throws her off (line
  1987), the cart only let go, and she sank slowly, IDLE. GAME.md said that line never runs. It does when the
  hurt comes after line 606 in the same step. Now for every held thing (`im_hurt`; fm1, fm1s).
- **Found on the way, her box:** GM8's box follows the sprite: lying dazed she is 2 pixels wider on each side than
  standing. The cart had one box, so at the edge of the reach the original picked her up and the cart jumped.
  Now by sprite for the pick-up, a thrown thing, a whip and a blast (52 bytes each in banks 1 and 2).
- **What the original does with a dazed damsel:** carried onto the door she goes in at once, dazed or not. Let go
  there, she lies till her count is out (120 after a throw; what was left of her 200 when the player is hurt), then
  runs in. If the player leaves first, she isn't saved.
- **A die thrown twice is a crime:** oDice's step, `if (rolled) scrShopkeeperAnger(0); // NO CHEATING!`: one that
  has its number, thrown again before the bet's result. The cart does the same (g2_dcheat).
- **Checked (with the cape, G5-4):** the full regression: no line of an earlier scene changed; the five new
  scenes (lf103, lf117, lf225, fm1, fm1s) match every step but for the exit's invincible (998 there, 0 here: known). Every kind of cart
  builds; the loop test (level 1, the room, level 2, a new game) on three seeds, with junk on the open bus. Late steps over the same 227
  runs: 17,038 (G5-3), 17,175 of 29,150.
- **The twin's pick-up gesture** (tools/playertwin.py) counted her as in reach after she had gone in, so down +
  button 1 there did nothing, where the cart jumps. The gesture is ours, not the original's: now the twin asks canPickUp too.

## G5-5: the parachute (2026-12-23)

- **The first step:** made in the player's step at his place before the move, and its own step comes the next time, so
  for one step it stays behind (5 pixels in pr_fall). The used one, made the same way, falls from the step after.
- **Two old faults of the thrown rope,** seen because the parachute's scenes throw one in mid-air (the same without it):
  - Out of the view it stopped for good: thrown while falling fast, it hung in the air and no rope came. oItem's step
    has `or type == "Rope"`: a rope's runs out of the view too.
  - At the top it turned a step early: -12 + 20 x 0.6 is -4E-15 in the original, so yVel >= 0 fails there once.
    Scenes till now had a ceiling. Now rp_fall, rp_fall2 and pr_rope match every step.
- **Left:** friction in 8.8 drops a slow drift a step early (0.125 x 0.8 is under 0.1, 0.131 x 0.8 isn't): a pixel in x now
  and then under it, as with the cape. In 7 of 11 falls in one shaft (seed 28, level 2) a jar at the active region's foot falls in the
  original only; with the cape alone too (nb_c2): the known edge timing.
- **Also seen, not from it:** at a death the original's clock runs one step more than the cart's; a dead body's
  fallTimer differs by 1 in some bounces (yVel 0.0013 against 0).
- **Checked:** the full regression (14 new scenes; of the earlier ones only g5_para changed: it matches now). In all the
  parachute's scenes the parachute, open and used, matches at every step (`y`), and the player too but in pr_dam: dead,
  off a wall, his xVel is -0.0781 there and -0.075 in the original, so he is a pixel nearer a snake at step 79 and it
  hits the body (up to 21 pixels apart after). Rounding, left. No read of the open bus in pr_pic. Every kind of cart; the loop test on three seeds. Late steps
  over the same 263 runs: 18,698, now 18,727 of 34,553; the spare time's median about 170 cycles a step less.

## G5-6: the compass (2026-12-23)

- **An arrow nobody could see:** the original draws the lower arrows only when exitY > the view's top + 240, and the side ones at
  the exit's height. An exit exactly at the foot gets a side arrow just out of view. With our 176 lines the camera comes to rest
  there: standing at y 376 the view starts at 288, and most exits are at y 464. In cp_right and cp_left2 no arrow showed for the
  whole run. Now >= : the lower arrow.
- **The small arrows** make way for the message at the original's foot (y 216). Our messages are in the HUD's row, so they
  aren't needed here; kept as the original's.
- **Never above:** in the 30 levels looked at (levels 1 and 2, seeds 1-15) the exit is at y 464 or 496, and the view starts at
  368 at the lowest, so the original's missing upper arrow never matters here.
- **The cost,** the same 393 steps with and without it: the median step about 1,000 cycles longer, late steps 32 -> 33.
- **Checked:** the full regression: every earlier scene as before, six new ones; the arrow right at every build in them all, and in ten
  scenes beside them (every arrow, big and small); the exit's place the original's. Every kind of cart; the loop test on three
  seeds, no read of the open bus. Late steps with nothing worn, over the same 277 runs: 21,055, now 21,084 of 37,126.

## G5-7: paste (2026-12-23)

- **An old fault in "the nearest enemy", fixed:** `exl_abs` (|A:MT0|, banks 1 and 4) took the high byte of a negative number from
  MT1, where its callers had left something else. Past x or y 256 an enemy just right of or below the thrown thing counted as
  159 pixels off, so a hit could go to another one. Found by a bomb thrown at a bat (seed 39) that went onto a snake
  215 pixels away. It wasn't paste's: any thrown thing's hit chose this way, and so did the explosion nearest the player
  (bank 4's copy) and the arrow nearest him (bank 1). In g4b_gun a snake was counted killed at step 73; the original counts none,
  and now neither do we.
  **A wrong guess on the way:** a sum of squares over 65,535. It can't be: each side stops at 159 (50,562 at most).
- **An explosion frees a stuck bomb,** missed at first: with two bombs on a snake the second one stayed for a step too long.
- **Tests that tested nothing:** in the first two rounds nearly every bomb met a wall or a ceiling before the enemy, and all matched.
  Only stuck.py, which compares how the bomb and each enemy move, showed that just one had stuck to anything.
- **A caveman's body can die early** (pt_carry; the same without paste): bouncing, its speed is exactly 0 for a step at the top
  here, and in doubles not quite, so it counts as lying still and the kill is counted some steps sooner. Left.
- **Pressing a button after a death** starts a new game, so a test script that does it never ends (playercmp waits 10 minutes).
- **Regression** (fullreg_g57.txt against g56): eleven new scenes (pa_pick, added after it, was run on its own); of the old ones g5_paste now matches, the bombed and stomped
  giant spiders' items too but for a pixel of the flying paste in 8.8, and g4b_gun is nearer; every other one as before. Late steps over
  the same 283 runs 21,740 -> 21,799 of 38,682. Eleven kinds of cart build; the loop test on three seeds: no warnings.

## G5-8: the spectacles (2026-12-23)

- **What is in the bricks:** 144 generated levels, levels 1 to 4: 1,171 big gems and about 50 items (mattocks, bows, capes, mitts ..), always in an
  oBrick; 8 a level, 0 to 17.
- **The plan's hook for a cleared cell wasn't needed in cell_fix:** one look over the table after a blast (or the boulder) covers its cells.
- **Against the original:** fifteen scenes, every step the same but the one where it takes effect: with spectacles the original shows
  the things from a level's second step, and a step after they are bought. The cart shows them at once.
- **The test's first version read the cart's RAM through the bus** and met the CPU mid-fetch ($FF and a rules warning): "The level
  loop" above had it already. brickvis.lua reads the save item.
- **playertwin.py's --png never worked** since `a` got a second use in its loop: fixed.
- **More than 16 push blocks, open:** 2 levels in 360 (level 4 seed $E624067E has 18, level 3 seed $87B9AAC9 20). The BRK in
  lb_pushes doesn't stop anything: `irq` is an RTI, which comes back a byte into the next instruction. The level plays, with
  no push blocks at all (NBK 0 in both). lbcmp's model stops there with an assert (level 2, seed $3C6F1594: 17). Fixed the same
  day: the next section.
- **Regression** (fullreg_g58.txt against g57): every earlier scene the same (two ran one step longer), sp_buy and sp_gem equal at every step. **Late steps fell**
  over the same 294 runs, 23,456 -> 22,223 of 40,645: what is hidden is not drawn. Eleven kinds of cart build; the loop test on three seeds: no
  warnings; the builder and its model the same on 24 levels.

## Levels over the port's limits, made again (2026-12-23)

- **The survey:** the original's generator over 2,536 levels (1 to 4, one in five allowed to be dark) against each of the port's
  limits. Most seen, and the limit: things 85 of 160, enemies 21 of 32, parts of still things 63 of 96, characters 56 of 83, deep
  stacks 18 of 32, layers 2 of 4, treasures 45 of 48. Over: **push blocks** (16) in 4 levels, the most 18, and **solids** (800
  standing) in 2 (level 3 seed $0162BA52: 814, level 2 seed $004319D8: 848). With the two known before, push blocks go over in 6 of
  about 2,900 levels.
- **What a full list of solids did:** gsol_add's BRK doesn't stop anything either (`irq` is an RTI): it came back into the middle of
  the next instruction, wrote a stray byte and went on with a corrupt list.
- **The fix** (the user's decision): the level is made again. Too many push blocks or treasures: at the end, in gen_cap, from
  the random numbers as they stand, like the art's cap. A full list (gsol_add, off_add): at once, in gen_over, from the number after
  the one the attempt began with, so that the twin needn't stop at the same roll. The builder's own BRKs stay: nothing reaches them.
- **A trap in the assembler:** `#>GGRID+6` is the high byte of GGRID+6, not the high byte plus 6: `<` and `>` take the whole
  expression after them. The scan ran round all of memory and no level finished. It is `#>GGRID+$600`.
- **Checked:** the eight levels known to be over, one ordinary and 38 more seeds (six with dark levels allowed): calls, grid,
  things and solids the same as the original's code. The level builder on the eight: the same. The survey again on 2,113
  levels: nothing over (push blocks 16 at most, solids 792). Four of the eight on real carts: they play on, with 13, 11, 5 and 10
  push blocks. Seven kinds of cart build, and seven more with a set seed; the loop test on three seeds, no warnings.
- **Cost:** 118 bytes of bank 5 (15,439 of 16,384), 5 of the generator's RAM ($7E59, $7E5A, $7E6D-$7E6F), one or two frames a level.
  A level made again takes about 0.7 seconds more when its list filled, 1.7 when it was made whole first.
- **Regression** (fullreg_caps.txt against g58): the same on all 2,220 lines, the late steps too.

## G5-9: the machete (2026-12-23)

- **The RAM tables had no check at their end.** Eight more bytes of them ran over the dark levels' variables (DKLN, $5FE8 up), which
  then wrote over the end of PFPG: the attack's frames came out as stripes. No comparison saw it, only the pictures. stbuild.py stops now
  if the tables pass $5FE8; they are 4,072 bytes, right up to it: **none free**. The whips' x offsets went to the fixed bank (WOFF).
- **The slash is one box for its three frames** (the sprite's own, 29 by 24), so only its life and picture need the frame.
- **An old gap, found by the shopkeeper's scene** (the plain whip has it too): he is stunned and touching the player when struck. The
  original's whip event wakes him (ATTACK) and his collision with the player, later in the same step, throws the player at once; here
  the player's collisions come first, so the throw waits a step, and the player may have fallen away. Left.
- **Not a fault:** the scene that starts by a shop differs from the step after the player's death: the attack pressed when dead starts
  the twin's game again. The same without a machete.
- **Checked:** eleven scenes; the whips, the slash's frames, every enemy's hp and the webs left the same at every step (three scenes a
  pixel off from the 8.8 walk before the swing); pictures of each step both ways against the original's. Seven kinds of cart build,
  and three with a set seed: the loop test on those, no warnings.
- **Regression** (fullreg_g59.txt against the last, fullreg_caps.txt): the 297 earlier runs the same, but for g5_mach, which matches now.
  Late steps 22,570 of 41,147 against 22,537 (0.1 of a point), the mean spare lower by 61 cycles.
- **The regression's report could come out before its last runs ended:** fullreg.sh's `wait` lets eight go on, and the last one before
  the report was that one too, so seven of the ten new scenes had a heading and nothing under it. They had run and matched; it waits for
  all of them now (`builtin wait`). A heading with no lines is not a pass.

## G5-10: the mattock (2026-12-23)

- **The break's roll is on the level's random stream.** The twin drew it from its own numbers at first (oMattockHit was not among
  playertwin.py's level objects), and the walking scene differed from the first dig on; with it there, it matches.
- **A trap's arrow freed by the dig fell a step late.** An unfired arrow trap drops its arrow when destroyed. A thing made among the
  steps waits for the next (ESTAT bit 7), but the dig comes after all the steps, so the arrow waited twice. `ar_new` leaves the bit
  clear when the mattock is what digs (BLCOL 4). A bomb on the same trap matched before and after.
- **A wide thing thrown right beside a push block ended 2 pixels too deep** (a crate, the compass, shoes, this head): im_solid looked
  only at the static solids. Closed for all of them; eight things thrown to the side, one up and one left tried.
- **The RAM tables have 31 bytes again:** the whips' boxes (WBX0-WBY1) moved to the fixed bank (tables 4,040 bytes, to $5FC8).
- **Not faults, looked into:** a snake on a dug push block hurts the player at x 451 and not at 452 in both games, so a start with the
  8.8 pixel in it can go either way; the clock is a step apart after the player's death (known); the angry shopkeeper by the start
  lands a pixel off without any mattock too, and what follows from it differs; the player thrown by him drops the mattock, and the whip
  used in the air is the plain one, in both.
- **Checked:** 34 scenes: the whips, the enemies' hp, the solids, the items and the treasure at every step (those that walk before the
  swing with the known pixel); the head and the mattock carried out through the exit; pictures of the swing both ways and the break
  against the original's. Seven kinds of cart and three with a set seed build; the loop test on those, no warnings.
- **The full regression** (fullreg_g510.txt): of the 317 earlier results all are the same but g5_matt and g5_matt2, the mattock's own from before
  it was built, which match now; late steps 23,372 of 42,501 against 23,381 in the same runs with G5-9.

## G5-11: the HUD's equipment (2026-12-23)

- **The hole pages work for the HUD:** page $90 is read only by a zone that isn't holey, and the HUD's is the one zone no sprite can be put
  in (se_place leaves zone 0 out), so its art costs no column of the scarce blocks. Seen in MAME; the Pocket still to confirm (the room
  between levels already uses $B0 and $F0 the same way).
- **Converted, the original's icons are hard to read** at 8 wide pixels (the shoes, the compass), and full ones over the picture get lost
  in the bricks: hence the small ones by hand.
- **Headers off the screen aren't free.** The first build kept ten icons' headers always, those not had at x 200: MARIA reads them all the
  same, on 16 lines of every frame, and the late steps went from 24,773 to 25,255 of 46,144. The list ends after the last icon now.
- **playerlog.lua read the messages at their old address** in that run: with equipment the icons' bytes broke its lines, and many scenes
  compared only the steps before a message. It follows the lists now; the run was made again.
- **The messages' lists were right behind the HUD's,** at $1918: the longer list would have run into them. They moved to $1948.
- **Not faults:** the new game's frame in the loop test changes from build to build (its level is seeded by when the button is pressed);
  looptest4.lua times out on a --measure cart, before this change too.
- **Checked:** pictures of the row in six situations and through a message, a purchase, the exit and a new game; seven kinds of cart
  and three with a set seed build; the loop test on those and on one with everything, no warnings.
- **The full regression** (fullreg_g511.txt): all 351 results the same as G5-10's, line for line; late steps 24,801 of 46,144 against 24,773.

## G6-1: the exit's sprite, the climbing sound, blocks and what they hold, bloodied spikes (2026-12-23)

- **No red in the background:** a row's runs have palettes 0 and 1 only, so blood on the spikes' own characters was never possible; the
  plan had it as a change of character. A sprite over them, and its transparent pixels showed the grey tips below: they are red now.
- **sPExit's 16 frames are 12 pictures,** and its mirror images are its own frames: nothing extra for facing right.
- **The damsel showed through the player at the door,** on both sides of his neck: outline pixels are left clear in every body (solid_inside),
  and here someone stands right behind him.
- **stepshot.lua stops at the exit** (the step counter does); exitshot.lua goes by PEXIT.
- **Treasure and push blocks, the eight pushes:** before, the treasure stayed hanging in four of them (seeds 99 both ways, 186, 212). Now it is as
  the original's but for one step at the pick-up in two (seeds 57, 85). Seed 102: a jar a pixel off on 2 steps.
- **Left, older, seen on the way:** a block falling off an edge while pushed (seeds 85, 186, 300): in the original the player steps up its last pixel
  (the slope code), so he and the block are a pixel apart from there; the cart has no slope code. Seed 99 to the left:
  at a block that can't move the original's player stops and the cart's walks on into it: G6-2.
- **Start positions:** a start a pixel inside a block is moved by the original's slope code, which looks like a fault of the port. The
  tests' starts are clear of the block.
- **A dark level's darkness goes when the player dies,** in both: a picture taken after the death shows a lit level.
- **looptest4.lua** needs a set seed and level 1 (variants.sh does it so); the plain game's time-outs aren't faults.
- **Checked:** pictures of the exit both ways, with the damsel, the jetpack and the cape, against the original's frames; the climbing
  sounds by step against the original's (15 of them, all the same); the spikes lit, dark, under the player and under the damsel; ten kinds
  of cart build; the loop test on three seeds, no warnings.
- **The full regression** (fullreg_g61.txt): all 351 results the same as G5-11's, line for line; 12 new runs. Late steps 25,212 of 46,144
  against 24,801 in the same 341 runs (0.9 points more).

## G6-2: the player and a push block that can't move (2026-12-23)

- **Found through one odd scene** (seed 99, a block pushed to a wall): the original's player stood still where the cart's walked on. A trace of
  his x showed him moved a pixel in and back in the same step. That led to the slope code, which the port had left out because the Mines have no slopes.
- **How often:** 18 stuck blocks with a clear run-up in the first 80 levels. The cart's player went all 16 pixels into every one of
  them; the original's stopped at 16, and in 2 (under a ceiling) went in 5 pixels and died. Now all 18 are the same at every step.
- **pl_crush was tested only while there was a boulder,** on the grounds that nothing else moves into the player. A falling block does, and he
  into a block in a tunnel.
- **Left:** a player beside whose head a block lands, overlapping him by some pixels, climbs it in the original as he walks (the lift with
  nothing to let him down); here he walks through. Made by moving a block by hand (dr_edge); not met in play. The last pixel of a block
  falling off an edge, stepped up by the original's player, isn't done either (seeds 85, 186, 300). After a crushing the hidden player's state number
  is 10 here, 11 there; nothing shows it.
- **Checked:** the 18 blocks, three falls on the player; ten kinds of cart build; the loop test on three seeds, no warnings.
- **The full regression** (fullreg_g62.txt): the earlier results are as before but seed 99's push, which matches now (and w23_pick's log, a step
  shorter at its end); 9 new runs. Late steps 25,962 of 47,880 against 25,898 in the same 353 runs.

## G6-3: web balls, and the webs they leave (2026-12-23)

- **The spider's position was a step old.** Her distance to the player, and so her leap's direction, were worked out from where she stood before the
  step's move; now her ball starts there too, which showed it. `en_store` after her move (gl_go) puts it right.
- **A web lives 551 steps, not 550:** 12 less 0.02 a step, in doubles, is a hair over 1 at 550.
- **The web cannon's ball never flies** in the original: it meets the cannon he holds in its first step.
- **Tenths against doubles, tried and dropped.** Her frame counter goes up 0.4 a step. In the original the sum at a whole number is sometimes a hair
  under, and then the wrap, or the squirt at frame 5, comes a step later. In scene wf_33r that puts the squirt three steps late in ours. Two rules were
  tried over the twelve fast-squirt scenes, "exactly whole counts as not yet" (4 of 12 the same all through) and the same for the jump alone (7 of 12). The
  plain counter does better (9). Which way the sum falls depends on her whole path, and following it would take the doubles.
- **An older fault, found by a control run** with no web in it: jump pressed on the very step he lands. The original wants fallTimer 0 and loses the press; the
  cart jumped. Five bytes in the fixed bank.
- **Bank 1 was 27 bytes over in the profiling carts,** which the game's own build doesn't show: variants.sh does. 37 bytes came back from bank 1 without a change in
  what it does (branches for jumps over jumps, a jump to an RTS, a flag set once where two paths meet, a value still in the register).
- **The tests' own faults:** three scenes started inside a wall (a start's y is the level's cell + 24), and in several he was dead before the web opened. A jump pressed
  after a death restarts the level, and the harness then never ends.
- **Checked:** scenes with machete, whip, rock, cape, jetpack, bomb, damsel, snake, caveman, bat, shop and the cannon beside the fast squirts;
  pictures of the ball, its opening and the web in its three shades; ten kinds of cart build; the loop test on three seeds, no warnings.
- **The full regression** (fullreg_g63b.txt): all 373 earlier results as G6-2's but st_16l, whose start was corrected; 25 new runs. Late steps 26,190 of 48,713 against 26,143 in the same 362 runs.

## W6: the game over and the high scores (2026-12-23)

- **Timing by reading the code was a step out.** oGame's step comes before the player's, so GAME OVER is drawn in the step after the
  death, and FINAL SCORE: 51 after it; the first build had 0 and 50. The money comes at 100, not 101: the second alarm is set inside the first's event and
  counted down in that same step. Now the stage, the money counted and a press at any step are the original's
  (build/harness/gorun.sh, gocmp.py: three runs of 81-180 steps, 0 different).
- **Killing the player in a test:** the cart's TIMEL is one more than oGame.time as a step begins, so the same number injects a step early;
  and INC writes twice, so a write tap sees the old value again.
- **A press after a death** no longer starts a new game at once in a test cart: the first hurries the text. looptest4.lua presses twice now.
- **MAME: a script's read of the cart's RAM outside the CPU's own cycles** (in a frame callback) gives $FF and a rules warning
  ("the CPU fetched an instruction from bankset cart RAM"). Read it in a write tap, or through the cart's own save item, as looptest4.lua does.
- **Checked:** kills and a save over two levels (5 + 3 + 1, idols not counted), a second game with less money and more kills, no money, six digits, a message
  pending at the death, a dark level (scorecases.sh, w6dark2.sh, scorerun.sh); pictures of each stage and of the table; ten kinds of cart build; the loop
  test on three seeds, no warnings.
- **The full regression** (fullreg_w6b.txt; the next baseline is fullreg_w6c.txt, its message lines by the rule below): 398 results. 46 differ from R6's in one thing: a message still running at the death (I HEAR SNAKES, YOU GOT 3 MORE BOMBS) is behind GAME OVER, which takes the one row; the original has room for both. playercmp.py counts those steps apart now, only where both players are dead and the row is its own. All of them were checked from the logs (regmsg.py). One step is left, in g2_dcheat, whose player already died two steps before the original's. cape_whip compares the step more that it had before R6. No rules warnings. Late steps 29,909 -> 30,026 of 55,294 over the same 387 runs.

## Room, time, 16 ropes, clearing the records (2026-12-23)

- **Subroutines for repeated code cost more than they look.** R7 as first built (127 runs of code, about 1,900 bytes with the small savings) changed nothing in the game but
  took about 1,100 cycles more a step: late steps 30,013 -> 31,540 of 55,294 (fullreg_r7.txt). callcount.py/.lua counts each one's calls a step by the return
  address its JSR pushes: seven of them made nearly all of it (the bank calls' 15.3 a step, the collisions' boxes 8.8, the map row in the cell loops).
  Those are in line again. **Count the calls before keeping one, not after a regression.**
- **A constant written at every call:** the four bank wrappers stored $80 to their jump's high byte each time, because the dark levels' one stores $9C. Two vectors, both set at the boot.
- **The slow stretches have no one cause.** prof2.lua (the time between the CPU's writes, by the routine that made them: MARIA's reads set off no taps in the fork, so
  pcprof's way finds nothing) over a step of 165,000 cycles: no routine above 6%. Nothing cheap is left there.
- **A rope on the screen cost about 4,000 to 8,000 cycles a step** (three spread out, sixteen in one place): spr_emit worked out x, y and the view again for every 16 lines. With 17 throws in one place the mean step
  went from 135,327 to 117,755 cycles, with three ropes 105,334 to 102,183. The lists' bytes are the same, in the same order, at every step (emitlog.lua, three scenes).
  Sixteen ropes on one screen are still slow (their two headers a zone are MARIA's time too).
- **W13's 80 bytes** were the 40 the 8 ropes had and the 48 the ghost's frames left ($69F0, $7320). Only the generator and the load touch those (gapw.lua).
  16 ropes match the original at every step; the 17th is refused.
- **Clearing the records:** the model has 9 more checks (38): the SaveKey's record and the HSC's table cleared together, other games' untouched, nothing written where we have none.
  MAME: RESET then a button keeps them; RESET twice clears them, after a new boot too, with either device.
- **Regression:** The full regression (fullreg_r8.txt, the next baseline): 398 results as before (one run a step shorter) and 3 new ones (rope16, rope_walk, rope_dark); late steps 30,013 -> 30,080 of 55,294.

## Saving the high scores (2026-12-23)

- **Less than half the estimate:** 938 bytes against about 2,000. Triangulum's 1,960 were mostly packing; the records go as they are.
- **The model** (build/harness/save_sim.py: the cart's own code in the toolkit's 6502, a 24LC256 with its write time, an HSC's RAM): 29 checks.
  - No device; an empty SaveKey; one of zeros; one full (untouched); one with a single record free; other games' records and another part of ours first.
  - A SaveKey left mid-read at each of 8 places; a broken record; another version; a later cart's bytes kept.
  - The HSC blank ($00 and $FF), with other tables, full (then the SaveKey), broken (then the SaveKey).
  - 300 random pairs of records: each one the higher.
- **Costs in the model** (CPU cycles): a save with no device 2,466; on an empty SaveKey 27,523; in an HSC with our table 7,062. A SaveKey full of
  other games' records takes 1,257,580, about 0.7 s: 255 records read twice.
- **A trap in the model:** it kept the SaveKey's "still writing" time between runs whose clocks start at 0, so the first load found nothing. The cart was right.
- **MAME** (savemame.sh, savemame.lua): a game, 43,750 dollars, 12 kills and a save, a death; then a new boot: the same records at the title and on the
  score screen, with the SaveKey alone and with the HSC (`-cart hsc.bin -cart2` the game). The files hold our record or table and nothing else;
  with the HSC the SaveKey beside it stays empty. Not tried on the Pocket yet.
- **Two names clashed** with src/skeleton.asm's (ska_r, skl_l, sks_l); the SaveKey's are skad_, skld_, sksv_ here.
- **The full regression** (fullreg_save.txt, the next baseline): 398 results, none changed. Late steps 30,026 -> 30,013 of 55,294. Ten kinds of cart build; the loop test on three seeds, no warnings.

## R5, R6: room for the high scores and saving (2026-12-23)

- **A table of lists packs badly.** The room's 512 bytes of display lists pack to 464 with three-byte repeats: their repeats are 2-4 bytes long and near.
  With a two-byte repeat (one byte of distance) they take 398 by the size model. Every block gained about a tenth, most in the sprite block.
- **Repeated code is worth looking for by machine.** build/harness/peep.py lists runs of the same instructions with no label inside; bank 1 had about 1,100
  bytes of them, 673 taken. **They cost time where they are called in loops:** with all 104 places as calls, late steps went from 29,707 to 30,084 of 55,294; with two put back, 29,909. Tail calls (JSR, RTS) were already used everywhere: 3 left in all the banks.
- **A read tap on the window's ROM never fires** in the fork: a banked routine's calls are counted by the return address its JSR pushes (subcount.lua, subsites.py).
- **"Untouched in play" needs both traces.** ramuse.lua (from the first step on) showed the two gaps as free; gapw.lua (whole loops) showed the generator's
  clear writing them at every load. Loaded before the generator, the ghost would have come up blank.
- **ramuse.lua's count starts too early:** the step counter's address is written during the load too, so a few load-time reads (LVABUF) are counted as play.
  It errs on the safe side.
- **The original's high scores** (rHighscores, oHighscores): "TOP DEFILERS" (money, kills, saves; the time only after a win) and "STATISTICS" (plays, deaths, wins)
  while the player stands low in the room; higher up, the challenge doors' texts. Trophies: money 50,000 / 100,000 / 200,000; time 960 / 720 / 600 s; kills 80 / 100 / 120;
  saves 4 / 6 / 8.

## The tunnel man (2026-12-24)

- **Look at the sprite before drawing from memory of it.** My first sketch gave him a hard hat; sTunnelManLeft has an afro, brown skin and blue dungarees.
- **One number instead of two.** global.tunnel1 and tunnel2 always go one way, one after the other, so the amount done says both, and the save needs three bytes and no new rule.
- **His prices are set in scrResetHighscores,** the price and one more. The twin doesn't run it, so every visit only counted: tools/transtwin.py sets them now.
- **A key held from the level isn't a press in the room.** The twin took the up still held from the exit door for one. Held keys are now carried over.
- **The logger dropped the room's step 256** (its counter is a byte): every longer room run compared one step less. tools/playerlog.lua counts on now.
- **Constants for "the frame when he stops" were wrong once he stops elsewhere.** The damsel's stop and the exit walk took the walk's frame from a fixed number; they carry the real one now.
- **The regression's report has a list of its own:** the tm_* runs ran, but fullreg.sh's last loop didn't name them, so "none changed" said nothing about them until their files were read. Add a run in both places.
- **The save in the model** (save_sim.py): 39 checks with the 16 record bytes, an old 13-byte save read with him unmet among them.
- **In MAME** (savemame.sh, TUN=): 234,501 on a SaveKey and 300,777 in an HSC read back at the next boot; a game with less doesn't lower it; the clearing zeroes it in the HSC.

## The teleporter, the bow, the mitt (2026-12-24)

- **Two names for one byte.** bow_fire kept the arrow's x in TLXL and its speed in SKT0: both are $4F0C. Every arrow left with the low byte of its x as its speed ($9B at x 411: 100 pixels a step).
  bw_solid and en_new, which I suspected first, don't touch it. Bank 3's temporaries are named by each routine's file; look at the address, not the name, before using two sets together.
- **"States differ on 0" is only the player.** I counted seven bow scenes as the same in every field while their reports said "bombs differ" (that field has the arrows too): I had read the last line alone.
  build/harness/difflines.sh lists every line of a scene's report that tells of a difference. fullreg.sh has always shown those lines.
- **A big gem could be had one step late at a level's start** (the 21st step, not the 20th): src/things.asm compares with 19 now. It came up in a teleporter scene; the off-screen rule, my first guess, had no part in it (the same with SPL_VIEWOFF=1).
- **Bad test starts look like bugs.** A start inside a solid kills the original's player at step 0 (440,248; 360,200; 72,184): read "life and hurt" at step 0 first.
- **A script that goes on after the player is dead never ends:** the button leaves the level. It looked like a hung cart.
- **A level's crate by its seed:** build/harness/crateseed.py oBow gives the SPL_LRSEED values whose first crate holds a bow (0B1D); it gives the eight known seeds' kinds right.
- **The nearest colour is not the best one.** The bow's own group of colours turned its wood into dark grey and orange. Tan and brown looked right alone and vanished in the hand, being the player's own. Look at a held thing in the hand.

## The Kapala, wanted posters, a rope in a blast (2026-12-24)

- **A table in the source that nothing read.** src/gen.asm's TSYM looked like the generator's symbols; the real list is `tsym` in tools/gencmp.py, which makes SYMIX. A symbol added to the first did nothing.
- **A thief's level has one shopkeeper more** in the original's list than in the generator's: the exit's, whom scrInitLevel makes and the cart makes at the level's start. levelbuild.py and gencmp.py leave him out with SPL_CRIME.
- **The generator's test cart must set every byte the generator reads.** The crime ($213F) is the game's; src/gentest.asm sets it now, or it would be whatever RAM held.
- **A bomb dropped at step 16 goes off at step 134:** a rope thrown with it must be timed from that, and beside it (a thrown bomb is 110 pixels off by then).
- **A frame's end can find MARIA's half of the bank RAM mapped:** Lua reads $4000-$7FFF as $FF then. kapala.lua skips those frames.

## The status row's levels, the push block's sounds (2026-12-24)

- **playSound's callee is a script too:** SS_PlaySound is one of the original's scripts (the sound library's wrapper), so a wrapper of the twin that hooks the runtime's
  built-ins never sees a sound. build/harness/pushtwin.py hooks `Runtime.script`.
- **An effect asked for again as it ends cuts itself short:** its frames are queued ahead of the sound's playing, so the voice looks free while the last are still
  waiting. A looping effect needs silent frames after it (tools/sfxconv.py `PAD`).
- **A loop past 127 bytes, twice:** hud_eq's and blk_gravity's branches ran out of range with a few bytes more; a JMP each.

## The extended stats (2026-12-24)

- **Compare in the tool, not in a few scenes.** The counters went into tools/playertwin.py, playerlog.lua and playercmp.py, so every regression run checks them. The first eight scenes found two mistakes my reading of the source
  had missed: the damsel bought is an item bought too, and a theft can count twice. The next 140 found two more: a kill after the player's death, and a parlour's damsel freed by the anger counted as stolen.
  The whole run found the worst one: a bomb box carried out counted 0 here and 3 in the original, whose rule turned out to count the goods left behind. A quirk that hangs on the order objects were made in is not worth copying; this one has a rule of its own.
- **Free RAM by measurement:** the overlays' page ($4600) is a third used. ovmax.py counts what each generated level puts there; ramfree.lua lists the bytes never written after the boot.
- **Free ROM in MARIA's half:** $D900-$DFFF was empty. Text shown by lists belongs there, not in the CPU's banks: it is read where it lies, with nothing to unpack.
- **Dead ends:** the words packed in bank 5 were 782 bytes too many, then 636 (437 free); shorter words would not have made up for it.
- **A table whose steps are 0 or 1** packs to every eighth value and a bit a step: the ghost's 512 bytes became 128, still exact (stbuild checks every value).
- **"MARIA fetched a display list from bankset cartridge space ($DE21)"** at the first score screen was older than this change (KEEP_push has it). DMA went on after the sound's frame, about 50 lines into the picture
  (warnwhen.lua). Turn it on at a vertical blank's start.
- **Lua can fake a rules warning.** mem:read_u8 of cart RAM from a frame's end can fall inside an instruction's fetch: MAME then prints "the CPU fetched an instruction from bankset cart RAM", and the read gives $FF. Read the
  cart's RAM item (`dev.items["0/m_ram"]`) there, or read in a write tap.
- **`--dmat` in a level without a damsel makes one with a price** (15,000): the original counts her as stolen in step 0. The test's doing, not the game's.

## The bones and the ghost's music (2026-12-29)

- **scrMusicFade changes the frequency, not the volume:** 44,100 down 100 a step to 34,100, so the song ends lower and slower and never goes quiet. startMusic sets 44,100 again at the next level.
- **A fade on a chip is a multiply a note.** The player is generated, so the scaling is done after its tick, on the shadow it wrote: nothing in pokeymusic.py had to change. The octave for a divider past 255 is one ROR: the carry is the ninth bit.
- **The first version was sharp by up to 41 cents:** it scaled AUDF, and the period is AUDF + 1. Right by one INC and one DEC: the melody is within 30 cents of the original's pitch at the end (its high notes' steps are that wide), the bass within 34 (its timbre rule).
- **Checked on the cart** (fadelog.lua, fadecheck.py): every divider the player wrote and what the fade made of it, 2,000 music frames (292 in the slide, 1,041 after it), against pokeymusic's model of the song slowed the same way: no difference.
- **Work a note once.** Scaled again every music frame, the ghost's scene cost 2,600 cycles a step more; with each voice's last note kept, 750. The code and the six bytes went to bank 4 and to RAM only the generator uses (ramfree.lua on three scenes, then the source).
- **A test can put two things together that play keeps apart:** SPL_LTIME=4990 has the chill and the ghost 11 steps apart, not 1,000, so the slide runs in the ghost's chase: 45 steps of 297 take four frames there (6 before). From 3930 (the slide without the ghost) 2 of 247 do, as before.
- **headroom.py's last column is the worst step's number,** not a count of late ones; I read it as a count at first. framehist.py counts the frames a step.
- **The bones:** the skeleton killed by the whip and by an arrow, and the ghost's kill, still match the original in every step; the bones looked at in snapshots (bonestrip.py).
- **An empty variable is not an unset one:** `export SPL_ROPES=` fails the build (int('')).

## The rubble (2026-12-30)

- **The thrown-away numbers were worth keeping.** Every destroyed solid already cost 12 numbers of the level's stream, only to keep it in step. Four of them place a piece exactly where the original has it, so the rubble can be compared, not just looked at.
- **Checked against the original, piece by piece** (rubrun.sh; rubtwin.py and rublog.lua log each step's pieces, rubcmp.py compares): 13 scenes (blasts, the mattock, jars thrown, whipped and blasted, the altar, the boulder rolling and blown up). In 7 of the 12 that make rubble every piece matches on every step. What differs in the other 5:
  - a jar's pieces outside the original's view (gone there, still falling here), and one caught by a web;
  - the boulder's scenes: a piece goes a step or two later here (the order of the boulder's move and the particles' step).
- **My first cause for the boulder's scenes was wrong.** I put the pieces left falling behind it down to blocks the same blast broke a step later. The scene with no blast had them too: the boulder is an oSolid, and takes them.
  A test of its box in `dz_rub` brought that scene from 72 piece-steps apart to 8.
- **Pair the nearest first:** the first comparison took any piece within a pixel, and called a whipped jar's scene different that wasn't.
- **A full pool hid a whole event.** With 3 drops of blood, 3 flames and 2 pieces flying, the boulder blown up showed no rubble. Seen only because the original's log had 9 pieces that step and the cart's none.
- **DZLOG's $FF rows** are Lua's reads from a frame's end again (see "The extended stats"); rublog.lua reads in a write tap on DONEF ($78). DONEF is written with 0 at a step's end: a test for non-zero there logged nothing.
- **sed on a CRLF file** turned all of src/mines.asm to LF (put back before anything was committed). Patch scripts only.

## Bomb arrows (2026-12-31)

- **They can be reached after all.** PLAN.md had them as impossible (the bomb needs button 2, which holds the bow). Down alone is free while the bow is drawn.
- **Read the whole step, not the line that arms it.** Line 1405 arms a bomb arrow at any time, but line 1746, later in the same step, makes it a plain one while the strength is under 12. Only the fully drawn bow keeps it.
- **Checked against the original:** 17 scenes (barun.sh, ba_shop, ba_stick): fired both ways, ducking, at a wall, at a snake, running and jumping, armed too early, armed in the step of the shot, let go 2 steps before the fuse's end, 1 before and on it, held till it blows, two in a row, picked up, in a shop, with sticky bombs.
  The player matches on every step in all but the two where it blows in his hand (his body one pixel lower on one step). Small differences elsewhere: a thing thrown by the blast a pixel off for a step or a few (ba_wall, ba_run), a dead player's fall timer (ba_hand, ba_two). A dead player's clock is a step behind, as before.
- **The 17th can't happen in the original:** the bow put down while drawn. There the attack key draws the bow and puts it down, so letting go has shot it already. The twin, given both keys, keeps a bow drawn that nobody holds and blows up the player.
- **The shop scene found an older fault** in plain arrows too: hurt with the bow drawn, the shot came after the body's move, not before it (line 606).
- **The bomb drawn over the arrow** needs no art: bank 1 is in while things are drawn, and has the bomb's picture tables. Its first place, bank 3, would have needed copies of them, and overflowed.
- **A comment that says "in place" is a decision.** The repeats' patch folded two runs an earlier pass had kept in line for their time, comments and all. The regression's late steps showed it (+429).
- **A test in the sprites' loop is paid for every sprite.** The first form asked after each one whether it was a bomb arrow: with R9's calls, about 470 cycles of real time a step. Put where only things reach it (the flare's test), an enemy pays nothing.
- **The marked carts are the tight ones:** the game's own cart fitted, but --prof, --nodma and --verify put marks in the fixed bank and did not. variants.sh showed it; build them before calling the room enough.

## Pick-up signs (2026-12-31)

- **They don't move.** oItemsGet has yVel 0.1 and yAcc 0.1, but its step only does y -= yVel and then rounds y up: it is back where it was, every step. yAcc is never used.
- **The two frames are one shape in two colours,** so one picture and two palettes do. That, and the words stacked, brought them from the 20 columns estimated to the 8 there were.
- **Look before making room.** The room was to come from loading the dice by level (237 bytes packed, and code). Drawing the signs first showed it wasn't needed.
- **Checked against the original:** six scenes (pu_ in fullreg.sh): a crate's bomb bag, spectacles, a bomb bag and a rope pile bought, the idol sold, the idol carried onto the exit. The player matches on every step in all six; the sign shows for 40 steps.
- **The idol's sale and its exit were run for the first time** (GAME.md had them as never run). Both work. Each is one step off, before this change too, and left as it is: the sale comes a step late on the cart, and at the exit the money starts to count up a step early.
- **Bank 4 fitted, the --prof and --nodma carts did not** (18 bytes over: their marks), again found by variants.sh.

## Blocks and arrow traps (2026-12-31)

- **The test levels were there all along.** PLAN.md had W11 as "no test seed found yet". trapblock.py, over the 2,600 cached levels, finds 169 places where a block pushed off its support falls through a trap's line.
- **The fault first:** six of them on the cart as it was: the original fires, the cart doesn't, all else the same. After the fix all six fire on the same step. The player and the blocks match on every step; in two scenes (tb_152, tb_515) the arrow's y is a pixel off for 7 steps, 8.8's rounding.
- **A pushed block does not fire a trap,** in the original too: its xVel is always 0.

## Saving at the death (2026-12-31)

- **A long job on a slow wire can be cut anywhere the clock is low.** The bus waits as long as it likes, so the device routines stayed as they were: each byte's end asks whether this blank's share is used up, and if so the stack pointers are swapped.
- **The lines** (svdmame.lua): every use of the port by the save is on lines 259.8 to 277.2 of a blank from 258 to 279, with 5 bytes a turn. Six would not fit.
- **The player's stick is read on lines 22-30,** once a step, with MARIA on, as it always was.
- **The model** (save_sim6.py; PART=old, PART=death): the 46 checks of before and 11 new ones. Left after each of its 30 turns, then finished and all saved: right each time. Switched off after each turn: the old records or the new, never a broken one.
  It takes 30 turns where MAME took 18: its records are in an older build's order, the statistics' four before this one.
- **In MAME:** switched off at GAME OVER, never left, the next boot has the records (a SaveKey, and an HSC); through the score screen as before, and with the button pressed at once.
- **The room** (86 bytes of bank 0 for about 130) came from one reader for the SaveKey's two loops and the HSC header's 28 zeros, made instead of kept.
- **A tap on one register never fires;** it has to cover the chip's block ($0280-$029F, $20-$3F). And a Lua read of cart RAM in a frame's end came back $FF again, with the false "fetched an instruction" warning: read the cart's `m_ram` item.

## Kali's punishments (2026-12-31)

- **The ball against the original** (kprun.py: 17 scenes with it, 3 without). The player matches on every step in the defilements (kaliPunish 1, 2, 5, in the light and the dark, with the ghost there already), held, thrown and dragged, and in seven of eight random walks. The ball is exact in d1, tele2 and six of the walks (r4: one step's rounding of its speed); a pixel off on three steps in d2 and d5 (a bounce's -1.05).
  The exceptions: with the teleporter the player dies in the wall in `tele`, and differs there without the ball too (tele0); r8 is 1-2 pixels off on 2 steps (moveTo's rounding).
- **Thrown at 3.4 it lands a pixel off** (carry). He slows at -0.6, 4 - 0.6 is 3.4, and that is a hair under 0.4 in doubles: the extra pixel comes every third step, not every second ("x.4 in doubles"). Every heavy thing thrown so has it, before this too. Left.
  **A dead end:** I marked x.4 as the ball takes his speed instead, without checking where the 3.4 came from. It changed nothing there and broke r3, r4 and r5, where his running sums lie on the other side.
- **The first step was lost:** the ball's first step has a gravity of 1, and its alarm byte was counted down before it. A flag of its own (KDN).
- **A dropped spider and the ball** (seed 113): the cart's ball kills it a step sooner. The original's dropped spider is a new object, stepped after the ball; here it keeps its slot. Rare, left.
- **The darkness made in a level:** lit tiles are wrong on 1 to 5 steps of some 270 in four scenes, a step late while the light's size changes fast; right otherwise, the traps unlit.
- **distance_to_object is between boxes:** in the level-complete room I read the ball's rule as 36 pixels, which held for two rooms of three. Where he stands for the damsel his box is wider and it is 34. Exact then in all three (614 steps), and on the cart in five rooms (1,191 steps).
- **A busy line has a price list.** The room's zone was near 406 of MARIA's 430 cycles; the ball and four links as five headers would have been over. One header for all of it, 4-byte headers after the first, and three runs of wall for four came to 416. Counted with the fork's model (maria.cpp) before building; the picture with everyone there is whole.
- **A picture a distance, not a picture a link:** he can only be 0 to 17 steps of 2 pixels from it, so all 18 pictures of ball and chain fit in 126 columns.
- **Down and the jump button pick up the ball,** not the damsel beside him, where both lie at his feet: in the original too. My first damsel room had no damsel for that reason.
- **The test carts were the tight ones again:** the room's pictures fitted the game and not the fixed-level carts (822 bytes over). Their logic map is packed now.

## The altar that loses its floor (2027-01-01)

- **Every altar starts with a floor, but not always a brick.** All 51 altars in 177 generated levels (levels 2 to 4, seeds 1 to 59; build/harness/altscan.py) had one under both halves. One stood on a push block (level 4, seed 44), and so does level 3's seed 106.
  Losing it takes the mattock, or a blast or the boulder that misses the altar.
- **A mistake the full regression caught:** I read that list as "bricks" and tested the floor with `pts_abs`, which knows only the push blocks near the player. My push block tests had him beside it. An altar made on a push block broke as soon as it came into view, and in kb_r6 the ghost it brought killed the player (the run never ended: 69,023 steps). Now all the level's blocks are looked through.
- **A bomb can't easily do it.** From the pit beside the floor (seed 13) a bomb either missed the last brick or took the altar in the same step, a pixel or two apart. All the scenes use the mattock.
- **Exact:** the altar goes on the original's step dug from the left and from the right, with each of the three punishments; out of view it waits, and goes on the original's step as the player walks back (183).
  Each edge tried is exact to the pixel: the left half at 451 and 452, the right half at 467 and 468, and from above at 332 and 333.
- **A push block holds it up:** slid under the left half as the brick went, a block at x 225 or 240 keeps the altar and one at 224 or 241 doesn't, in both (MV_PB in mvtwin.py). The boulder's place there goes through the same test but wasn't tried.
- **Two steps of difference on the way:** the ball and the ghost moved in the step they were made in. New instances step from the next one.
- **A wrong guess:** I took Kali's head's cell as its own place, a column right and four rows up. It is the altar's cell, its place is in the offsets, and the first build did nothing.
- **Left, all known before:** the ghost a pixel off for 21 steps (al_dig2); the player a pixel off after a swing throws him back (al_digr, a third swing: 1.8 then 1.08 in doubles); with the player moved 250 pixels at once, a far snake wakes a step early (the edge timing gap), which walking can't do.

## Test carts for the Pocket (2027-01-01)

docs/POCKETTEST.md is the checklist; the carts are build/pocket/carts (git-ignored).

- **How they are made:** build/harness/ptbuild.sh: the game with `--genseed`, `--genlevel` and the SPL_* starts, then ptfinish.py (titles, signing). No source changed.
  A set seed skips the title and never loads or saves the records. After a death it goes to a new level: the generator's numbers are stirred.
- **Finding the levels:** ptscan.py makes levels with the twin of the cart's own generator (1,360 in two scans, about 95 s), ptpick.py ranks them by a rough walk from the entrance to each feature, ptfall.py finds push blocks that fall past a trap.
- **The tunnel man** is there from the second visit only. Cart 05 starts with the first one counted: ptfinish.py patches 14 bytes of bank 2 in that file (RTUN0 = 1).
- **Played in MAME** (ptrun.sh, ptplay.lua: a script of keys): the three altars dug out, each with its punishment; the ball in the room (the player put at the exit); a block past a trap; a bomb arrow; a bag bought; the tunnel man; the ghost; the flares. No rules warnings.
- **Speed at the start, standing still, in frames a step (2 is full speed):** eleven carts 2.00, the kissing parlour's level 2.38. The first level chosen for cart 04 (level 2, seed $E7AE408C: 12 enemies, many push blocks) ran at 3.0 with empty hands, 3.4 with the mattock or the bow, so another was taken.
  It is a good level for the next speed work: slow from its first step, with nothing done.
- **The status row with 10 ropes or more:** the number's second digit touches the dollar sign (seen with 16). Readable; the user's call.

## The speed run (2027-01-01)

- **The tools** (build/harness, git-ignored):
  - opgo.sh NAME [prof]: builds a set-seed cart and surveys it against the base cart. opsurvey.py patches the seed and the level into that one cart and plays 160 generated levels of 1 to 4 for 150 steps each, with the same keys; each step gives its busy cycles, a sum of the game's state and a sum of the lists. A change is good when no level differs. 80 levels take about 25 s.
  - opprof.py (an exact profile by routine), oplabels.py (by label), opdump.py (the RAM of two carts at a step), opone.py (one level, still and with keys).
- **A mistake in the sums:** the first comparison had every level differ. The sums took in scratch memory ($D0) and the sound's state. They cover the slots, the player and the lists now, and the base was measured again. So the survey says nothing about the sound: that is the full regression's and the ear's.
- **Results by batch** (cycles a step on the same levels, and the share of late steps): on 80 levels, base 15.0% late: drawing and blocks -3,651 (11.1%, 160 levels), enemies -7,653 (7.6%), player and mines -8,738 (6.6%), lv_step and the rest -8,763 (6.6%), loose items and treasures -9,096 (6.1%). After the fix below, on 160 levels: -8,755 (5.9%).
- **Slow steps gained most:** at op5, steps of 45 to 60 thousand cycles took 10,542 less, 60 to 75 thousand 9,858 less, over 75 thousand 16,449 less.
- **The slow level** (level 2, seed $E7AE408C: 12 enemies, many push blocks) is still slow: 91,218 -> 74,742 cycles a step standing still, 108,845 -> 92,049 with keys. In frames a step 3.21 -> 3.19 and 3.94 -> 3.53. Standing still it gains almost nothing that shows, because a step still takes more than three frames.
- **The profile is flat now.** On 12 heavy levels the CPU's own work fell from 52,543 to 43,281 cycles a step (at op5), and no one routine stands out.
- **A real bug that the survey missed and the full regression caught.** The new `nb_fill` stepped down from the row above the thing. In row 0 that row is before the table, so all three rows were read from a wrong place, where the old code got only the (always emptied) top one wrong. Things near the level's top lost their walls: a crate and an arrow flew out over the top (w22_cblast, ba_wall), three spiders died (pb_dig4).
  The survey's random keys never brought a thing there. Its new edge modes do, and the bug shows on 61 of 64 levels, on half of them by step 13.
- **The edge modes** (OPEDGE): 1 puts three slots at the level's edges every 6th step, the top above all; 2 also moves push blocks up and adds bombs, ropes and the pick-up to the keys; 3 also moves the player to the edges. With the fix: 1 and 3 match on all 64 levels, 2 on 63. The last is a thrown rope that fell out below the level, at y 578 of 544: both builds read past the map there, and a real level's floor closes it.
- **Two false alarms in those modes,** both from the time a step takes: a key set through MAME's ports arrives at a frame's edge, so the faster cart could read it a step apart (the harness answers the reads itself now), and a death's new game takes its numbers from POKEY's RANDOM (pinned in the test's copy of the cart).
- **Slips, each caught by the survey or the build:** `spr_x` without its SEC moved sprites a pixel on the top row, where (R - 1) * 16 is negative. A carry taken as known in `lva_p4` wasn't. Two test carts (--prof, --nodma) went 18 bytes over in bank 4 after the fourth batch; variants.sh found it, the game cart alone didn't show it. The tables in RAM have one byte free ($5FC8), so the row table couldn't grow by the four that `nb_fill` wanted.
- **The assembler names the line in the whole bank's source,** not in the file: a branch out of range at "1,219" was in things.asm, and I first looked for it in shell.asm.
- **`--seed` without `--fixed`** doesn't put that level into the cart (seeds 12 and 21 give the same file). The tight carts are only a test with `--fixed`.
- **Not built: starting a step's logic before the flip.** A step that is ready waits for the vertical blank before the next one starts. A model on the old build gave 18.1% -> 6.4% late steps from starting at once. It would need the flip in an interrupt, and the stick read earlier or later than now.
