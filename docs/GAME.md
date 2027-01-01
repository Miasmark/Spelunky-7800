# The game (started 2026-11-29)

`src/game.asm` is the scroll test's engine (`src/scrolltest.asm`, made into the game by
`tools/mkgame.py` and edited directly since) with the player in it (`src/player.asm`).
Build: `python -I tools/stbuild.py --game` writes `build/game.a78` and `game-signed.a78`
(Pocket). Play: `Play Game.bat`.

## How it runs

- **A step of the game every two frames,** the original's 30 a second. The main loop
  runs the player, the camera, the player's frame and the lists, then idles until two
  frames have passed since the last flip and shows the new lists at the next vertical
  blank.
- **Counting frames:** the HUD zone's DLI counts them (`FRAMEC`). It runs every frame.
  The bottom zone's DLI is there only when the view has a short last zone.
  - First version: the bottom DLI counted. With the camera on a 16-line boundary the
    bottom DLI took the top's path, so the count never moved and the game stopped after
    one step.
- **Logic map:** the level's collisions, 42 x 34 bytes in the CPU's own 16K of cart RAM
  (`$4000`), copied at reset from bank 0. Bit 0 solid (every `oSolid`: bricks, blocks,
  push blocks, traps, altars), bit 1 ladder, bit 2 a ladder's top.
- **Camera:** the view keeps the player 128 of its 320 pixels from each side, as the
  original's view border does. Vertically it keeps 64 of 176 lines: the original's 96
  of 240 doesn't fit the shorter view.

## The player

Ported from the original's platform engine (`characterStepEvent`, `moveTo`), in its
order, each part marked with its line numbers in `src/player.asm`.

- **Step 1a (done):** running (`runAcc` 3, friction 0.6 on the ground and 0.8 in the air,
  `xVelLimit` 3); variable jumps (-4, gravity scaled by `jumpTime`/10, released early =
  full gravity); landing, walking off an edge, ceilings (`yVel = |yVel x 0.3|`), walls;
  looking up; the bounds' top at -6 while falling. The run animation goes at
  |xVel| x 0.1 + 0.1 frames a step.
- **Step 1b (done, 2026-11-29, but push blocks):**
  - Ladders: grabbed within 4 pixels of the middle; climbing at 0.6 against friction
    0.6; jumping off at +-4 across, -4 up.
  - Ladder tops: a ledge to stand on and land on, which down drops through or steps
    onto the ladder below.
  - Hanging from a ledge's corner: snapped to 8; jump climbs up, down and jump lets go,
    pushing away falls, the wall gone falls.
  - Ducking and crawling (friction 0.2, xVelLimit 3).
  - The ledge-flip: duck at an edge toward it. `oPlayer1` skips the engine while it
    plays (11 steps at 0.8 frames a step), then its Animation End hangs the player
    from the ledge below facing back, or puts them on a ladder there.
  - The sprite the original shows (`characterSprite`: teetering at an edge, crawling,
    pushing after `pushTimer` 20, ...), as `PSPR`, with its box (mirrored when facing
    right at the last draw) for the original's `instance_place` tests.
- **Push blocks (done, 2026-11-29):** `src/blocks.asm`.
  - Up to 16 blocks in RAM (x, y, falling speed in tenths), taken out of the logic map
    and the static sprite table by the build, drawn as sprites each step.
  - Every solid test the player makes (the collision lines, the point tests) also tests
    the blocks within 40 pixels, collected at the start of each step. A hit says whether
    it was a map cell or a block: the map's cells come first, as the original's older
    instances do.
  - Pushing, as `moveTo` does: stepping into a block shoves it a pixel if nothing is
    beyond it, and the player's pixel step happens either way. The running rules
    `colSolidLeft`/`Right`: `xAcc` +-1 instead of `runAcc`, `pushTimer` +10.
  - Falling, as `gameStepEvent` does, before the player's step: 0.6 more a step, at most
    8, ceil(speed) pixels, stopping with a solid a pixel below. Only inside the
    original's 320 x 240 view: the cart keeps that view's y (`OVY`, border 96) beside
    the display's shorter camera. Its x is the display camera's (the same rule).
  - This is the first piece of the object system the enemies will use: things in RAM,
    near-lists for the player's tests, the original's view for activity.
- **Numbers:** positions in the original's pixels (16 bits). Speeds and accelerations
  8.8 fixed point. Friction as an 8-bit multiplier (154 = 0.6016, 205 = 0.8008).
- **`moveTo`'s fractions:** a speed moves floor(|v|) pixels, plus one when
  `time mod round(1 / frac(|v|))` is 0.
  - The cart looks `round(1/frac)` up in `RINV` by the 8.8 fraction. Each fraction is
    read as the simplest decimal in its range (102/256 = 0.398 is taken as 0.4), as the
    original's speeds come from decimal constants. Game Maker's `round` rounds halves to
    even: `round(2.5)` = 2.
  - `time` is `oGame.time`. It starts at 1 (`oGame`'s create event) and goes up one as
    each step begins.

### Checked against the original

`tools/playertwin.py` runs the original player (its GML, in `tools/gmrun.py`) in the same
generated level, driven through `gamepad.*`, and logs every step. `tools/playercmp.py`
runs it and the cart (`tools/playerlog.lua`, the same input by the cart's own step count)
and compares x, y and the state step by step.

- **Script `30:-;60:l;8:lj;40:l;30:r;10:rj;30:-;12:j;30:-`** (run left, jump, run right,
  jump twice):
  - The first 97 steps are identical: standing, running, the jump, the wall.
  - Mid-air, y differs by 1-2 pixels for a few steps (steps 98-104) and agrees again on
    landing.
  - From step 171 the original grabs a ledge mid-jump and hangs (state 23), which isn't
    ported yet (1b); the cart falls instead.
- **Why the mid-air pixel:** the original's speeds are doubles with rounding noise. Its
  yVel of -0.4 there is really -0.39999999999999947, so `1/frac` is 2.5000000000003 and
  rounds to 3, where an exact 0.4 gives 2.5, which rounds to 2. Matching that would
  mean copying double-precision rounding. Accepted: the difference is a pixel mid-jump
  and is gone on landing. (Fixed 2026-12-22 by one byte: FINDINGS "G5-3".)
- **Step 1b's checks** (`--start x,y` puts both the original and a test cart's player
  there), all exact, every step:
  - `--start 56,248`, `6:-;50:u;10:-;30:d;6:-;8:rj;20:-`: up a ladder past its top,
    down, jump off, a ledge grabbed (130 steps);
  - `--start 56,168`, `6:-;24:d;10:-;20:u;10:-`: standing on a ladder's top, down onto
    the ladder, up again (70);
  - `--start 559,168`, `6:-;4:d;30:dr;10:-`: the ledge-flip, then hanging (50);
  - `20:-;10:d;30:dl;6:-;20:l;10:dl;10:-`: ducking, crawling, running, crawling (106);
  - the step 1a script: now every state matches, the hang at step 171 included; y
    still differs by a pixel at steps 98-104 (float noise).
- **Push blocks:** `30:-;60:r;8:rj;40:r;60:l;10:lj;30:-` (push the block beside the
  entrance off its ledge, run on and drop, come back and push it along the shaft): the
  player and all 11 blocks match for 238 steps, except the same 1-pixel float noise
  mid-jump (steps 98-104). The logs carry every block's position.
- **Script with the run to the right first:** the original pushes the push block next to
  the entrance (`xVel` settles at 0.6, the block moving half a pixel a step). The cart
  stops at it as at a wall: push blocks are 1b.

## Room

On the push script: spare a step median 19,500 cycles, 1% 10,800, and one step at
1,372. That one is the landing at step 83: the camera steps down a tile row, which
rebuilt every row's background headers, on top of the player's step.

### Row steps (2026-11-29)

- **What they do:** when the camera has moved up to 2 rows (and up to 2 columns, and the
  zone count may differ) since a list set was last built, `bg_rowshift` lets each zone
  take the run headers the set already has for its row.
  - Zones go in ascending order going down and descending going up, so nothing is
    overwritten before it is read. Each zone's bookkeeping (`FRT`, `LRT`, `ZRUN`) goes
    with its headers.
  - Rows the set didn't have are built one zone at a time (`bg_build1`) at the set's
    old column and fine x. Then the column logic (`bg_patch` or `bg_step`) brings every
    zone to the camera's column, so a diagonal move is a row step then a column step.
- **A verify build** (`stbuild.py --verify`, `playercmp.py --verify`) rebuilds every
  zone from scratch after the incremental update and counts the bytes that differ
  (`$1F98`). The scratch build stays, so a mistake can't spread. The push, climbing and
  running scripts: 0 wrong bytes.
- **Spare a step** (DMA on, min / 1% / median), before and after:

  | script | before | with row steps |
  |---|---|---|
  | push | 1,372 / 10,766 / 19,502 | 5,670 / 11,298 / 19,488 |
  | climbing (`--start 56,248`) | | 5,432 / 5,810 / 13,356 |
  | running left | | 12,740 / 13,566 / 20,216 |

- **Where a climbing step goes** (DMA off, cycles, mean / max): player 7,740 / 10,185;
  sprites 5,936; push block gravity 4,011 every step; runs 980 / 8,171 (the first
  build); list ends 525; the lists' start 428; camera, frame and derive 434; DLL 345;
  HUD 115.
  - **The blocks' gravity is the obvious waste:** every block in the original's view
    re-checks each step whether it falls, as the original does, though nothing under
    a resting block changes unless something moves or the map changes. A resting flag
    cleared by such events would keep the result and drop most of the cost.
  - **The player's step is the largest part:** many collision tests and 8.8
    multiplies a step.
### Faster: resting blocks, cached cells (2026-11-29)

- **Resting push blocks:** a block that found support and didn't move skips its
  gravity check, view test included, until any block moves. A fall or a push clears
  every block's flag at once (`rest_clear`), mid-loop too, so a block whose support
  falls away later in the same loop still checks in the same step, as in the original.
- **The collision flags from cached cells:** `pl_cells` works out the four columns
  (x-6, x-5, x+4, x+5) and four rows (y-TBOFF, y-TBOFF-1, y+7, y+8) once. Each flag is
  then two map lookups (`ctest`), `colPlat` four.
  - The push blocks join only when some are near. The side lines' block tests are
    `colSolidLeft`/`Right`'s own, and `blk_hline` covers the top and bottom lines.
  - The per-pixel tests in `moveTo` still use the general routines.
- **`blk_near`:** one 16-bit range test per axis (x - px + 47 in 0..78).
- **Profiling marks** through the player's step: `;@PROF` lines, kept by
  `stbuild.py --prof` only.
- **The climbing step** (DMA off, cycles, mean), before and after: total 18,333 to
  16,047; collisions 3,247 to 1,892; block gravity 4,011 then 1,715 (resting) then 1,115
  (resting first); `blk_near` 1,232 to 916.
  - Left: sprites 5,937 (the list builder), runs 980, velocity and limits 979, the move
    699, ladders 482, the animation 379.
  - Block gravity's remaining 1,100 is the view test of blocks that are out of view
    and so never get checked to rest.
- **Spare a step, DMA on** (min / 1% / median):

  | script | before | after |
  |---|---|---|
  | push | 5,670 / 11,298 / 19,488 | 7,532 / 11,382 / 20,132 |
  | climbing | 5,432 / 5,810 / 13,356 | 10,262 / 10,668 / 16,562 |
  | running left | 12,740 / 13,566 / 20,216 | 14,574 / 15,190 / 21,350 |

  The six comparisons still match the original as before, and the verify build counts 0
  wrong run bytes.

- **Profiling the game with DMA off:** no DLIs, so no frame count; a `--nodma` build
  waits for the vertical blanks by MSTAT instead (`frame_done`). The game's harness
  (`playerlog.lua`) writes `phases.txt` like the scroll test's.

At the start the HUD's spare is `0666` idle loops a step (about 22,900 cycles) with
step 1b's player, `06FF` (25,000) with step 1a's. The
budget estimate for a step was 15,000-25,000 for logic (SCROLLTEST.md, "The headroom
for logic"). That is with only the player; the level's things don't move yet.

## Enemies (2026-11-29)

`src/enemies.asm`. Every `oEnemy` the generator makes has a slot, in creation order (the
reference model's order too), up to 32: arrays of 32 at `$4700-$49BF` in the CPU's bank
RAM. Types: 1 snake, 2 bat, 3 hanging spider, 4 spider; `$FF` for one not ported yet,
which stays in the static sprite table and doesn't move. The build writes the start
state (`EN0*` tables, `stbuild.py` `ENEMY_TYPES`).

- **Each enemy has its own random stream:** a 16-bit Galois LFSR (taps `$B400`) seeded
  from its slot, the same in the reference model (`gmrun.Lfsr`). `rand(a, b)` is
  a + (s (b - a + 1)) >> 16. An enemy that turns into another keeps its slot and stream.
- **The step, in GM8's order:** the alarms (`en_alarms`) before every step; the push
  blocks; the player; the enemies (`en_step`: oLevel's activation, view +-96, then each
  active slot's step); the animations (`en_anim`); then the player's draw (`FDRAW`, the
  facing its box is mirrored by in the next step's tests); the camera.
- **The snake:** walks, turns at walls and edges, idles for rand(20, 50) steps on a
  1-in-100 roll, falls, dies inside a solid.
- **The hanging spider** waits until its ceiling is gone, or the player passes below it
  within 90 and less than 8 across. Then it becomes a spider in the same slot.
- **The spider** flips down (`sSpiderFlip`, 9 frames at 0.4), then hops at the player.
  An alarm 5-20 steps on starts a bounce; each landing within 90 hops again, 2-5 up and
  2.5 across, with a 1-in-4 rest.
- **The bat** hangs until the player is within 90 and more than 16 below, or its ceiling
  goes. Then it flies at the player at speed 1 while within 160 (straight up, down, left
  or right off a wall), and goes back up to hang beyond that.
- **`distance_to_object` < 90** (`en_dist90`): the gap between the two boxes (the
  enemy's sprite's, the player's sprite's mirrored by its last draw), squared from a
  table.
- **Gravity in exact tenths** (`en_grav`, snake 0.6, spider 0.2): the speed is read back
  from 8.8 as tenths and written with a fraction byte (`TENFR`) that `RINV` reads as the
  exact decimal, so it doesn't drift as a sum of rounded 8.8 steps.
  - Where |yVel| is x.4, `moveTo`'s round(1/frac) is 2.5 and the original's double
    decides it: a hair below gives 3, above gives 2. Which one depends on the integer the
    run of additions started from, so each slot keeps its run's start (`ESTRT`, reset by
    every assignment), and a build-time table from Python's doubles (`NOISE`, 136 bytes)
    says which x.4 points give 3 (fraction byte 101 instead of 102).
- **The bat's speeds as moveTo divisors:** xVel = cos(dir) moves a pixel when time mod
  round(1/|cos|) is 0, and 1/|cos| = dist/|dx|. So round(dist/|dx|) = (floor(K/|dx|) + 1)
  >> 1, K = isqrt(4 (dx^2 + dy^2)), exactly, with no trig table. A bat keeps N and a sign
  in place of each speed (`en_steps`).

### Checked against the original

`playercmp.py --seed --start`; the cart's slots against the reference model's, step by
step:

| enemy | run | result |
|---|---|---|
| snake | 79191, (200,120), 200 still | every step |
| spider | 49, (616,160), 150 still | every step |
| spider | 49, (616,160), 10 still, 30 left, 300 still | every step, the player too (340) |
| spider | 49, a jump and a long fall | every step; the player differs after the fall (below) |
| bat | 39, (376,112), 200 still | to step 53, where it reaches the player |
| bat | 39, (376,112), left and right | to step 177, where it reaches the player |

What stops each run is not ported yet: an enemy touching the player (damage and
knockback), and the player's stun after a fall of more than 16 steps (oPlayer1's "LONG
DROP").

### The cost (DMA off, cycles a step)

| part | mean | most |
|---|---|---|
| activation (all slots) | 1,100-1,500 | 1,530 |
| a snake | 1,700-2,800 | 6,200 |
| a bat (attacking) | 4,900 | 5,600 |
| a spider | 1,200 | 7,500 |
| alarms + animations | 460-600 | 1,300 |

`bat_dir` alone (the square root and two divisions) is up to 2,162 cycles. With two snakes
on screen the default run's worst step has 28 cycles spare (DMA on), against 7,532 before
the enemies. **The enemies' collision tests need the player's treatment (cached cells)
before more types go in.**

**Where the code goes (the user's decision, 2026-11-29):** each area's objects and their
logic in that area's bank (the Mines' snake, spiders and bat in a Mines bank); the fixed
bank keeps what every area shares (the player, blocks, collision, the frame). The fixed bank holds 14,422 bytes, about 1.9K free.

### Faster enemies (2026-11-29)

All of these leave every comparison as it was.

- **The map's cells around the enemy** (`NB`, 3 x 3): every offset an enemy tests (x -1
  to 16, y -16 to 16 from its x, y) falls within a cell of its own. The 9 bytes are
  copied when its cell changes (`ebase`, `nb_fill`), and a point test is then two table
  reads (`DN`, `DN3`) and `NB`. The base is checked inline by the low bytes of x and y;
  `en_load` spoils it for each new slot. When the map starts to change in play (bombs),
  a change must set `NBCX` to $FF.
- **The push blocks only when near:** the pixel box and `blk_query` run only when the
  slot has a block near (`NNEAR`); the old routines (`*_slow`) do the whole test then.
  The slot's block list is made only once it is in view (`en_inview`), from the step's
  candidates (`VBL`: blocks within reach of any in-view enemy, built when first needed).
- **The step's bounds once:** activation (VX - 112, OVY - 112) and the view test (VX -
  19, OVY - 19), so each is one subtraction an axis.
- **`rand(1, n) == 1` as a compare** (`en_chance`): s < ceil(65536 / n) (656 for the
  snake's 1 in 100, 16384 for the spider's 1 in 4). `en_rand` skips the range's leading
  zero bits.
- **Gravity from 0** in a few cycles (a snake on the ground every step).
- **`moveTo`'s time mod n** (`so_mod`, the player's too): n = 2 is the low bit, and while
  `TIMEH` < n only `TIMEL` is divided.
- **The alarm and animation passes** only once a spider exists (`NSPID`).

Cycles a step, DMA off (the default script, seed 79191, two snakes active):

| part | before | after |
|---|---|---|
| activation (and the block candidates) | 1,526 | 1,260 |
| a snake: loading, view test, block list | 1,029 | 616 |
| a snake: moveTo | 496 | 383 |
| a snake: gravity | 271 | 65 |
| a snake: the walk's tests | 2,115 | 864 |
| a snake: isCollisionSolid | 613 | 230 |
| alarms + animations | 609 | 56 |

The primitives alone (simulator): a point test 198 to about 90 cycles, a line 283 to about
120, `en_chance` 51 (`en_rand` was 358).

Spare a step, DMA on (worst / 1% / median): the default script 28 / 406 / 12,614 before,
1,638 / 4,396 / 15,778 after. The seed 49 spider run's worst steps (28 spare) are the
player's fall at 10 pixels a step, where the camera's row steps come every step. The
fixed bank holds 15,621 bytes, about 630 free below $FF80.

## Banks (2026-11-30)

The user's rule: the fixed bank is for general shared routines; each area's objects and
their logic go in that area's bank.

| bank | CPU's half | MARIA's half |
|---|---|---|
| 0 | what reset copies: characters, the char map, the logic map, the build's tables (2,343 bytes, to the CPU's RAM at $5000) | zeros |
| 1 | the Mines: snake, spiders, bat, the alarm and animation passes (`src/mines.asm`, 1,707 bytes) | zeros |
| 2-4 | free (the other areas) | zeros |
| 7 (fixed) | code: the frame, the player, push blocks, the enemies' shared routines, and a few hand-written tables (13,133 bytes on 2026-11-30, about 3.1K free below $FF80) | the sprites ($C0, $E0 blocks) |

(Corrected 2026-12-01: bank 2 is the shell, bank 5 the level generator, bank 6 the
level builder; see "The shell" below. 2-4 above now reads 3-4.)

MARIA's RAM holds the characters ($4000) and the char map ($6000); the CPU's holds the
logic map and the slots.

- **The area's bank is in all through play:** reset copies from bank 0, then selects
  `AREA_BANK` (`CURBANK` keeps it: the register can't be read back). The switch is in
  the fixed bank; banked code never switches, and the step has no switch in it. A
  level's load will select its area's bank the same way.
- **The fixed bank calls the area bank through its header at $8000:** `AREA_STEP` (the
  slot's type in A; the bank's own dispatch picks the routine), `AREA_ALARMS`,
  `AREA_ANIM`. The fixed bank knows nothing of an area's types beyond the shared
  tables (bounds and activation boxes by type).
- **Kept fixed, for every area's enemies:** slots, activation, loading, the collision
  tests and their cell cache, `moveTo`, `en_grav` and its tables, `en_rand`/`en_chance`,
  `en_dist90`, drawing.
- **The build** (`stbuild.py --game`) assembles `src/mines.asm` at $8000 after the fixed
  bank, seeded with the fixed bank's symbols, and refuses a bank-1 name that redefines a
  fixed-bank one. It also checks MARIA's bytes in the window are the same in every bank
  (all zero), so a switch at any moment changes nothing she reads, straddles included.
- Checked: every comparison as before, no rules warnings on the fork, the verify build 0
  wrong bytes, the costs unchanged (worst spare 1,666, median 15,792).

## Contact: the stomp, the hurt, the stun, death (2026-11-30)

**The enemies' side** (`en_collide`, fixed bank, after the enemies' steps as GM8's
collision events come after the step events):
- Each active slot's sprite box against the player's sprite box, mirrored by its last
  draw. The enemy's box comes from its sprite (`EBOXB` by type, plus `ESPR`): the snake
  always `sSnakeWalkL`; the bat `sBatHang` or its flying sprite; the hanging spider; the
  spider flipping or walking. The build writes the boxes (`EBX0`..`EBY1`) from the
  sprites' data. Every one of these sprites has a rectangle mask, not a precise one.
- **Within 12 of the enemy's middle**, either the **stomp** or the **hurt**:
  - **Stomp:** the player not dead, jumping or falling, and above the enemy's y + 8. The
    player gets yVel = -6 - 0.2 yVel. The enemy loses floor(fallTimer / 16) + 1 hp, and
    fallTimer goes to 0.
  - **Hurt:** otherwise, if the player isn't invincible. Blink and invincibility go to 30,
    xVel to -6 or 6 away from the enemy's x, and a life comes off if any are left.
- Each enemy's step checks hp < 1 and dies, the hanging spider's too (its drop keeps its
  hp).
- A range check first (40 either way) skips the far ones; the player's box is worked out
  only when one passes. About 430 cycles a step (DMA off, the default script).

**The player's side** (`src/player.asm`), in oPlayer1's order:
1. **The gamepad's pressed and released, every step** (`pl_pad`). `KEYS` stays as the
   engine last stored it, as kLeft and the rest are characterStepEvent's.
2. **The stun's timer** (while `sStunL` shows), **the fall's timer**, and **the long drop**
   (`pl_active`). After more than 16 falling steps, landing in a ground state stuns the
   player for 60 steps. It costs 1 life, or 2 past 32 steps, or 10 past 48, with a bounce
   of 3.
3. **Stunned or dead:** the state becomes STANDING (unless ducking or in the ledge-flip),
   then the bounces (`pl_still`):
   - gravity of +1 once bounced, else +0.6;
   - a ceiling gives -0.8 times yVel, a wall -0.5 times xVel;
   - the floor gives -0.5 times yVel over 1, else 0;
   - friction of 0.3, stopping under 0.1;
   - the clamp at 10, then `moveTo`.
   Otherwise the engine or the ledge-flip runs as before.
4. **The stun and death sprites** (`sStunL`, `sDieL`, the bounce, fall and thrown ones),
   and `bounced` set again on a fresh floor test (`pl_hurtspr`).
5. **No life left: dead** (`pl_died`); then the invincibility and blink countdowns
   (`pl_count`).

- **Factors as exact fractions** (`vscale`: |v| N / D, rounded to the nearest 1/256), not
  `mul88`'s byte factors (0.8008, 0.3008).
- **Gravity:** the +0.6 uses the enemies' exact-tenths gravity (`vgrav`, now shared: the
  enemies call it through `en_grav`) when yVel is a sum of tenths. Its run starts again
  whenever yVel is not what `vgrav` last wrote. The +1 is added as it is, since the
  bounces make halves and quarters.
- The logs carry the player's life and hurt (`p`: plife, invincible, stunned, dead,
  fallTimer), and `playercmp.py` compares them.

### Checked against the original

| run | what happens | result |
|---|---|---|
| 79191, (200,120), still 260 | the snake hits, knockback, a life off | every step |
| 79191, (376,200), still 120 | a fall onto a snake: the stomp, the snake dies | every step |
| 39, (376,112), still 200 | the bat hits until the player dies; the bat goes back to hang | every step |
| 39, (376,112), left and right | hits, death, the dead player's bounces, a long drop while dead | every step (240) |
| 49, (616,160), a jump and a long fall | the long drop's stun | every step (322) |
| 49, (616,160), still 150 | the spider hits | 1 pixel at step 22: the original's double noise (FINDINGS) |

The player's earlier checks are as before, and the verify build counts 0. The fixed bank
holds 15,442 bytes, about 800 free below $FF80. Spare a step (DMA on, the default
script): worst 896, median 15,302.

## The CPU's bank RAM (2026-11-30)

The user's point: CPU variables (and tables) can live in the CPU's cart RAM, with no code
there and nothing MARIA reads.

| range | holds |
|---|---|
| $4000-$4AFF | the logic map (largest: Olmec's 42 x 55 = 2,310 bytes; the build checks it fits) |
| $4B00-$4DFF | the enemy slots (32 a type), the step's bounds, the player's life and hurt, en_collide's and vgrav's work (moved up from $4700 so a big map can't reach them) |
| $5000-$5FFF | the build's tables (game builds): the background runs, the static sprites, row pointers, the start state of blocks and enemies, `RINV`, the squares, `NOISE`, `DN`/`DN3`, the player's frames and boxes. Kept in bank 0 and copied by reset after the logic map, before the palettes are loaded (the first use) |
| $6000-$7FFF | free |

Nothing the NMI reads moved (it reads only zero-page and console RAM). Reads from the
cart's RAM cost what ROM reads do, so the step's cost is unchanged (worst spare 882,
median 15,190). Every comparison is as before, and the verify build counts 0. The fixed
bank went from 15,442 to 13,133 bytes. The level tables will come from the level's
load (the generator) instead of the build once levels are made on the cart.

## The level loop (2026-12-01)

The basic game comes first (the user's direction, 2026-12-01): the loop, the title, the
HUD, the player's tools, the Mines' hazards and things, then a headroom measurement,
and only then more detail.

**A game:** `game_new` sets level 1, four lives and no dark level (scrClearGlobals),
then `level_new`. **A level's start** (`level_new`, also after an exit or a game over):
- the stack reset, MARIA's DMA off (no lists, no DLIs while it loads), the zero page
  and the lists' RAM cleared;
- the level made: the generator (bank 5) on level min(GLV, 4) and `NDARK`, then the
  builder (bank 6). With `--fixed` the preloaded level is copied again from bank 0;
- the level's state set as at reset before (the player at the entrance, falling; the
  blocks, the enemies, the camera, the lists), DMA on, into the main loop.
- Life (`PLIFE`) carries from level to level.

**Each step** (`lv_after`, after the player's step):
- **The level's time:** oGame adds room_speed (30) to `xtime` each step the player
  lives, and oTransition lets the next level be dark only if xtime's seconds,
  floor(xtime / 1000) mod 60, are over 20. So the cart counts living steps mod 2000
  (`LSTEP`), and `NDARK` = `LSTEP` < 700.
- **The exit** (`pl_exit`, as oPlayer1's "exit level"): up held, on the ground
  (standing, running, ducking or looking up), not stunned or dead, the player's point on
  the exit's cell (the logic map's new bit 3). The player goes to the door's middle,
  still, for the exit animation's 32 steps (sPExit: 16 frames at 0.5), with no player
  step and no contact. Then the level counts up and the next one loads. (The exit's sprite:
  G6-1; the transition room: G3-9.)
- **Dead** (since W6, 2026-12-23: "W6: the game over and the high scores"): GAME OVER,
  the final score, the high scores, the title. A test cart starts a new game at once
  instead of the scores. The generator's numbers go
  on, stirred by POKEY's `RANDOM`.
- **After level 4** the generator keeps level 4's rules (levels 5-8 are the Jungle).

**Checked** (`build/harness/looptest.lua` on a `--genseed 0x12345678` cart): the player
put on the exit with up held left on frame 201; level 2 was built 186 frames later (the
32 steps, then about 2 s). Level 2's characters, map, logic map and block were the
model's, and its cells the original's generator's continued from level 1's last state
($45D318CD). Dead, then the button: a new game at level 1 with four lives. The eight
comparisons are unchanged (none reaches an exit or presses while dead).

## The title (2026-12-01)

The licence asks for "an appropriate copyright notice somewhere in the beginning" and
that a mod be plainly a mod. The title shows:

    SPELUNKY 7800
    AN UNOFFICIAL MOD OF SPELUNKY CLASSIC
    SPELUNKY (C) 2008, 2009 DEREK YU AND MOSSMOUTH, LLC
    USED UNDER THE SPELUNKY USER LICENSE V1.1B. NOT FOR SALE.
    PRESS THE BUTTON

- **When:** at boot, and after a game over (dead, the button: the title; the button
  again: a new game). Test carts (`--fixed`, `--genseed`) skip it.
- **The seed:** each press stirs the generator's state with POKEY's `RANDOM` (XOR), so
  a new game after a game over is new too.
- **How it's drawn:**
  - 320A text: one-byte characters, 40 columns;
  - the font: the original's small font (`sFontSmall`, space to Z), its white strokes,
    without the black outline (320A has one colour). It sits in MARIA's fixed half as
    character graphics (CHARBASE $D0: glyph row r on page $D7 - r);
  - the lines' glyph codes at $D800.
  - Those pages read as holes in the game's 16-line zones, so nothing shows in play.
- **Its display list:** 243 lines like the game's (25 blank, 24 rows of 8, 26 blank),
  one indirect header a line, no DLIs (the game's NMI stays out). It is a constant
  table (`TITLEIMG`, 207 bytes) copied to $1800.
- **Palettes:** 0 white, 1 gold; the game's colours are set again by `level_new`.
- Text lines are at most 31 characters (one header's width).
- **Checked:** `build/harness/overtest.lua` (title, press, game, death, press, title,
  press, a new game in the game's colours); no rules warnings. The eight comparisons
  are unchanged.
- **Cost:** fixed bank 13,665 bytes (+93), RAM tables 3,874 of 4,096 bytes.

## The screen: everything inside the 192-line safe area (2026-12-01)

The user's rule: keep to the normal 192-line safe area, rasters 41-232. Both lists
already do. Each covers MARIA's 243-line window, rasters 16-258 (FINDINGS "The DLL
covers MARIA's whole DMA window"), and draws only in the middle 192:

| rasters | the game | the title |
|---|---|---|
| 16-40 | blank (16 + 9) | blank (16 + 9) |
| 41-56 | the HUD (16) | 24 rows of 8 lines |
| 57-232 | the playfield, 176 lines: 16 - FINE, ten zones of 16, FINE | |
| 233-258 | blank (16 + 10) | blank (16 + 10) |

## The HUD (2026-12-01)

As the original's (`scrDrawHUD`): life, bombs, ropes and money, each an icon and its
number, at the original's x (8, 64, 120, 176 of its 320), in the 16-line zone at the top
of the safe area. (Closed up on 2026-12-23 for the equipment's icons: G5-11.) Each number is left-aligned with no leading zeros, as `string()`
writes it. Life below 0 shows 0. The money is six BCD digits.
- **Characters 1-16 of every level's set** (`area.Hud`):
  - the digits 0-9 are the original's big font (`sFont`), halved, its white as colour 3
    and its black outline left clear;
  - then `sHeart`, `sBombIcon`, `sRopeIcon`, `sDollarSign`, and two spare.
- **Four headers,** one a group (`HUDHDR`, 20 bytes). Each group takes the palette that
  draws its icon closest, so the HUD needs no palette changes:
  - the icons' black outline is left clear, and every other pixel kept to one of the
    palette's colours (the bomb's body is darker than the cave's background);
  - colourful pixels are weighted up, or the heart's white rim picks a grey palette;
  - the digits are drawn in colour 3, so each palette also pays for its colour 3's
    distance from white.
  - Chosen (then): heart palette 4 ($35 red, gold digits), bomb 6 (greys), rope 6
    (grey: its brown lost), dollar 4. The palettes changed since; with the red
    (2026-12-03) it is heart 5, bomb, rope and dollar 6, and grey pixels are kept grey
    (see "A red in the sprite palettes").
- **Written once a level:** `hud_init` puts the headers into zone 0 of both list sets
  ($1900, $2200), and the icons into the HUD's row. The frame builder only steps over
  them (`ZFILL` = 20) instead of writing a header every frame. `hud` rewrites the
  numbers every 4th step.
- **Starts:** 4 lives, 4 bombs, 4 ropes, no money (scrClearGlobals), reset by
  `game_new`, carried from level to level.
- **`--measure`** keeps the hex readout (spare cycles, the lowest, headers, runs, drops)
  with the hex digits as characters 1-16, for the headroom measurements.
- **Checked:** `build/harness/hudshot.lua` (money set to 12500, bombs to 12: "4 12 4
  $12500"), the measure build's readout, the eight comparisons and the builder unchanged.
- Fixed bank 13,851 bytes; RAM tables 3,894 of 4,096.
- **Detail for later:** one digit colour (two now: gold and light grey), the rope's
  brown.

## Treasure and money (2026-12-01)

As oPlayer1's "Collect" block and its treasure pickup (`src/treasure.asm`, each step
after the player's):
- **The money counts up:** a pickup adds its value to `global.collect` (`COLL`) and
  20 to a counter (100 at most). Each step the counter counts down; at 0, up to 100 of
  `collect` moves into the money. The exit adds what is left. The HUD shows the money.
- **The pickup** (not dead, not stunned): if a treasure's box meets the player's
  (x - 8 .. x + 8, y - 8 .. y + 8), the nearest treasure (`instance_nearest`: the first
  made, at the least distance) is collected if it can be. That may be another than the
  one touched. Gold bars can be taken at once; the big gems from their 20th step (their
  alarm[0]).
- **Values (the Mines, levelType 0):** gold bar 500, gold bars 1,000, ruby 1,600,
  sapphire 1,200, emerald 800, kept as BCD (`TKVL`/`TKVH`).
- **The level's treasures:**
  - the builder's list in the level's block: position, kind and rank in the order
    made, sorted by y, at most 48 (100 levels had at most 34);
  - `TRROW[r]` the first treasure with y >= 16 r. A touching treasure is within 23
    pixels of the player, so any nearer one is within 32, and only the rows two either
    side of the player's are looked at.
  - The first version looked at every treasure every step: about 70 cycles each, some
    2,500 a step with 36. The snake run lost a step to it (259 of 260 compared).
- **Taken:** the treasure is marked, and its sprite hidden by setting its still-sprite
  table entry's x high byte to $40, which the frame builder's x test drops.
- **Not yet:** the idol. (Falling treasure and gold bricks' gold: "Moving treasure"
  below; the scarab's value: "The scarab".)
- **Checked:**
  - the logs now carry the money and the collected (`m` field), and `playercmp.py`
    compares them. In the snake run the player picks up a gold bar, and money and
    collected match the original on every step (500 collected, then counted in).
  - `build/harness/trtest.lua` puts the player on a gold bar on a generated level and
    logs the count: 500, the counter 20 down, then 100 a step into the money.
  - The model's list against the original's treasures over 12 levels; the builder
    byte for byte; the eight comparisons unchanged.
- Fixed bank 14,498 bytes; RAM tables 3,869 of 4,096 (the still sprites' room cut to 96
  parts and the runs' to 576 bytes, as 100 levels needed 60 and 388).

## Two buttons, the run, the whip (2026-12-01)

**The controls** (the user's choice): button 1 jumps, button 2 whips; down + button 2
will drop a bomb and up + button 2 throw a rope (so the attack ignores a press with
up or down held). Picking up and dropping items will need a gesture of its own.
**Items** (the user's choice, 2026-12-02; not built yet): ducking + button 1 with an
item in reach picks it up (the original's duck + attack), otherwise it jumps as before;
ducking + button 1 while holding puts it down gently; button 2 while holding throws it
(up + button 2 upward) instead of whipping. Down + button 2 stays the bomb and up +
button 2 the rope, except standing on a chest or crate, where up + button 2 opens it
(the original checks chests before anything else). Down + jump while hanging still lets
go of the ledge (pick-up needs ducking).
- **Two-button mode at reset:** SWCHB 0, CTLSWB $04 (port 1). Button 1 then reads on
  INPT1, button 2 on INPT0, bit 7 set while held; INPT4 no longer sees them. The title
  waits for either. The battery's jumps on INPT1 confirmed MAME's mapping (`P1 Button 1`,
  `P1 Button 2`; the comparison scripts' `a` is button 2).
- The Guide warns that driving port B low can harm a one-button stick; Spelunky can't be
  played with one button anyway. As Triangulum, the cart doesn't test for one.

**The run key** (characterStepEvent lines 117-129, 685-697, 797): holding the attack
while not whipping is the run key (the pad has no other). On the ground with left or
right held, after 10 steps the player speeds up 0.1 a step to 6 (friction 0.98); without
the run key the ground limit is 3. (`RUNK`, `RUNH`.)

**The attack** (oPlayer1 line 1450): button 2 pressed, not ducking or in the
ledge-flip, not already whipping: the sprite becomes `sAttackLeft` (11 frames, its own
box, `SP_ATTACK`), from frame 0 at 0.6 (that step's advance), then 1 a step (line
1024). While whipping: no jump off a ladder (line 218), no ducking (540), the sprite
stays (characterSprite 133). The animation's end (other 7) stops whipping; so does a
stun or death (line 2019).
- The image index is the player's one `ANIM`, as in the original. The engine adds the
  step's speed, so the original's "image before this step's advance" is `ANIM` - 1.

**The whip** (lines 688-811; `pl_whips`, `en_whip`):
- `oWhipPre`, the back swing, appears 16 behind the player while the image is under 2,
  and goes after 3 steps (its alarm). `oWhip` appears 16 in front once the image is past
  4, and goes the step after whipping ends. Each keeps the side it was made on.
- Each step an enemy's box meets one (oEnemy's collision events), its hp goes down 1;
  the enemies' own steps do the dying.
- They're drawn after the player, in its palette (`WGLO`/`WPW`/`WPG`), at their own x.
- The whips' sprites are precise in the original, and the reference model takes their
  boxes, so the comparisons check boxes.

**Checked against the original** (`playercmp.py`):

| run | result |
|---|---|
| a whip standing; a whip and a jump; down held with a press | every step |
| left with attack held 60 steps (the run's speed-up) | every step |
| right with attack held 80 steps, into a push block | 1 pixel on steps 46-49 at the push block (its 1.08: the known doubles case) |
| the snake run: whip to the left as the snake comes | the snake dies on step 172 in both; every step |
| the snake run: facing away, the back swing | the snake dies on step 178 in both; every step |
| the bat run, four whips; turning with a whip | every step |
| the spider run, four whips | as before: the known pixel at step 22 and what follows |

- `build/harness/whipshot.lua` shows the attack and the whip on a generated level.
- **Cost:** fixed bank 15,122 bytes, about 1.1K below $FF80; RAM tables 3,971 of
  4,096. Sprite block $C0 is full (the whip and attack frames start $E0).

## The shell: bank 2 (2026-12-01)

What runs only at the boot, on the title and at a level's start moved out of the fixed
bank into bank 2 (`src/shell.asm`), with the tables only it reads.

| bank | holds |
|---|---|
| 0 | the preloaded level (`--fixed`) and the RAM tables' image |
| 1 | the Mines' enemies |
| 2 | the shell: the boot's clears, the two buttons, POKEY, the title, the preloaded level's copy, a level's starting state and the HUD's headers; the palettes, the HUD's headers and the title's list (768-783 bytes) |
| 3-4 | free |
| 5 | the level generator |
| 6 | the level builder |
| 7 | fixed: everything that runs in play |

- **Calls go through the fixed bank:** `sh_go` (A = the entry's offset in the shell's
  jump table at $8000) sets `CURBANK` and the bank register and jumps; the entry returns
  to `sh_go`'s caller. The shell never switches banks itself. Its copies out of bank 0
  go through the fixed bank's `bank_copy`, which puts `CURBANK` back. The generator's
  and the builder's calls, and the area bank's selection, stay in the fixed bank.
- **Safe for MARIA:** banks 0-6 have zeros in MARIA's half (the build checks), so the
  switch from bank 1 to the shell at a game over changes nothing she reads. During a
  load her DMA is off, and the title draws only from her fixed half and console RAM.
- **Assembled** after the fixed bank with its symbols, as the Mines' bank, and checked
  for redefined names.
- **Saved:** the fixed bank 15,122 -> 14,585 bytes (about 1.6K free below $FF80); the
  RAM tables 3,971 -> 3,712 of 4,096.
- **Checked:** the eight comparisons, the level loop (exit to level 2, a new game after
  death), the title and game-over path, the measure build and the scroll test.
- **Side effect noted for the detail pass:** adding the attack's frames to the player's
  sprite group changed the six sprite palettes, and the HUD's heart now takes a grey
  palette.

## Bombs, part 1: the throw and the flight (2026-12-01)

- **The throw** (oPlayer1 line 1410; `pl_bomb`, between the whips and the attack, as in
  the original's order): down + button 2 pressed, a bomb left, not whipping. The user's
  rule for the original's down + bomb: down and button 2 together throw (xVel +-8 + the
  player's, yVel -3); down already held 4 steps or more before the press drops it (on the
  ground xVel * 0.1, yVel 3). The original's up + bomb (yVel -9) isn't on the pad.
- **The bomb is a slot** (`ET_BOMB` = 5, types 5 and up are things, not enemies: the
  player's and the whip's collisions skip them). `en_new` opens a slot after every slot
  in use, giving back empty ones at the end first. The slot keeps x - 4, y - 4, so the
  bomb's bounds (-4..4) are 0..8 like an enemy's, and its activation and its alarms ride
  on the enemies' passes. ESTAT bit 7 skips its step the step it's made (the original
  steps a new instance from the next step).
- **Its flight** (oItem's step, `bomb_step` in the Mines' bank): in the view +-16:
  moveTo; yVel + 0.6 off the ground, at most 8; walls: xVel * -0.5; the ground: yVel *
  -0.5 if over 1, else 0; xVel * 0.3 (0 under 0.1); settled a pixel up if it can be;
  pushed a pixel off a wall; a ceiling: yVel * -0.8 rising, else down a pixel. Inside a
  solid: a pixel out, else still. The factors as exact fractions (`vscale_mt`); +0.6 by
  `vgrav` while yVel is a sum of tenths, else plain 8.8 (as the dead player's bounces).
- **Its fuse** (`bomb_alarms`): alarm 0, 80 steps, then the fast fuse and alarm 1, 40;
  alarm 1 the explosion (part 2: here the bomb just goes); alarm 2, 10 steps, then it's
  no longer safe. Drawn with `sBombArmed`'s two frames (at 0.2, then 1).
- **The reference harness** now: walks alarms 0-11 in order each step, each as it is
  now (GM8: alarm 1 set by alarm 0 counts down in the same pass; gmrun's dict skipped a
  key made in the pass, which no earlier comparison met); turns button 2 with down into
  the bomb press and with up into the rope press (button 2 held is still the attack
  held: the run key); patches oPlayer1's bomb code to read `global.bombDrop`, set by the
  4-step rule, in place of kDown. The logs' `i` field lists the bombs (compared), `v`
  their speeds (for reading).

**Checked** (`playercmp.py`, the default level):

| throw | result |
|---|---|
| standing, down + B2 | the bomb's place every step (119) |
| crouched 6 steps, then B2 (dropped) | every step, to the explosion (part 2) |
| running left, down + B2 | every step |
| standing, then a jump | every step |
| running right, down + B2 | a pixel off on steps 48-51, the same resting place |
| running right, then a jump | a pixel off on steps 36-37 |

**The pixel:** after a ceiling's bounce (-1.8 * 0.8 = 1.44) the bomb's speeds are
hundredths (2.04, 3.24, -1.62, -1.02), which 8.8 holds a little off (each +0.6 adds
0.0016). At -1.02 the original's moveTo adds a pixel every 50 steps (1 / 0.02), the
cart's -1.023 every 45. Exact decimal speeds for things (x 10000 in 24 bits, moveTo's
divisor by a division) would fix it: about 400-500 bytes, in the list for after the
basic game.

## Bombs, part 2: the explosion (2026-12-01)

- **The explosion is a slot** (`ET_EXPL` = 6), made by the bomb's alarm 1 (`bomb_blow`)
  at the bomb's place: x - 24, y - 24 kept, its box x .. x + 47 by y + 2 .. y + 45
  (sExplosion's mask, inclusive). It is active the step it's made (the player's test
  runs later in that step). sExplosion's ten frames at 0.8 a step: gone at 10, so it
  lives 13 steps. Drawn by `ex_draw` (the area bank's `AREA_XDRAW`).
- **What it meets** (oExplosion's collision events, `ex_all` after `en_collide`, in the
  original's event order): webs (gone), the damsel (not yet), items, bombs (chained:
  alarm 1 = rand(4,8) + the throws'), enemies (hp - 30, xVel rand(4,6) away, yVel -6;
  not ported: gone, their sprite stays for now), solids (in the view +-16, scanned in
  the order made: overhangs above and below, rubble's 12 numbers, gold's 21 or 28,
  spikes above, the logic map cleared, `cell_fix` redraws the cell), push blocks.
- **The player** (oPlayer1 line 1887, `ex_player`): in an explosion's box (x - 8 .. x
  + 8, y - 8 .. y + 8): life - 10, xVel rand(4,6) away from the nearest explosion, yVel
  -6, stunned for 100, burning 50.
- **Burning** (line 462, `pl_burn`): 50 steps, each draws rand(1,5) and, on a 1, two
  numbers for a flame's place. The cart makes no flame but draws the numbers, so the
  level stream stays in step with the original's.
- **Life under -99** (lines 1757-1763, `pl_gib`): the player is hidden, and the hazard
  block (crushed, arrows, rocks, explosions ...) stops: no more hits. Without it, a
  player caught in a blast took 10 a step until the signed life byte wrapped. Dead and
  hidden (line 337, `pl_hidden`): xVel and yVel 0, bounced, so the body sinks a pixel a
  step to the ground, unseen.
- **A thrown bomb hits enemies** (oItem line 312, `bomb_hits` after the bomb's step):
  while |xVel| or |yVel| is over 2 and its box (x - 2 .. x + 2, y - 2 .. y + 2) meets
  an enemy's, the nearest enemy (from x, y) loses 1 hp. The ported ones have 1 and die
  in their next step. Not ported: nothing yet.
- **Not yet:** gold chunks and nuggets from gold bricks (the numbers are drawn, the
  treasure isn't made), flames, blood, rubble, items thrown by the blast, the damsel.

**Checked** (`playercmp.py`, the default level, against the corrected reference):

| test | script | result |
|---|---|---|
| thrown right | `20:-;1:da;150:-` | every step; solids 707 -> 700 |
| thrown left | `20:-;10:l;1:lda;150:-` | every step; 707 -> 694 |
| dropped, the player hurt | `20:-;6:d;1:da;140:-` | every step but a pixel of y at 162 (8.8 against decimals) |
| two dropped, chained | `20:-;6:d;1:da;5:d;1:da;150:-` | every step; 707 -> 695 |
| beside a push block | `--start 520,376`, `10:-;6:d;1:da;150:-` | every step; 707 -> 702 |
| beside a web, the player killed | `--start 360,296`, `10:-;6:d;1:da;150:-` | every step; life stops at -100 |
| thrown at a snake | `--start 408,248`, `10:-;1:da;150:-` | every step: the snake dies to the bomb |

The player battery is unchanged (sphit's spider at seed 49, step 22, and the default
run's mid-jump pixel at step 98, as before).

## Ropes (2026-12-01)

- **The throw** (oPlayer1 line 1318, `pl_rope`, before the bomb's): up + button 2, a
  rope left, life above 0, not whipping, no ceiling right above (colTop: nothing
  happens). The original's down + rope (laid over a ledge's edge) isn't on the pad:
  down + button 2 is the bomb. A thrown rope (oRopeThrow) starts at the player, armed,
  yVel -12.
- **The thrown rope is a slot** (`ET_ROPE` = 7, `rope_step` in the Mines' bank). It's
  an oItem: it flies as the bomb does (`bm_body`) and hits enemies on the way
  (`bomb_hits`), out of the view too (corrected 2026-12-23: FINDINGS "G5-5: the parachute").
  Then its own code: armed and yVel > 0 (0 is a step early), `move_snap(16, 1)` puts x
  on the 16s (halves to even) and leaves y (the grid's height is 1), x moves 8 away
  from the player's side (back the other way if a solid is there), and the rope's top
  is made there. Then it falls 8 a step, one segment a step, until the ground (gone)
  or 17 steps. Drawn as sRopeEnd.
- **The ropes** (`RCNT`, `RPX`/`RPY`/`RPN` in the CPU's bank RAM, at most 16 a level
  since 2026-12-23, 8 before: no throw past them): each the top's place and its count of segments. A segment is
  an oRope, a ladder: its box x + 6 .. x + 9 by y - 4 .. y + 3, so a rope's is x + 6
  .. x + 9 by y0 + 4 .. y0 + 8n + 3 (y0 the top's y, x the top's - 8, on the 16s).
- **Climbing** (`rope_box`): the player's ladder tests ask the ropes when no ladder
  cell answers: the point tests (`pl_lad`: colPointLadder, a ladder above or below),
  isCollisionLadder (`col_ladder`) and instance_place (`ladder_near`, which gives the
  first segment met as the ladder's place: x + 8 is the rope's middle, y + 14 the
  climb's start). Ropes aren't ladder tops (oRopeTop isn't a ladder).
- **Drawn** (`rope_draw`, the Mines' bank's `AREA_RDRAW`, first in the sprites: behind
  everything, as depth 200): the top (sRopeTop, 8 x 8), then the segments two to a
  16-line part (`sRope2`, made by area.py from two sRope) and a last one alone. The segments' x, their line in a zone and
  the check for the view are worked out once a rope (2026-12-23), the parts put in the lists by `sp_in`; dark levels go part by part as before.
- **Looking up and down** (line 658, `pl_look`, found while testing ropes): down or up
  held on the ground or hanging, with no left or right, for 30 steps moves the view 4
  a step (OVY, and the screen's camera with it); the follow and the room's edges pull
  it back at the step's end. Things stepping after the player see the moved view: a
  snake at the view's foot stopped when the player looked up.
- **Not yet:** an explosion meeting a rope in flight (oItem's blast reaction), ropes
  burning in lava (no lava in the Mines), more than 16 ropes a level.

**Checked** (`playercmp.py`, the log's `q` field: the tops and the segments' count):

| test | script | result |
|---|---|---|
| under a low ceiling, then climbing | `20:-;1:ua;40:-;40:u;20:-` | every step |
| an open shaft, climbing to the top | `--start 200,120`, `20:-;1:ua;40:-;80:u;20:-` | every step: 10 segments |
| two ropes, thrown while running | `--start 200,120`, `20:-;8:r;1:rua;30:-;12:l;1:lua;40:-` | every step: 24 segments |
| climbing up, down, jumping off | `--start 200,120`, `20:-;1:ua;30:-;30:u;20:d;6:-;1:rj;30:-` | every step |
| under a hanging bat | `--seed 39 --start 376,112`, `10:-;1:ua;100:-` | every step |
| looking up, looking down | `20:-;41:-;40:u;20:-`, `20:-;60:d;20:-` | every step |

## Hazards, part 1: spikes and arrow traps (2026-12-02)

All of it in the Mines' bank, called through the header (`AREA_SPIKE`, `AREA_SPKD`,
`AREA_TRAPS`, `AREA_ARROW`): the fixed bank has about 540 bytes left.

- **Spikes** are the logic map's bit 16 (`LMK`, and the model's two maps), bit 32 once
  bloodied: sSpikes' box is the cell's x .. x + 15 by y + 3 .. y + 15, sSpikesBlood's
  from y + 4. An explosion that takes the block under them clears both bits.
  - **The player** (oPlayer1 lines 1955-1985, in the hazards' block, `pl_spikes`): the
    box x - 4 .. x + 4 by y - 4 .. y + 8 meeting spikes. Falling onto them (yVel > 0,
    fallTimer over 4, or stunned): life - 99, still, the spikes bloodied (the first
    met: the original takes instance_place with the sprite's box). Dead on them with
    nothing solid at (x, y + 9): y + 0.05 a step (`SPKF`, 13/256).
  - **Dead on spikes** (line 2083, `pl_spkdead`): moving, (x, y) in spikes: the blood's
    rand(1,8) from the level stream.
  - **Snakes and spiders** (oEnemy line 171, the first thing in their steps,
    `en_spikes`): (x + 8, y + 16) in spikes with yVel > 2: hp 0, xVel 0, yVel 0.2; they
    die at the step's hp test. Bats and hanging spiders don't inherit oEnemy's step.
  - The bloodied spikes are drawn since G6-1.
- **Arrow traps** (solids, the generator's kinds 16 and 17): each makes a trigger box
  (oArrowTrapTest) in the level's first step (`tt_build`, in the solids' order).
  - **The box**: left traps scan the 6 cells to the left for the first solid (a push
    block counts) at k: x - 16k + 15 .. x - 2 (k = 1: x - 16 .. x - 1; none: x - 97 ..
    x - 2). Right traps: x + 16 .. x + 16k - 1 (k = 1: .. x + 31; none: .. x + 95). Rows
    y + 1 .. y + 14.
  - **Firing** (the collision phase, `traps_coll`, after the enemies' and before the
    explosions'): a moving thing in the box (the player, or its ledge-flip past frame
    6; an active enemy; a bomb, a rope, an arrow) fires its trap once: an arrow at
    (x - 2, y + 4), xVel -8, or (x + 18, y + 4), xVel 8. The box goes.
  - **Destroyed** (by a blast) before it fired: its arrow at (x + 8, y + 8), still.
- **Arrows** (`ET_ARROW` = 19, `arrow_step`): oItem's flight, their hit on the
  nearest enemy ends them, drawn in one of eight directions (sArrowRight turned by 45
  degrees: image_angle; a falling-right arrow points up-right, as the original's arctan
  gives). A blast destroys them. Corrected 2026-12-02 (the scarab's tests saw the
  first arrow that flew free):
  - **myGrav 0.2 only on the first step it flies** (its create event's), then 0.6:
    oItem's step sets myGrav 0.6 every step out of lava. ESTAT bit 6 once it has flown;
    its yVel run is then 17 (`NOISE`'s row for 0.2 then 0.6s, whose 1.4 sits below 0.4).
  - **A trap's arrow flies the next step.** It is made in the collision phase, after the
    steps; only a blast's arrow (`tt_gone`, made among the steps) waits one.
  - **Stuck** (ESTAT bit 5): set each step it flies over 6, cleared each step it meets no
    wall. Stuck, it has no gravity and isn't pushed a pixel off a wall; at a wall, still
    over 6 after the halving, it goes 2 pixels in and stops.
  - **The player** (line 1786, `pl_arrows`): the box x - 8 .. x + 8 by y - 8 .. y + 8
    meeting an arrow's (x - 4 .. x + 3, y - 1 .. y + 3); the nearest arrow, if |xVel| >
    3 and not safe: life - 2 (if above 0), xVel the arrow's, yVel -4, stunned for 20,
    the arrow gone.
  - **Not yet:** arrows picked up, the explosion's other reactions to items (thrown
    ropes), moving push blocks and treasure firing traps, the lit traps of dark levels.
- **The view at a level's start** (`camera_snap`): the room's view (0, 0), then the
  follow's borders, as the original (it was centred on the player: 32 pixels off, and
  enemies at the view's edge stepped when they shouldn't).

**Checked** (`playercmp.py`; `build/harness/fullreg.sh` runs every comparison):

| test | script | result |
|---|---|---|
| falling onto spikes | `--start 392,456`, `80:-` | every step but a dead body's bounce at 66 (8.8: 1.0 against 1.002) |
| a spider dropping onto spikes | `--seed 57 --start 408,140`, `100:-` | the spider dies on the same step; the same bounce at 50 |
| a trap, the player walking in | `--start 472,120`, `10:-;20:l;40:-` | every step: the arrow, the hit, the knockback |
| a trap, the player jumping | `--start 472,120`, `10:-;1:j;50:-` | every step |
| a trap, standing still | `--start 472,120`, `60:-` | no arrow, as the original |
| a bomb thrown through a trap's box | `--start 472,120`, `10:-;1:da;150:-` | the arrow fires; the bomb a pixel off at 34 (hundredths) |

## The caveman (2026-12-02)

`cave_step` and its parts in the Mines' bank (`build/caveman.asm` is spliced in).

- **Slot types:** the caveman is enemy type 5. Things moved to 16-19 (bomb, explosion,
  rope, arrow) so enemy types 5-15 stay below `ET_BOMB` for every "enemies only" test.
- **oEnemy's part first:** its view test (`active`), spikes (status 99 and no gravity
  for a caveman), and a stunned enemy as a projectile (`cv_proj`: stunned and moving
  over 2, its box x .. x + 16 by y .. y + 16 meets the first enemy, which is hit:
  another caveman stunned, the others hp - 1).
- **Its step:** moveTo, gravity 0.6, the four collisions; inside a solid it's gone;
  idle (a hop at a wall, a counter, then walking with rand(0,1)'s facing), walking
  (turns at walls and edges, 1.5, rand(1,100) back to idle), attacking (3, image speed
  1), stunned (its four sprites by speed and bounce; on the ground the counter, then
  idle with hp left), dead (its body, stunned again if moving). Stunned or dead:
  scrCheckCollisions (from then its bounds start at y + 6). Friction 0.1 a step, under
  0.5 it stops.
- **Its sight** (oEnemySight, `cv_sight`, `sg_step`): every 5 steps idle or walking, a
  probe from its place that moves 10 a step (GameMaker's speed: the motion phase,
  before the collisions); meeting the player, every caveman within 100 of it (box to
  box) that isn't stunned attacks; meeting a solid, it's gone. Up to 16 at once.
- **Its own collisions:** the player (`cv_col`: within 8 of its middle; a stomp from
  above y + 5 stuns it for 200 and costs fallTimer / 16 + 1 hp; else, it not stunned,
  the hurt, yVel -6 if the player is above), the whip (`cv_whip`: not stunned: hp - 1,
  stunned, yVel -3, xVel 2 away from the whip's x), thrown things (`cv_thrown`: not
  stunned: hp - 1, stunned, yVel -6; xVel the thing's * 0.3). The explosion's is
  oEnemy's (hp - 30, rand(4,6) away).
- **Speeds in doubles:** xVel keeps the tenths it was last set to (`ECXS`), and a table
  made in Python doubles (`CXT`) says at each k.4 of the friction whether moveTo takes
  3 steps or 2, and whether 0.5 came out just under (stopped). yVel is also kept in
  1/320ths (`ECYL`/`ECYH`): after a bounce (* -0.5, exact while even) the 8.8 yVel is
  rounded from them each step, since sums of 0.6 in 8.8 drift from twentieths (0.15
  came out 0.156: every 6 steps, not 7). Before a bounce en_grav's runs of tenths go
  on as they were (they know the doubles' x.4s).
- **Drawn:** 15 frames and their mirrored copies (facing right) in MARIA's RAM block
  (80 of its 214 columns used), 0.5 a step (1 attacking).
- **Not yet:** carrying it (no pick-up yet), its blood, Kali's altar, burning's numbers
  (its own stream; nothing after its death uses them).

**Checked** (`playercmp.py`, the default level's caveman at 384, 352):

| test | script | result |
|---|---|---|
| it sees the player, attacks, hurts | `--start 440,360`, `80:-` | every step |
| stomped, stunned, bounces, gets up | `--start 398,328`, `200:-` | every step |
| whipped | `--start 420,360`, `5:-;1:a;5:-;1:a;5:-;1:a;60:-` | every step |
| a bomb thrown | `--start 440,360`, `3:-;1:da;120:-` | every step (the blast out of view: see FINDINGS) |

## Webs (2026-12-02)

- **Where:** a web on the grid (a GOFF thing GO_WEB with no offset) puts bit 64 in its
  cell of the logic map (`wb_init` at a level's start); the explosion, or wearing out,
  clears it. A web's life (12) is its GOFF entry's spare byte: the jumps out of it.
- **The player** (characterStepEvent lines 294 and 744): with (x, y) in a web, not
  climbing, friction 0.2 each way and fallTimer 0 (`ps_frun`); the jump pressed in one
  is the web's own jump (`pl_webjump`, through `AREA_WEBJ`): yAcc + initialJumpAcc *
  2, yVel - 3, xAcc + xVel / 2, jumping, and the web loses a life (gone at 1: its
  eleventh jump).
- **Enemies** (not spiders, not giant spiders) **and things** (treasure and every item too since
  2026-12-22; not ropes, nor the one held) whose box meets a web are stopped every step (`wb_coll`,
  the webs' collision events). Left out: the explosion, "HELP!", a bullet, the boulder. From
  ET_TRS up only the speeds are cleared: ECFL is the damsel's and the guns' own there.
- **Friction 0.2 exactly:** the player's friction multiply takes 0.2 as 1/5, not
  51/256 (`fric_mul`): -7 * 0.2 is 1.4000000000000001 in doubles (moveTo: 2 steps), and
  51/256 gave 1.3945 (3 steps).

**Checked:** jumping out of a web (`--start 216,328`, `10:-;1:j;12:-;...`), wearing one
out (twelve jumps), walking out, a bomb stopped in one: every step. Things thrown inside L1's web
(web_key, web_idol, web_rock; the damsel, web_dam) and a giant spider's gems in its own (web_gems):
every step.

## The giant spider and the Mines' second code bank (2026-12-02)

- **Bank 4** holds the RAM sprite block's image ($8000-$8FFF) and, from $9000, the
  Mines' second code (`src/mines2.asm`), called through the fixed bank's `area2` (A:
  an entry's offset in its header; that bank in and CURBANK with it, the caller's
  back after). It calls nothing in bank 1. Build: stbuild assembles it with the fixed
  bank's symbols and its own tables (`mines2_tables`); `farfix_mines.py mines2.asm`
  makes its long branches.
- **Hanging** (oGiantSpiderHang, type 6, hp 10): oEnemy's own collision and whip (it
  has none of its own). It lets go when hurt, with nothing above it, or with the player
  below within 90 and 8 of its middle: type 7 in the same slot, with its stream (its
  create event's rand(100,1000)).
- **Loose** (oGiantSpider, type 7, bank 4): its step (moveTo, gravity 0.3, walls, a
  crawl between floor and ceiling, idle with alarm 0 rand(5,20), recover, the bounce
  within 120 with rand(3,6) leaps and rand(1,4) back to idle, the squirt's timing), its
  alarm 0 (the jump at the player), its own collision with the player (within 16;
  stomped from above y + 16; the hurt costs 2), the whip and thrown things (hp - 1
  unless whipped in the last 10 steps), its animation in tenths (the flip at 0.8, then
  0.4; the squirt's end).
- **Big collisions:** its 32-pixel box is out of the 3 x 3 neighbourhood the enemies'
  fast tests read, so a big enemy (`EBIG`) takes the slow tests, and a line over three
  cells tests its middle one.
- **Gravity 0.3 in doubles:** a second table (`NOISE3`) for en_grav's x.4 points.
- **Drawn:** two 16-line parts (`gs_draw`), 14 frames in the RAM block (its flip's
  every other frame; its squirt drawn with its walk).
- Its web ball: G6-3. Its paste: G5-7.

**Checked** (seed 38, its spider at 256, 112):

| test | script | result |
|---|---|---|
| it drops on the player | `--start 270,136`, `150:-` | every step |
| the player walks under it | `--start 230,120`, `20:-;20:r;150:-` | every step |
| whipped | `--start 270,136`, `6:-;1:a;8:-;1:a;...` | every step |
| a long run (its squirt's timer) | `--start 230,120`, `400:-` | every step |
| jumping in its web after a hit | `--start 270,136`, `10:-;1:j;20:-;1:j;20:-;1:rj;60:-` | every step but a dead bounce's fallTimer |
| a bomb | `--start 230,120`, `10:-;1:da;150:-` | its death matches; the original's gems then fire a trap |

## The scarab (2026-12-02)

oScarab (type 8, `ET_SCAR`; dark levels only: the generator makes one 1 time in 40 per
place it can) is in bank 4 (`src/mines2.asm`: `scr_step`, `scr_col`, `scr_anim`; the
Mines' bank dispatches type 8 there, the fixed bank's contact too).

- **Its step** (in the view, oEnemy's -20 .. +4 test): moveTo; in a solid at (x + 8,
  y + 8), hp -999; dead, gone (its sparks aren't made). Its status is always IDLE: each
  speed 0.5 toward 0 and to 0 under 1; with both 0 its counter counts down; at 0 a new
  direction (away from the player within 64, else rand(0,360)) at 4 a step and the
  counter rand(10,30); then the bounces (a wall the way it goes turns that speed; right
  then left, top then bottom, as the original's order, so two walls turn it twice).
- **Met by the player:** collected, + 4000 to `COLL` (the Mines) and the counter + 20.
  Whips, thrown things and blasts take its 1 hp (oEnemy's), and it goes on its next step
  in the view.
- **Its speeds are signed 8.16** (xVel in EVXH.EVXL.ECYL, yVel in EVYH.EVYL.ECYH): 4
  cos and 4 sin are any real, and moveTo's round(1 / frac) needs more than 8.8's
  fraction. Each step works n = round(65536 / F) exactly (`scr_steps`: 2^17 / F, a
  16-bit time mod n when n is over 255). A new direction:
  - rand(0,360) (its stream, (s * 361) >> 16): `SCC0-2`, 4 cos r in 8.16 for r 0..90
    (tools/scarab.py `COS4`), by quadrant; 30, 120 and 150 degrees take 1.99998 (the
    double's -1.9999999999999998).
  - away from the player: |a| = floor(4 |a| 65536 / sqrt(s)) = isqrt(floor(a^2 2^36 /
    s)) for a = dx, dy (s = dx^2 + dy^2 < 4096); plus 2^-16 where s is a square, except
    the 24 cases (`SCFX*`, `SCFY*`, all 3-4-5 triangles) where the double fell below.
    About 9K cycles a flee, at most every 10 steps a scarab.
  - Set from outside (a blast, a web: through `cv_ysetx`, ECFL bit 5), the low bytes
    are 0 at its next step.
- **Its counter at a level's start** comes from its slot's stream (the original's
  create event drew it from the generator's; the twin redraws it the same way).
- **Drawn:** sScarab's three frames (image_speed 0.5) in the RAM block (4 more
  columns); never mirrored (its facing stays left).
- **Not yet:** the dark level's darkness (the levels are drawn lit).

**Checked** (`--dark --level 2`: `playercmp.py`'s new flag lets the generator make a
dark level; `build/harness/scarabscan.py` lists the seeds with scarabs):

| test | script | result |
|---|---|---|
| seed 14: the player under it (it flees up, falls back, is collected) | `--start 152,360`, `150:-` | every step, money too |
| seed 14: the player far off (random flights, bounces) | `--start 40,376`, `200:-` | every step |
| seed 14: a 3-4-5 flee (2.4, an exception) | `--start 176,376`, `200:-` | every step |
| seed 14: walking toward it | `--start 40,376`, `20:-;60:r;100:-` | every step |
| seed 14: whipped | `--start 168,344`, `2:-;1:a;60:-` | every step |
| seed 14: a bomb | `--start 152,360`, `3:-;1:da;120:-` | every step |
| seed 99: six scarabs, a trap's arrow flying free | `--start 200,184`, `400:-` | every step, the arrow too |

## Moving treasure (2026-12-02)

oTreasure's step: every treasure in the view (+-16) falls, bounces off walls and slides
on the floor. The code is in bank 2 (`src/things.asm`, after the shell), the first
play-time code there: the fixed bank's `th_call` (A: an entry's offset in the shell's
header) puts bank 2 in and the caller's bank back after, as `area2` does for bank 4.
The treasure's step (`tr_step`: the counting and the pickup) moved there too, which
freed about 500 bytes of the fixed bank; the treasure kinds' tables (`TK*`) are bank 2's.

- **The level's treasures stay a still list** (the builder's, sorted by y) while they
  can't move. TRK bit 6 marks one loose: nothing under it (isCollisionBottom), or a wall
  on one side only (the step would push it off). They are looked at again at a level's
  start and after every blast (`TRCHK`, `tr_check`); a loose one in the view becomes a
  slot (`tr_conv`): taken from the list (bit 7), its sprite hidden, its rank kept. So a
  gem in a brick falls when the brick goes, from the next step, as the original's.
- **Moving treasure is a slot**, a thing of type 20 (small: chunks and the small gems,
  origin 2), 21 (big: nuggets and the big gems, 4), 22 (the gold bars, 8) or 23 (a gold
  bar, 4): x and y less the origin kept, EHP its kind, ECNT its rank in the order made,
  EAL0 its alarm[0] (gems: 20; canCollect at 0, counted in the alarm phase).
- **Its step** (`tr_body`, from the Mines' dispatch): the walls and the floor tested
  before moveTo; gravity 0.6 off the floor (en_grav's tenths); a ceiling turns yVel
  (* -0.8) or pushes it a pixel down; a wall halves and turns xVel; on the floor xVel *
  0.3 (0 under 0.1), a pixel up where it can't stay a pixel lower, yVel 0; a wall on one
  side pushes it a pixel off. It doesn't bounce on the floor (the original's bounce is
  commented out). It sets arrow traps off (their boxes take its sprite's box); webs and
  blasts leave it be (it isn't an oItem).
- **The pickup** looks at the level's list (the rows near the player) and every moving
  slot: the nearest wins, ties to the first made (rank), and it is taken if it can be
  (the level's big gems from the 20th step, a slot at alarm 0).
- **Made in play** (`tr_make`, ranked after the level's): a gold brick's 3 chunks (and a
  big one's nugget) from the blast, at the brick's middle + rand(0,4) - rand(0,4), xVel
  rand(0,3) - rand(0,3), yVel rand(2,4), the level stream's numbers the cart already
  drew; the giant spider's 1-3 big gems at (x + 16, y + 24), xVel rand(0,3) - rand(0,3),
  yVel -2, from its stream. Something made during the steps (the spider's gems) waits a
  step before its own (ESTAT bit 7), as the original's instances made during the step
  phase do.
- **Drawn** as the enemies are (its header from `TKGLO`..); the five kinds made in play
  have their frames in MARIA's fixed half.
- **The logs** carry every treasure's x, y, sorted (`t`); `playercmp.py` compares them.

**Checked:**

| test | script | result |
|---|---|---|
| seed 79191: a bomb thrown left (thl) | `20:-;10:l;1:lda;150:-` | every step: 29 -> 37 pieces |
| seed 39: an emerald in a brick, bombed | `--start 552,248`, `10:-;6:d;1:da;150:-` | every step: it falls from 138, the chunks too |
| seed 38: the giant spider bombed | `--start 230,120`, `10:-;1:da;150:-` | every step: its gems, and the trap they set off |
| seed 38: the same, the player picks a gem up | `--start 214,120`, `10:-;1:da;135:-;40:r;40:-` | every step: 800 collected and counted in |

- **A push block carrying treasure away:** G6-1. **Not yet:** treasure thrown by the player (with the items). (The spider's paste: G5-7.)

## Packed data, round one; test carts from a seed (2026-12-02)

**Packed** (`tools/pack.py`, a copy of the toolkit's, its PR #17; FINDINGS and AREAS
"Packing the CPU side"):
- **The RAM tables** (the level's block and the constants, 3,816 bytes) are packed lz in
  bank 2 (`TABPK`, 1,835 bytes); `sh_copy` unpacks them to `TABRAM` with `pk_lz` (they
  are the CPU's, readable, as lz needs).
- **The area's RAM sprite image** (4,096 bytes) is packed in zero runs in bank 2
  (`SPRPK`, 2,058 bytes); `sh_clear` unpacks it to MARIA's $6000 through $E000 with
  `pk_runs`, which never reads what it wrote (the CPU can't read MARIA's RAM).
- **Bank 0 is empty in the game:** the preloaded level (the original's, for the
  comparisons) is built only into `--fixed` carts; the game makes every level.
- **Bank 4's code starts at $8000** (its image gone; `area2`'s header is at $8000 now).
- Freed: about 11K (bank 0 10,984, bank 4 4,096, less bank 2's 4,037: the packed bytes and
  the unpackers, 54 + 90). `build/harness/unpackcheck.py` boots a game cart and a test
  cart and compares MARIA's sprite block and the CPU's tables with Python's unpacking:
  every byte the same, no rules warnings. The symbol file now lists bank 2's own names
  (`b2.NAME`).

**Test carts from a seed** (the user's question: could a seed stand in for the fixed
level?). The comparisons start in the original's level, made with Python's own random
numbers, which the cart can't make; the cart's generator matches the original's GML
with its own numbers (CartRng: 300 of 300 seeds). So:
- `stbuild.py --game --genseed S [--genlevel L] [--gendark] [--start x,y]` is the game
  cart on that seed, at that level (GSLV, GSND), the player at a test's place after the
  builder (GSTART); a start no longer forces the preloaded level.
- `playertwin.py --cartseed S` generates with the cart's numbers; `playercmp.py --cartseed
  S` builds and compares such a cart.
- First run (seed $1234, level 1, the battery's default script): the level, a bat and the
  player match for 205 steps; at 206 the player is a pixel off after a bat's knockback
  (yVel -0.4: a double-noise tie, accepted under the precision rule).
- **Still to do:** the comparisons' levels are the original's seeds (79191, 38, 39, 49,
  57, 14, 99); moving each to a cart seed means finding a seed with the same situation and
  a start in it. Once all have moved, the preloaded level, bank 3's play state and
  `sh_copy`'s copies can go from the test carts too.

## Rocks, jars and skulls (2026-12-02)

The player's part is in bank 2 (`src/items.asm`, through `th_call`); the items' steps in
the Mines' bank (`rock_step`, `jar_step`), beside the bombs' flight they share.

- **The controls** (the user's, GAME.md "Two buttons"): `im_keys`, at the step's start
  (the end of `pl_pad`, with last step's state as the original's input has), turns these
  presses into `K_I` (KPRS bit 6), the original's attack on an item, and takes away the
  press they replace: ducking + button 1 holding, or with an item's box in x - 8 .. x + 8
  by y .. y + 8 (else the jump stays); button 2 alone or with up while holding (else the
  whip or the rope). Down + button 2 stays the bomb, held or not. The twin's pad does the
  same (`playertwin.py`).
- **Picked up** (`im_use`, after the bomb, as the original's chain): ducking, an item in
  reach, the nearest (instance_nearest: the level's in the order made, then the slots)
  unless its place is in a solid. Bombs and arrows can be picked up too (oItems).
- **Held** (`HOLD`: its slot + 1): its step puts it at x -+ 4 by the player's facing,
  y + 4 ducking (and slower than 2), else + 2 (a jar or skull + 0).
- **Thrown** (scrUseItem's last branch): 8 the way the player faces plus the player's
  xVel, yVel -3; up -9; down on the ground put down (y - 2, xVel * 0.6, yVel 0.5), in the
  air 3; without down, a solid at head height (x -+ 8, y - 10) makes it flat, 1 faster.
  A wall at (x -+ 8, y) puts it 8 back.
- **Dropped:** dead or stunned (still); after 30 steps teetering on a ledge (xVel 2).
- **Slots:** the level's rocks, skulls and jars stay GOFF things, still, until picked up,
  thrown by a blast, or left with nothing under them (looked for after blasts, with the
  treasure). Then slot 24 (rock), 25 (skull) or 26 (jar), x and y less the sprite's origin;
  the GOFF entry keeps its place in the order made (kind + $80, its slot), so the blast
  still meets it in that order. The rock flies as oItem (`bm_body`, `bomb_hits`).
- **The jar and the skull** have their own step (no view test): they break on a ceiling
  while rising (the jar faster than 3; the skull always), on a wall faster than 3 (the
  skull 2), on the floor faster than 3, the jar in a solid, and when, fast, their box
  meets an enemy (hit as a thrown thing hits). Broken: the jar's 3 rubble pieces' numbers
  (one fewer with a wall to a side), then its contents: rand(1,3) a gold chunk, rand(1,6) a
  nugget, rand(1,12) each big gem, rand(1,6) a spider, rand(1,12) a snake (both made not
  active till the next step's activation, their stream the level stream's state); the
  skull's bones' numbers (`for (i = 0; i < rand(1,2); ...)`: rand drawn each time).
- **The blast:** a jar or skull breaks (still ones where they are), a rock is thrown
  (yVel -+ 6, xVel -+ rand(4,6)), a held one is let go.
- **The twin:** the items' random numbers come from the level stream (as the cart's), and an
  enemy made by a thing gets a stream from the level stream's state. The logs' `o` field:
  every rock, jar and skull, kind and place, sorted; H the held one.
- **A bug found on the way:** `im_solid` tested Z after `ROR MT0` (the cell, not what was
  left of the high byte), so every cell but column 0 read empty; the throw's head-height
  rule never fired.

**Checked** (seed 79191, `--start`):

| test | script | result |
|---|---|---|
| a rock picked up and thrown | `624,248`, `10:-;8:d;1:dj;5:d;10:-;1:a;40:-` | every step |
| a jar picked up, thrown up (the head rule flattens it), breaks | `212,232`, `...;1:ua;80:-` | every step |
| the same thrown along | `212,232`, `...;1:r;1:a;80:-` | every step |
| a jar put down | `212,232`, `...;8:d;1:dj;40:-` | every step |
| a skull thrown along, up | `536,168` | every step |
| a still jar in a blast (its contents: treasure) | `456,360`, `10:-;6:d;1:da;5:-;30:r;120:-` | every step |
| a rock in a blast, thrown | `648,248`, `10:-;6:d;1:da;5:-;25:l;100:-` | every step to its rest, then a pixel (friction 0.3 in 8.8) |
| a dropped bomb picked up and thrown | `652,248`, `10:-;6:d;1:da;3:-;8:d;1:dj;5:-;1:a;100:-` | the slide a pixel off for 2 steps (8.8), then every step |

- **The whip breaks jars** (oJar's collision with oWhip, `jr_whip` from en_whip's front
  box): its 3 rubble pieces' 6 numbers and its contents, then its destroy event's as any
  break (so a whipped jar rolls its contents twice).
- **Still ones that would move** become slots at the level's start and after blasts: nothing
  under them (push blocks count: `en_near`), a wall on one side only (pushed a pixel off),
  a jar or skull sunk a pixel into the floor, a jar or rock with its place in a solid.
  Skulls and jars take the level's first step wherever they are (`en_activate` keeps them
  active on step 0): made before oLevel, the original's step before its deactivation.
- **Not yet:** the damsel, carrying an item through the exit, stunned enemies picked up,
  the item key (switching to a bomb or rope in hand).

## Crates, chests, the locked chest and its key (2026-12-02)

In `src/items.asm` (bank 2) beside the rocks and jars; in the Mines' bank only `hv_step`
(oItem's flight for things with an origin of 8: their view test and hits about x, y by
shifting EXC, `bm_body`'s middle from the type's origin, `ITOX`/`ITOY`).

- **Kinds and slots:** a crate (27), a chest (28), a locked chest (29), a key (30); from
  crates a bomb bag (31), a rope pile (32), a bomb box (33). The first three and the bomb
  box are heavy: held at y - 4 (ducking - 2), thrown 4 along, yVel -2 (up -4). The item
  tables now keep the x and y origins apart (`IKOX`, `IKOY`: a bomb bag's is 8, 6).
- **Opening** (oPlayer1 lines 834-940): up + button 2 standing in a chest, a crate or a
  flare crate is the original's attack with up (`im_keys`); `im_open` takes the first chest
  holding the player's point (closed: opened), else the first crate, else a flare crate,
  and each takes the attack away.
  - **A chest:** its look open (`CHOPEN`: its still sprite's table entry, or its slot's
    header; a still one's GOFF spare byte $80, a moved one's EFACE 1); rand(1,12) a lit bomb
    (alarm[1] 40, xVel rand(0,3) - rand(0,3), yVel -2); else rand(3,4) small gems and, 1 in
    4, a big one, each xVel rand(0,3) - rand(0,3), yVel -2. Made in the player's step, they
    step from the next (ESTAT bit 7).
  - **A crate:** rand(1,N) == 1 in turn for 18 items (500 down to 10; `CRTL`/`CRTH`: s <=
    65535 / N on the level stream's next), then rand(1,2) a rope pile, else a bomb bag. The
    bomb box, rope pile and bomb bag are made; the other items not yet (their numbers are
    drawn). The crate goes.
  - **A flare crate** (dark levels): its 3 flares, 9 numbers (W2-2); it goes.
- **The touch pickups** (lines 2291-2335, after the attack's chain): the first bomb bag
  (+3 bombs), bomb box (+12), rope pile (+3 ropes) whose box meets x - 8 .. x + 8 by
  y - 8 .. y + 8, not held, not in a solid. Only ones from crates (cost 0); a level's are a
  shop's.
- **The key and the locked chest** (oLockedChest's collision with oKey, from the collision
  phase: `traps_coll` calls `im_lock`): the held key's box meeting a locked chest's: the key
  gone, the Udjat eye's 2 numbers (the eye not made yet), the chest gone.
- **The logs:** the o field has C, T (t open), L, K, B, P, X; the m field the bombs and
  ropes too.

**Checked:**

| test | script | result |
|---|---|---|
| seed 79191: a crate opened | `--start 344,168`, `10:-;1:ua;60:-` | every step |
| seed 79191: a chest opened (gems, 600 collected) | `--start 520,504`, `10:-;1:ua;60:-` | every step |
| level 2 seed 111: the key carried into the locked chest | `--start 160,248`, `10:-;8:d;1:dj;5:d;3:-;10:l;40:-` | every step |
| seed 79191: a crate thrown | `--start 336,168`, `...;1:a;60:-` | to step 45; then 8.8's friction (0.135 * 0.3 rounds to 0.043, the original's 0.0405) moves it a pixel, off a ledge onto a snake |

- **Not yet:** the items crates and the locked chest give (jetpack, cape, the Udjat eye...),
  flares, bags in a blast, picking up stunned enemies.


## Headroom, measured (step 6, 2026-12-02)

The basic plan's step 6: what the step costs now that the Mines' hazards, enemies,
treasure, items and chests are in.

### How it's measured

- **The idle count can't be trusted for this.** The `s` field and the `--measure` readout
  count idle loops until the next vertical blank. A step that ends inside the blank reads
  2 loops (28 cycles), and one that runs past the blank counts on to the following one, so
  a late step reads as plenty spare. Over the old runs the readout's worst was always 28.
- **`tools/playerlog.lua` now writes `steps.txt`:** for every step, its real time from its
  start (just after the flip) to `frame_done`, DMA and interrupts included, and the time
  to the next step's start (two frames when on time).
- **`build/harness/headroom.py`** sums `steps.txt` over the runs: spare = two frames
  (59,736 cycles) less the step's time, the frames each step really took, the late steps.
- **`PHSTEP=n`** makes the log write `phstep.txt`, one step's phase times (with `--nodma`
  for CPU time). The step count rises partway through the step, so the phases of the step
  the timing lists as n are under n + 1.
- **Phases 70-79** (`;@PROF`): 70 arrow-trap pass start, 71 explosions, 72 treasure
  (`tr_step`), 73 look/whip/rope/bomb, 74 `im_use`, 75 attack and hazards, 76 `im_keys`
  and what follows until the next mark, 77 `sg_step`, 78 the web pass, 79 the trap boxes.
  The per-type marks (32 + type) collide with 58/59 (`cell_fix`) for jars and crates.

### The budget

A step is two frames, 59,736 cycles of real time. On the default run DMA and interrupts
take about 35% of it: the CPU's own work, median 28,699 (DMA off), takes 44,350 with DMA
on. So the CPU has **about 38,000 cycles a step** at that screen's load, less where more
sprites show.

### What it costs (DMA off, the default run, cycles a step, mean)

| part | cycles |
|---|---|
| the frame builder (lists, runs, sprites, DLL, HUD) | 6,270 |
| the player's engine | 7,393 |
| the enemies (activation 1,436, loop and loads 1,650, their steps 5,878) | 8,964 |
| treasure (`tr_step`) | 2,005 |
| items (`im_use`, `im_keys`) | 1,224 |
| arrow-trap boxes (after the change below; 5,399 before) | 2,183 |
| webs | 1,533 |
| push blocks, alarms, animations | 2,381 |
| the rest (camera, collide, attack, hazards) | 2,089 |
| **total** | **33,842** |

### Over all 58 comparison runs (DMA on)

- 8,561 steps; **34% late**: 2,391 took 3 frames, 401 took 4, 116 took 5 to 12.
- Spare: median 2,649 cycles; 5% -33,026; 1% -72,926.
- These runs sit where the action is, so they overstate ordinary play; but each is a real
  place in a real level.

### Where it goes over

- **Busy scenes.** The spike test (`--start 392,456`) has 5 snakes, a caveman and 2 bats
  live: about 60,000 CPU cycles a step, so every step takes 3-4 frames. Per step:
  - `en_load`: 11,400;
  - sprites: 9,400;
  - the web pass: 6,500;
  - the snakes' solid tests: 6,400;
  - the trap boxes: 5,100.
  An active snake costs about 3,000-4,000 with its load. The quiet base is about 25,000,
  so 3-4 live enemies fill the step.
- **Blasts.** The step a bomb destroys solids costs 106,000-139,000 CPU cycles (9-12
  frames with DMA on). The drop test, 11 cells:
  - the explosion pass: 34,500. `ex_gsol` walks every solid the level made (`GSOL`, about
    700) to keep the original's order;
  - the rest around the cells: 65,900 (the rest of the walk, 12 rubble numbers a solid,
    gold);
  - the 11 cell rebuilds: 7,300.
  The explosion meets solids on two steps, so both are long.
- **Per-slot passes.** The web pass, the trap boxes, the treasure slots and the activation
  each walk every slot (up to 32) and filter by type every step.

### Changed in this round

- **The arrow-trap boxes inside out** (`build/patch_trapfast.py`):
  - each moving thing's box is made once and tested against every box (`tt_mark`, hits
    in TTF bit 5);
  - then the boxes met go, and their traps fire, in box order as before;
  - an arrow a box fires is tested against the boxes after it, as the old pass's later
    boxes saw it.
  The default run went from 5,399 to 2,183 cycles a step.
- **No web pass in levels made without webs** (`NWEB` at $4FBF, counted by `wb_init`).
- Every comparison is as before (fullreg: the known differences only). Bank 1 is 15,892
  bytes (+102, about 490 free).

### Speed work, round two (2026-12-02): blasts, slot passes, resting treasure

All exact: the full regression shows only the known differences. Checkpoint
`build/KEEP_headroom3`.

- **A blast walks only part of the solids list.** `GSOL` keeps the original's order, so a
  blast walked all of it (about 700 entries). Now:
  - masks of which 64-entry chunks hold a solid, by row pair and by column, are built
    in the load (`xm_build`, bank 4; `$7340-$73D5`, past the largest grid's flags;
    the generator clears that RAM at each load);
  - `ex_gsol` walks only the chunks set in both its rows' and its columns' masks, with
    a tight loop on x and y; an entry in the box goes to the old per-entry code.
  The drop test's blast walks 192 entries instead of 707 (`build/harness/chunkscope.py`
  shows the chunks for a level and a bomb).
- **Rubble numbers step the level stream** directly (`ex_burn`): `lr_rand`'s range
  multiply runs only for the last of the 12, for the same state and result.
- **The explosion's thing passes use a list.** Each explosion step lists the things within
  2 cells of its box, and the moved ones, up to 16 (`ex_near`, bank 4; more: the whole
  list as before). The web, damsel and item passes walk it in the same order
  (`exn_first`, `exn_next`; `exn_idx` gives an item's entry number).
- **The loose checks after a blast look only near it.** `br_add` (bank 4) widens a
  rectangle by each destroyed cell, 2 cells round. `tr_check` and `im_check` skip things
  outside it; a loose treasure outside keeps its bit and is counted. At a level's start
  the rectangle is the whole level, as before; after the checks it is empty.
- **The web and trap passes skip slots in rows with neither.** `WRP` (`$7FD3`, a byte a
  row pair): bit 0 a web made there (`wb_init`), bit 1 a trap's box (`tt_add`).
  `rp_flags` reads a slot's rows (y/16 - 1 to + 2). A web gone keeps its bit.
- **Treasure at rest skips its step.** A gem lying still changes nothing in its step, and
  the step depends only on the slot and on the solids and push blocks around it.
  - `ENVG` (`$7FEF`) counts changes to those: `rest_clear` (any block moving) and a blast
    that changes the terrain.
  - After a full step that leaves x, y, the speeds (0) and ESTRT ($FF) as they were, the
    slot rests (ESTAT bit 6, `EANL` = `ENVG`).
  - While it rests, with its speeds 0 and `ENVG` the same, the step is skipped.
- **Room:** `rope_draw` and its tables moved to bank 4 (entry 36). Bank 1 is 16,237 bytes
  (147 free), bank 4 4,677, bank 2 10,779, the fixed bank to $FD71.
- **Measuring:** per-type marks are now 100 + type, set just before the type's step; marks
  80-82 (the loose checks), 83-89 (the explosion's passes), 90-95 (a destroyed solid).

| CPU cycles a step (DMA off) | before | after |
|---|---|---|
| the drop test's blast, first step | 138,537 | 65,343 |
| the drop test's blast, second step | 105,781 | 45,850 |
| the busy scene (spike test), median | 59,792 | 52,953 |
| the default run, median | 28,699 | 28,361 |

Over the 58 runs with DMA on, late steps went from 34.0% to 30.6%. Steps of 4 frames or
more went from 504 to 257, and the worst blast from 12 frames to 8.

**What's left in the busy scene** (52,953 a step against about 38,000):
- sprites 9,400;
- five snakes in view, about 2,800 each: the original's floor, wall and point tests,
  already on the cached cells;
- the trap pass 5,100: the snakes walk in rows with trap boxes;
- the caveman 3,300;
- the dead player's bounces 3,600.

The late runs in the regression are nearly all in that one part of the seed-79191 level:
`cave1`, `cvstomp2`, `web`, `push`, `spike`.

## Background gaps: empty stretches as headers into the DMA hole (2026-12-02)

MARIA reads every character a run header covers, empty or not (9 colour clocks each), and
the runs covered whole rows. Now each stretch of 3 or more empty cells is a run of its
own, drawn as a header into the DMA hole: about 13 clocks whatever its width
(FINDINGS "Where MARIA's time goes"). The saving comes on both frames of a step.

- **The runs:** `levelbuild.row_runs` / `lb_runs` (bank 6), byte for byte the same.
  - A cell's code: its palette << 5.
  - A cell in a stretch of 3+ empty cells (no visible layer): code 1.
  - Any other empty cell: the run it's in (0 at a row's start), as before.
  - A run starts where the code changes.
- **They always fit:** a row keeps its gaps only if the runs so far, this row's and 16
  bytes for each row after it stay within `RUNMAX` (now 768); otherwise the row is
  plain. The largest of 100 generated levels takes 662 bytes (384 without gaps;
  `build/harness/runscope.py`). The RAM tables are 4,008 of 4,096 bytes.
- **The header:** `run_pal` (fixed bank) sets `PAL`, `HMODE` and `GAPF` ($7FF2, $7FF3)
  from a run's code. `bg_zone`, `er_right` and `edge_l` write a gap's header as a 5-byte
  direct header (`$40`) at `$90xx`, with byte 0 the map column as for a character run.
  So the scrolling code (`bs_h`, the edge steps, the row shift) works on it unchanged.
  - Every playfield zone is holey-16, and `$9000-$9FFF` (with any offset) is in the hole.
  - Banks 0-6's MARIA halves are zero there, so a player that doesn't skip holes draws
    nothing either.
- **Never wrong in play:** a cell only loses layers in play (solids, overhangs, webs go;
  `lb_cellfix` rewrites characters, not runs), so a gap never covers something that
  later shows.
- **Checked:**
  - `lbcmp.py`: levels 1-4, dark levels and the largest level, all the same as the
    model; a build takes 434-517 ms (350-484 before).
  - `build/harness/gapshots.sh`: the same carts with and without gaps (`SPL_NOGAP=1`),
    screenshots on every 3rd step (`SNAPEVERY`, by step so a faster cart compares like
    with like) of five scripts: 276 snapshots, none differs.
  - The verify build: 0 wrong run bytes on three scrolling scripts.
  - The full regression: the known differences only.
- **Measured (DMA on, the 58 comparison runs):**
  - late steps 30.6% to 23.9%;
  - steps of 4+ frames 257 to 156;
  - median spare 4,508 to 11,298 cycles of real time.
  - On the default run a step's real time went from 44,350 to 41,703 for the same CPU
    work.
- Fixed bank code to $FDB6. Checkpoint `build/KEEP_gaps`.

### The decision on crowded scenes (2026-12-02)

The user's call: for the moment, accept the slowdown where many enemies are active (the
crowded part of the seed-79191 level runs at about 3 frames a step). Activation stays as
the original's, so play still matches it. More speed work only when bank room allows or
play-testing asks for it.

## Carrying the caveman (2026-12-02)

As the original: oPlayer1 line 1573, oEnemy's step when `held`, the caveman's own step,
scrUseItem's last branch.

- **Picking up** (`im_enlift`, bank 2): ducking + button 1 with no item in reach, an
  active enemy's box meets x - 8 .. x + 8, y .. y + 8 (the enemies' sprite boxes and
  `ecl_box`, the pickup's box in `CPL..CPB`), and the nearest active enemy
  (instance_nearest: strictly nearer, the first in slot order) is stunned or dead
  (status 98 or 99; in the Mines only the caveman). The press is a pickup only then,
  else a jump; the twin decides it the same way.
- **Held** (`cave_step`, with `en_held` in bank 2, `CVHELD` at $7FF4):
  - x = px - 12 facing left (its facing 0), px - 4 right (1); y = py - 10 ducking and
    slower than 2, else py - 12;
  - its speeds 0 (as a web stops it), no gravity;
  - the stun's counter runs while held, and a caveman that wakes is dropped;
  - in a solid (stunned or dead, held too) it's gone, and so is the hold;
  - drawn sCavemanHeldL with hp left, else sCavemanDHeldL. The held sprite has 5 frames;
    one of each is kept for the RAM block's room (now 204 of 214 columns). Their boxes
    are 15 and 16, so `EBOXB`'s giant spider and scarab moved to 17 and 23.
- **Thrown, put down, dropped by the whoa:** the heavy item's code (`im_kind` gives an
  enemy the crate's kind). Then `im_enthr` puts its speeds in the caveman's units:
  - yVel * 320 (whole, or 0.5 put down), a new run, `cv_ysetx`'s flags;
  - xVel's tenths: with the player still, 10 times the whole part (24 put down);
    otherwise plain (`$80`).
- **Room:** the bat moved to bank 4 (entry 39) to make room in bank 1: bank 1 is 15,537
  bytes (with the carrying), bank 4 5,494, bank 2 11,488.
- **Checked** (`--start 398,328`: the stomp of the default level's caveman, then
  `30:-;10:r;6:-;6:d;1:dj;10:d` lifts it):

| test | then | result |
|---|---|---|
| carry2 | `6:d;1:dj;40:-` put down | every step |
| carry4 | `200:-` held till it wakes and drops | every step |
| carry1 | `10:-;1:a;60:-` thrown | the flight exact; a pixel in y for some steps after its first bounce; rests the same |
| carry5 | `5:-;1:ua;60:-` thrown up | the same: 9 steps a pixel apart; rests the same |
| carry3 | `5:-;20:r;1:ra;40:-` thrown running | a pixel apart after the bounce, and at rest |

  - **Why the throws differ:** landing takes xVel * 0.3 (3.1 to 0.93), which isn't a
    whole number of tenths, so the cart carries it in 8.8. moveTo then spreads the
    fraction a pixel differently for a few steps.
  - Thrown while running, xVel is 4 plus the player's, never tenths.
  - These are 8.8 differences of the kind accepted for the crate throw.
- `DBGV=1` adds the cavemen's speeds (`w`) to both logs, for debugging; the comparison
  ignores it.
- **Not yet:** the damsel (an oItem, picked up by the item path).

## An item carried through the exit (2026-12-02)

As the original (oPlayer1 line 1040; oLevel's create, scrHoldItem).

- **At the exit** (`im_exit`, bank 2, from `pl_exit` as the exit's animation starts):
  - `global.pickupItem` is cleared;
  - a held light item (rock, skull, jar, arrow, key) is remembered and goes, without
    pieces;
  - a heavy one (crate, chest, locked chest) or an enemy is dropped.
  - Bombs and ropes are never held in the cart, so their branches have nothing to do.
- **At the next level's start** (`im_carry`, after `en_init`): the same kind is made at the
  player's place (`im_make`) and held, whoaTimer at its most. It steps from the first
  step: oLevel's create makes it, not a step. None of the kinds draws random numbers when
  made.
- **`CARRY`** (0 none, else the kind + 1) is at **$2000**: a load's `sh_clear` clears
  `$1800-$1FFF` and `$2200-$27FF`, and `$2000-$203F` is real RAM, not a mirror. (A first try
  at `$1F8E` was cleared by the load.) A new game clears it.
- **Checked:** `build/harness/carrytest.lua` on `--genseed` carts (0x1234, 0x2468):
  - the player is put on the level's first rock and lifts it (ducking + button 1);
  - then on the exit with up held;
  - level 2 starts with a rock held at the player's side, and the screenshot shows it.
  - The twin runs one level, so it can't compare this.
  - The full regression is unchanged.

## Sound, part 1: the driver, the Mines' music, the effects (2026-12-02)

The user's choices: music plays during play (as the original's in the Mines); effects
converted from the original's.

- **The source:** the game's own zip has the music (OGG) and the effects (SFXR WAVs); see
  FINDINGS "The original's audio". Only conversions are in the repository (CREDITS.md).
- **The music** (`src/music.asm`): the Cave theme from a MIDI transcription by opaopa
  (`build/source/music/spelunky_cave.mid`, not in the repository).
  - `sound/music.json` gives the arrangement: lead (track 3) and support (track 2) as
    pure tones, the bass (track 4) in distortion 6 at period 15. The drums and the two
    echo tracks are left out.
  - The toolkit's `pokeymusic.py` builds it: 125 bpm, 48 bars, 631 bytes of song plus a
    369-byte player. Tuning is median 7-9 cents, worst 38. Its `check` runs the 6502
    player against the model: 5,531 frames, all the same.
  - The player's state is at $2100-$2126, its scratch in zero page `$9D-$9F` (the maths
    bytes `MT1-MT3`, free between steps), and its register writes go to a RAM shadow at
    $2130.
- **The effects** (`src/sfx.asm`, ids in `src/sfxids.asm`): `tools/sfxconv.py` measures
  the 17 effects the Mines use, a POKEY frame per video frame. Per frame:
  - the level is the RMS, the loudest frame of all at 15;
  - a tone if the autocorrelation (past its first decorrelation) peaks over 0.5: pure tone,
    or distortion 6 under 126 Hz;
  - otherwise noise, at the AUDF whose rendered noise crosses zero as often.
  - The POKEY version is rendered and measured back: pitch within 0-5 cents for most
    effects, 41-62 for the high coin and gem (POKEY's 64 kHz steps there). The levels
    follow the original's at r 0.98-1.00.
  - 715 bytes in all. `build/sound/cmp_NAME.wav` has the original, then the POKEY version.
- **The driver** (`src/sound.asm`, bank 2; the ring's player in the fixed bank's NMI):
  - **The ring:** each step's end (`frame_done`, `SH_SNDFILL`) ticks the music and the
    effect into the shadow a frame at a time, into a ring of eight frames at
    $2000-$203F, filled to seven (four until 2026-12-03). The HUD's DLI plays one frame
    a frame: eight bytes to POKEY, about 110 cycles.
  - **Timing:** the music keeps the DLI's time when a step runs late. In the crowded
    scene (3-4 frames a step) the cart's channels 1-3 matched the model on all 1,432
    frames. A hitch longer than the queue (seven frames now) holds a note: see "The
    sound queue deepened" below.
  - **Effects:** one voice, channel 4. `sfx_req` (fixed; A the id) keeps the step's
    highest id; the ids are in priority order, a later one cutting an earlier one. A new
    effect is written into the frames already queued, from the next the DLI plays: it
    sounds 3-4 frames after the press, which is the step's own latency.
  - **Silence:** loads and the title have no DLIs, so `snd_quiet` empties the ring and
    silences POKEY there (and sets `SKCTL` 3, `AUDCTL` 0).
  - **Moved:** `CARRY` moved to $212C, the ring's indices are at $212D-$212F.
- **Where the effects are asked for** (the original's playSound):
  - jump, whip, bomb and rope throws, the item throw, death;
  - hurt (enemy, arrow, caveman, giant spider, a blast);
  - hit (the whip, stomps, the caveman whipped or stomped);
  - the exit's steps, gold (coin) and gems (gem);
  - a chest (chestopen), a crate and bags (pickup);
  - a trap firing, an explosion, a jar or skull breaking, the caveman's death.
  - Not yet: the chest's bomb trap sound (it plays
    chestopen), the damsel's.
- **Cost:** about 2,200 cycles of real time a step (the default run's median 41,703 to
  43,917, DMA on). Fixed bank to $FE77 (265 free); bank 2 13,724 bytes.
- **Checked:**
  - `build/harness/pokeylog.lua` logs POKEY's registers each frame; `KEYS` presses
    buttons.
  - `build/harness/sndcmp.py` compares channels 1-3 with pokeymusic's model and renders
    the capture: `build/sound/cart_play.wav` has a jump, the whip, a bomb and its
    explosion, over the music.
  - The full regression is unchanged.

### Sound, part 2: three effect voices, the TIA's two (2026-12-02)

The user's listening: some higher notes sound a little flat, not enough to correct (the
64 kHz clock's steps); some effects can go into the TIA.

- **Three voices, each effect's fixed** (the user's rule: an effect never changes chip).
  Each voice keeps its own priority order (`tools/sfxconv.py` `VOICES`):

| voice | effects, lowest priority first |
|---|---|
| POKEY channel 4 (ids 1-15) | climb1, climb2, throw, pickup, coin, gem, jump, chestopen, die, damsel, kiss |
| TIA 0 (ids 16-31) | steps, jetpack (G5-3), whip, break, arrowtrap, hit, hurt, crunch |
| TIA 1 (ids 32-47) | thump, cavemandie, explosion |

- **A TIA frame:**
  - a tone at the AUDC ($4, $C, $6 or $E) and AUDF nearest the pitch;
  - noise on AUDC $8 at the AUDF whose rendered noise crosses zero as often (its own
    table, made through the toolkit's TIA model).
  - Stored as AUDF, then AUDC << 4 | AUDV.
  - On the frames that are tones, the TIA's 5-bit pitch is median 36-253 cents out
    (POKEY's effects 0-62). These effects are mostly noise; by ear, any can go back to
    POKEY.
- **The driver:**
  - `sfx_req` keeps each voice's highest request (voice = id / 16; X and Y kept).
  - The TIA has its own ring (`TBUF` $27B0, eight frames of AUDC0, AUDC1, AUDF0, AUDF1,
    AUDV0, AUDV1; its place is POKEY's times 3/4).
  - The HUD's DLI copies both rings' frames.
  - The effect state, the TIA's shadow and the rings sit in $27B0-$27FB, past list set
    B's last zone; a load clears them.
  - `snd_quiet` also silences the TIA.
  - POKEY channel 4 at an effect's end: the music's next frame writes it, or, with the music off (the room
    between levels), `sfx_play` silences it (`sp_mu`, 2026-12-22: FINDINGS "The damsel's kiss hung").
- **Room:** fixed bank to $FEC6 (185 free), bank 2 13,938 bytes.
- **Checked:**
  - `pokeylog.lua` now logs the TIA too, and `sndcmp.py` renders both chips and mixes
    them (`build/sound/cart_play.wav`).
  - A jump and the throws on POKEY channel 4, the whips on TIA 0, the explosion on
    TIA 1.
  - The music is still the model's on every frame, and the player battery is unchanged.

### Sound, part 3: drums on TIA 1; the title song arranged (2026-12-02)

The user chose drums on a TIA voice while it's free (option 1).

- **The drums are TIA 1's lowest effects:** hi-hat, open hi-hat, snare, kick (ids
  32-35; `tools/sfxconv.py` `DRUMS`, made, not measured).
  - The kick is a tone falling from 145 Hz to 68 Hz in eight frames, as the title song's
    does.
  - The thump, the caveman's death and an explosion (36-38) cut a drum; a drum doesn't
    cut them.
- **The sequencer** (`src/sound.asm` `dr_tick`):
  - each song's drum stream (`src/drums.asm`, `tools/drumconv.py`: pairs of rows since
    the last hit and its id; one hit a row, the higher id) counts the music's rows;
  - it keeps its own copy of the player's tempo accumulator, started at $FFFF as
    `MU_START` starts the player's, so its rows fall on the same frames;
  - a hit starts on TIA 1 in the frame being made (`sfx_start`, shared with the game's
    requests).
  - Its state was at $213A-$213F and `DRSONG` $27FC. (Corrected 2026-12-03: since part 4
    the six bytes are in the CPU's bank RAM, $7FF5-$7FFA; see below.)
  - `sound/music.json` names a song's drum track and its notes' sounds; the cave's
    MIDI drums (kick 35, snare 38, pedal hi-hat 44, open hi-hat 46) give 286 hits in 575
    bytes.
  - **Checked** (`build/harness/drumcheck.py`): all 79 hits due in 1,341 frames start on
    their frame. Four open hi-hats are counted as closed ones, the two having the same
    first frame. The music is still the model's on every frame.
- **The title song** (song 1, not yet played on the title screen: it has no DLIs):
  - `build/harness/titlearr.py` makes `title_arr.mid` from the user's online conversion
    `title.midi`:
    - its notes on 140 bpm sixteenths, those quieter than velocity 45 left out (mostly
      overtones);
    - lead from C4, support C3-B3, bass under C3;
    - plus the kick from the audio (low hits whose pitch falls a fifth within 0.12 s),
      its pattern filled where half the patterns or more had it (`--regular`).
  - The conversion's notes overlap a lot: pokeymusic keeps one a row (the lead 101 notes,
    788 dropped).
  - 24 bars, 39 kicks.
  - It's a first attempt for the user's ears.
- **Listening** (`build/harness/songwav.py`: the music's model and the drum sequencer's
  frames rendered and mixed): `build/sound/cave_cart.wav`, `build/sound/title_cart.wav`.
- **Room:** bank 2 is 15,628 bytes (756 free), so the sound will want a bank of its own
  (bank 0 or 3 once the tests move to cart seeds).

### Sound, part 4: the title's song on the title screen, four POKEY voices (2026-12-03)

The user: on the title, use all four channels. The arrangement is FINDINGS "The title
song's violin and synth, from the audio" (`build/harness/titlearr3.py`, `title_arr3.mid`).

- **Four voices on the title:** keyboard (ch1), violin (ch2), synth (ch3) and the held
  strings (ch4; the instrument `strings`, a swell). The player owns all four POKEY
  channels (`sound/music.json` `channels` [1,2,3,4]).
  - **In play** the cave song has no ch4 voice, so the player writes ch4 silent every
    frame ($C0: distortion 6, volume 0). The effects voice writes ch4 after it while an
    effect plays. `sfx_play` no longer writes ch4 silent when no effect plays, so on the
    title the music keeps it.
  - The player is about 80 cycles a frame dearer; its worst frame is 1,223 cycles (917
    with three voices).
- **The RAM moves.** Only $2100-$213F of the page is real RAM ($2140-$21FF mirrors the
  stack). The 4-voice player needs 50 bytes:
  - player state: $2100-$2131;
  - POKEY shadow `MU_AUDF`/`MU_AUDC`: $2132-$2139;
  - `CARRY`: $213A (it must survive a load's clear);
  - `SNWR`, `SNRD`, `SNCNT`: $213B-$213D (the NMI reads them);
  - the drum sequencer's six bytes: the CPU's bank RAM, $7FF5-$7FFA. Only `snd_fill`
    reads them, and a song's start sets them.
- **The title's sound path:** the title has no DLIs, so no NMI plays the rings.
  - `sh_title` starts song 1 (`snd_song`, A = the song).
  - Its button wait calls `st_frame` once a frame: the next vertical blank (MSTAT), then
    `snd_frame`, which fills the rings (`snd_fill`, as in play) and sends their next frame
    to POKEY and the TIA, as the NMI does.
  - The press goes on to `level_new`, which quiets the chips.
  - The button is now read once a frame. The press lands at the next vertical blank, so
    a generated level from a title press differs from before (RANDOM is read at another
    moment); test levels come from seeds or the preloaded level.
- **Checked:**
  - `pokeymusic.py check`: 8,001 frames, the 6502 player the model's.
  - On the cart (`pokeylog.lua` with no keys, 1,200 frames on the title;
    `build/harness/sndcmp.py --song 1`): all four channels are the model's on all 1,179
    frames from the music's start; `drumcheck.py ... 1`: 30 of 30 hits on their frames.
  - In play (`sndcmp.py`: the cave's start is now found after the load's silence): 708 of
    708 frames on channels 1-3. Drums: 51 of 56 hits on their frames, the rest cut by
    effects on TIA 1, as before.
  - Rendered: `build/sound/title_cart4.wav` (the model), `build/sound/title_onCart.wav`
    (the cart's capture, the first 20 s).
- **Room:** bank 2 is 15,518 bytes (866 free). The fixed bank is unchanged ($FEC6).
- **Later the same day: the arrangement from the orchestral score** (FINDINGS "The title
  song from an orchestral score"):
  - `title_arr4.mid` (`build/harness/titlearr4.py`): melody, the alternating eighths, the
    arpeggio, the held horn notes; kick and snare from the score.
  - `kicksnare` (TIA 1, id 36) where both fall on a row; the effects there are 37-39.
  - `dr_row`: a drum cuts the drum before it; only an effect keeps a drum out.
  - The title on the cart: 1,179 of 1,179 frames and 60 of 60 drum hits.
  - Bank 2 is 15,549 bytes (835 free). Rendered: `build/sound/title_cart5.wav` (the model),
    `build/sound/title_onCart5.wav` (the cart).

## The snake and the bat animated (2026-12-03)

The user noticed the snake and the bat didn't move their sprites. Each kept the frame the
level build gave it: the snake its object's `sSnakeLeft`, never mirrored, so it walked
backwards going right; the bat `sBatHang`, flying or not. The dropped spider is still
the same (left for the shared MARIA window image: the user's choice).

- **The original** (oEnemy's draw mirrors a sprite facing right):
  - the snake: `sSnakeWalkL`, 4 frames, image_speed 0.4 walking, 0.2 still;
  - the bat: `sBatHang` hanging, else `sBatLeft` or `sBatRight` by the player's side, 3
    frames at 0.5.
- **The frames** (`tools/area.py` `ANIM_KEYS`): the snake's walk both ways and the bat's
  six flying frames, 14 frames of 2 bytes, in the snake's and the bat's palettes. They go
  in the fixed half's sprite blocks (the user's choice: the RAM block has 10 columns
  free); block $E0 is at 211 of 256 columns.
- **The code:**
  - the snake already kept its image_index (`snk_anim`: EANH.EANL, 0.4 or 0.2 a step);
  - the bat now keeps its own in EANH (halves in EANL's bit 7): 0.5 a step while flying,
    from 0 when it takes off (`bat_alive`, bank 4);
  - `an_look` (bank 4, area2 entry 42) sets a snake's or a bat's frame bytes (EN0GLO,
    EN0PW, EN0PG) from those: snake (EANH & 3) + 4 facing right; bat hanging 14, else
    8 + EANH + 3 facing right (tables ANGLO/ANPW/ANPG);
  - `en_draw` calls it for types 1 and 2 before emitting the sprite (fixed bank, 9 bytes).
- **Checked:**
  - the snake and rope-bat runs match the original on every step (161 and 111);
  - the snapshots show the walk both ways and the bat hanging, then flapping
    (`docs/img/anim_snake.png`, `docs/img/anim_bat.png`).
- **Room:** fixed code to $FECF; bank 4 5,652 bytes.
- **On the Pocket** (the user, 2026-12-03): the game tests good.
- **The dropped spider, animated too** (the user asked, 2026-12-03). The original's
  oSpider plays `sSpiderFlip` (9 frames) once at 0.4 a step. Its Animation End then sets
  `sSpider` (4 frames, looping), and the index carries over the wrap. It is never mirrored.
  - Frames: the 13 frames joined `ANIM_KEYS` (14-26; the hanging bat's frame moved to 27),
    in the hanging spider's palette. Block $E0 is now at 237 of 256 columns.
  - Code: the step's counter (`ean_sp`, bank 1) now runs on in the walk: 9 subtracted at
    the flip's end, then 0-3 looping. `an_look` picks 14 + the frame, + 9 in the walk.
    `en_draw` calls it for type 4 too, and skips the hanging spider (type 3, one frame).
  - Checked: the spider, snake and bat runs match as before. The snapshots show the flip
    as it drops and the walk (`docs/img/anim_spider.png`).
  - The giant spider was animated already (`GSP_KEYS`, since step 5c): its flip on every
    other frame, its walk, jump and crawl, and the squirt drawn with the walk's frames
    (`GSFB`).

## The player solid on a ladder (2026-12-03)

The user: the player looks very see-through on the ladder.

- **Why:** `quantize` makes a visible pixel transparent when it's nearer the background
  ($01, almost black) than any of the palette's three colours. On the dark cave that's
  invisible, but on a ladder the ladder shows through. Every player frame lost about a
  third of its visible pixels: the original's black outline and the dark parts inside it.
  The climbing frames (the player's back) lost up to 40%.
- **The fix** (`stbuild.solid_inside`, applied to the player's frames in `area.Sprites`):
  only the dark pixels that touch the sprite's outside (its outline) stay transparent.
  Those inside the body get their nearest palette colour: 9-15 pixels a frame.
  - The palettes, the columns and every other sprite are unchanged.
  - `SPL_SEETHRU=1` builds the old look, for comparisons.
- **What's left:** the outline itself. The original's is black, and the player's palette
  ($24, $29, $3D) has no black, so the ladder's rails still show at the edge. If that's
  still too open, the climbing frames could also have their outline in the darkest
  colour; the player is on a ladder or rope then.
- **Checked:**
  - `build/harness/seethru.py` (`docs/img/climb_fix.png`): the original, the old
    conversion and the new, over the game's ladder and over black.
  - The ladder climb (`--start 56,248`) in the game, old and new
    (`docs/img/climb_before_after.png`).
  - The comparison matches on every step (129).

## The damsel (started 2026-12-03)

The original: `oDamsel` (an `oItem`, heavy, hp 4), `oItem`'s step first (her physics),
then her own. oPlayer1: the pickup (line 1557: `sDamselHoldL` while held), the exit with
her held (line 1055), the whoa's sound (line 432), the throw (line 1994: status THROWN).
The reward is oTransition's: with `xdamsels` over 0 it makes `oDamselKiss`, whose
room-end event adds one life (one a level, however many were saved).

**Her states** (`status`): IDLE (counter 200 down, then YELL: `sDamselYellL`, 10 frames
at 0.5, "HELP!" (`oYellHelp`) at frame 4, back to IDLE at the animation's end); THROWN
(the stun: `counter` down on the ground, then RUN; the sprite by speed: stun, bounce,
fall, flying left or right); RUN (1.5 the way she faces, turning at walls 2 away; 0.8 a
frame); EXIT (at the exit, not held, not thrown: `sDamselExit2`, 17 frames, then gone);
DEAD. Falling faster than 2 makes her THROWN with a scream; inside a solid she dies;
spikes kill her landing; the whip makes her hop (yVel -2).

**The plan, in steps:**
1. **Art:** a third sprite block, `$A0` in the bank window, the same image in every
   bank's MARIA half (banks 0-6), so no bank switch changes what MARIA reads. Her frames
   go there, each facing (16 wide, so 2 columns a frame).
2. **Her slot and step:** a slot of her own from the level's start (type 34), her step
   in bank 3 (free so far; things every area has: a fixed-bank wrapper as `th_call`).
   IDLE, YELL, THROWN, RUN, falling, dying in a solid and on spikes.
3. **The player and her:** picked up, held, put down, thrown (the heavy item's code);
   the exit with her held or on her own; the whoa's sound.
4. **The reward:** a life at the next level's start if one was saved.
5. **Sounds** (`sndDamsel`, `sndSteps`), the whip, the blast (now only its numbers:
   `ex_damsel`), Kali's altar later.

Each step is compared with the original (her place, speed, status and sprite in the
logs' o field).

### Step 1: the window block (2026-12-03)

- **Block `$A0`** (`area.WIN_BLOCK`): `$A000-$AFFF` of MARIA's half, the same image in
  banks 0-6 (`stbuild`). The playfield's zones are holey-16, so `$9000-$9FFF` and
  `$B000-$BFFF` read zeros: a straddle below the block reads nothing, and the gaps'
  headers (`$90xx`) still read zeros. The build checks the banks are equal and that the
  window has nothing outside the block.
- **Her frames** (`area.DAMSEL_KEYS`): 59 frames each facing, plus "HELP!", 118 keys;
  equal images are placed once (the yell repeats frames, the exits share theirs, a few
  are the same mirrored): 52 placed, 104 of the block's 256 columns. Her still frame
  stays where it was, so the CPU's half and bank 7 are byte for byte `KEEP_solid`'s.
- **Her palette** is the still damsel's, which the grouping shares with the gold bars and
  others: browns and pink, no yellow hair or red dress (`docs/img/damsel_frames.png`:
  the original over the cart's, from `build/harness/winshow.py`).
- **Checked:** the fork runs a game from the title with no rules warnings
  (`build/harness/gate.lua`, 1,800 frames of play, its bank switches included).

### Steps 2-4: her slot, the player and her, the reward (2026-12-03)

**Where it lives.** `src/damsel.asm` in bank 3 from `$A400` (a fixed build's preloaded
level fills `$8000-$A3FF`; the generator's builds leave the bank empty otherwise), 1,766
bytes with her look tables. The fixed bank's `dm_call` (A: an entry's offset in the
header at `$A400`, X kept) has the bank in and the caller's back after, as `th_call`
does for the shell; her code reaches the shell's `im_gone` through `th_call`
(`SH_IMGONE`, `$36`). Entries: 0 her step, 3 her animation, 6 picked up, 9 thrown or put
down, 12 carried through the door (press up), 15 "HELP!"'s step, 18 her create, 21
carried onto the door.

**Her slot** (type `ET_DAMSEL` 34; "HELP!" is type 35, `ET_HELP`): made at the level's
start by the loose pass (`im_check`: item kind 12, flags bit 2 "always a slot"), x - 8,
y - 8 as the heavy items. Fields: ESTAT status, EHP hp, EFACE facing, EANL image_index
in tenths (0.5 and 0.8 are exact), ERNL counter, ERNH hit, EAL1 her sprite (`DS_*`, the
order of `area.DAMSEL_SPRITES`), ECFL flags (bounced, dead, image_speed 0.8, invincible,
through the door, myGrav 0 for the next step). Her look: `DMBASE[sprite] + frame` (+59
facing right) into `DMGLO`/`DMPW`/`DMPG`, built by `stbuild`.

**The step**, in the original's order: oItem's (the Mines' `hv_step`), then hers: the
door (her x, y on an exit cell, not held, not thrown: `sDamselExit2`, `DMSAVED` + 1),
invincible while exiting, hit down, in a solid (not held): gone; spikes at (x, y + 6)
with yVel over 2: dead, the spikes bloodied, myGrav 0 for one step (`hv_fly` reads the
flag), yVel 0.2; falling faster than 2: THROWN; held: the player's facing; then the
state (IDLE, YELL with "HELP!" at frame 4, RUN, THROWN, SLAVE).

**The player and her:** picked up (`sDamselHoldL`), held (y as the idol's), thrown or
put down (THROWN, counter 120, y - 4, before the heavy throw's speeds), carried through
the door by pressing up (`sDamselExit`), and carried onto the door (below).

**The reward:** `DMSAVED` (`$213E`, RAM a level's load leaves alone) counts her through
the door; the next level's start adds a life if it is over 0 (oDamselKiss's room end:
one a level) and clears it. A new game clears it.

**Compared with the original** (playercmp's new `d` field: status, x, y, facing,
sprite.frame, counter, hp; `h` for "HELP!"):

| test | what | result |
|---|---|---|
| dm1 | idle, yell, "HELP!" rising, idle (260 steps) | every step |
| dm2 | picked up, thrown, stunned, runs, falls off a ledge, bounces | every step; her run's frame differs on 5 (below) |
| dm3 | picked up, put down, stunned, runs | every step |
| dmexa | carried onto the door (`--dmat` moves her there) | every step to the player's exit |
| dmexb | put down by the door, runs in by herself, gone after `sDamselExit2` | every step |
| dmspk | falls onto spikes, dies, sinks to the floor | every step |
| keylock | a shop's damsel (SLAVE) in view | every step |

All six damsel tests are in `build/harness/fullreg.sh`.

**What the comparisons found:**
- **Carried onto the door, she goes in at once.** oPlayer1 line 2338 (the step's end):
  the player's x, y on an exit while holding her (active, hp left) puts her through it
  (`sDamselExit2`, status EXIT, active off, no longer held), with no button pressed;
  the press-up exit (line 1055, `sDamselExit`) then finds nothing held. The cart does
  it in `im_dmdoor` after the item presses (`SH_IMUSE`), dead or not, as the original.
- **A stunned or dead player only lets her go** at a step's start: line 606 clears `held` and
  `holdItem`, no change of status. Hurt by the hazards later in the same step (an arrow, a blast,
  spikes, lines 1765-1985), line 1987 runs with the thing still held: it flies off at the player's xVel, yVel -6,
  the damsel THROWN (`im_hurt`, SH_IMHURT, from `pa_nohaz`; every held thing). *Corrected 2026-12-23: this
  said line 1987 never runs. FINDINGS "The damsel left lying on the door".*
- **A shop's damsel** (the Kissing shop: `scrRoomGen`'s "D" tile) starts as SLAVE, for
  sale, facing the player. The cart can't tell her from the level's list, but shop rooms
  hold only the shop, so a damsel in a room with a shopkeeper is the shop's: `im_dmshop`
  sets SLAVE at her create. Her sale is the shop's work, later.
- **"HELP!" rises 0.1 a step in doubles**, drawn floored: a pixel up at step 1, then at
  11, 21, 31 where its y is 5-16 or 65-256, else at 10, 20, 30. The slot picks the
  pattern at its making (EVYH).
- **Her run's frame** (image_speed 0.8) is exact tenths on the cart and doubles in the
  original: where the sum lands on a whole frame the original's is just under it, a
  frame later for one step (5 steps in dm2). Accepted as the doubles' noise;
  playercmp reports it apart ("her animation frame alone differs").
- **The heavy put-down's speed:** 4 x 0.6 is just under 2.4 in doubles, so moveTo
  spreads it 1 in 3, not 1 in 2 as `RINV` reads 0.4. `im_throw` now writes the fraction
  101 for +-2.4 (crates and chests too: no test covered a heavy put-down before).
- **After the spikes**, her yVel runs 0.2, (myGrav 0), 0.8, 1.4 ... in the same doubles
  as an arrow's run, so her `ESTRT` is the arrow's row (17) and the x.4 step spreads as
  the original's. Each time it passes 2 the spikes catch her again: she sinks a pixel
  or two at a time.
- **Test aids:** `playercmp --dmat x,y` moves the level's damsel there (or makes one) in
  `levelgen.generate`, for the reference run and the cart alike. The cart's log starts
  its step count again after the player's exit (the next level): the loader keeps each
  step's first row, so a comparison ends at the exit.

### Step 5: the whip, blasts, thrown things, her scream (2026-12-03)

**What the original does to her** (each as its event has it):
- **The whip** (oDamsel's collision with oWhip and oWhipPre, no machete): not THROWN,
  status under EXIT (or SLAVE), hit 0: yVel -2, hit 10, `sndHit` and her scream.
- **An explosion** (oExplosion's collision with oDamsel): not invincible: hp - 100, xVel
  rand(4,6) away from the explosion's x (equal: left), yVel -6, burning 50, THROWN.
  oExplosion's collision with oItem runs for her too, after (she is an oItem): yVel -+ 6
  more, xVel -+ rand(4,6) more, let go if held. Both draw from the level stream.
- **Burning** (her step, not invincible): rand(1,5) == 1 makes a flame at rand(4,12),
  rand(4,12), 50 steps. The flames' numbers are the level stream's.
- **A thrown thing** (oItem line 420, inside the "|xVel| or |yVel| over 2" block, after
  the enemy hit): its box x-2 .. x+2 meeting hers (not itself), she not invincible, not
  dead, hit 0, and not (held and the thing safe): let go, hp - 1, yVel -6, THROWN,
  counter 120, hit 10, xVel the thing's * 0.3, `sndHit`; an arrow goes.
- **A thrown jar or skull** (oJar, oSkull line 197; they don't run oItem's step): fast,
  its box x-3 .. x+3 meeting hers: the same hit with no tests at all (not even
  invincible) and no hit 10; the jar breaks.
- **Her scream** (`sndDamsel`): dying in a solid, falling fast (THROWN), the yell, the
  whip, thrown or put down (scrUseItem), and let go by the whoa (line 432).

**The cart:**
- Bank 3 entries 24 `dm_whipped`, 27 `dm_blast`, 30 `dm_struck` (carry set: hit), 33
  `dm_jarhit`; `dm_hitcore` is the shared hit, `dm_burn` the flames' numbers (EANH her
  burning). hp stops at -128 (a signed byte).
- Bank 1: `dm_meet` (her slot, active, not slot A, whose sprite's box meets CPL .. CPB);
  `dm_whipc` (the area header's `AREA_DMWHIP`, $8030), called by the fixed bank's
  `en_whip` after each whip's enemies; `bomb_hits` runs `bh_scan` (the enemies) then
  her; the jar's flight tests her after its enemy; `ex_damsel` takes her slot (her
  level entry is a moved one) to `dm_blast`. It read `TITEM` with the moved bit set
  before (past the table).
- Her scream: `sndDamsel` (0.09 s) converted by `sfxconv.py` as the ninth POKEY effect
  (`SN_DAMSEL` 9, 6 frames, 13 bytes; the other effects unchanged). `dm_scream` plays
  it; the whoa's let-go in `im_keys` too.
- **Not in the cart:** a shop damsel's shopkeeper anger (no shopkeeper logic yet),
  "safe" on thrown things other than bombs (an item the player threw less than 10 steps
  before picking her up would hit her; only bombs keep `safe`), the flames and blood.
- Sizes: fixed bank to $FF02 (+6; $FF3A with the `vgrav` fix below), bank 1 15,812 (+141),
  bank 2 15,900, bank 3 2,141.

| test | what happens | matches |
|---|---|---|
| dmbomb | a bomb beside her: thrown, burning, dead | every step (her hp read as -128 below that) |
| dmwhip | whipped: the hop | every step |
| dmrock | a rock thrown at her: stunned, bounces | every step but one (8.8, below) |
| dmjar | a jar thrown at her: stunned | to step 63 (8.8, below) |
| dmarrow | an arrow trap's arrow hits her | every step |

**What the comparisons found:**
- **Her ground test missed a pixel** (in `dm_thr` since step 2): isCollisionBottom(2)
  is row y + 9, slot row 17, and from a slot y of 15 into its cell that is two cells
  down, outside `eline_h`'s 3 x 3 cells (its `DN3` table stops at one cell down). So at
  y 375 above a floor at 384 the cart saw air, and her stun counter stepped a step late
  (dmrock). Her rest y (376) never meets it; a bounce through 375 does. She now uses
  `elh_slow` for that row. (Any test of row 17 or more through `eline_h` has the same
  limit.)
- **`rockbomb` now matches** (it differed from the start): `ex_damsel` had drawn a random
  number for moved entries whose out-of-range `TITEM` byte had bit 2, and without it a
  fault in `vgrav` showed (FINDINGS: "Gravity's tenths overflowed past 12.7").
- **The original's hp goes on down**: 4, -96, -196 in two blast steps. The cart's byte
  stops at -128; only hp > 0 matters to her. playercmp reads the original's under -128
  as -128 and says so.
- **8.8 against doubles, twice:** dmrock's xVel after a bounce (-0.2241 in the
  original) spreads 1 in 4 or 5 by one 8.8 step, a pixel for one step. dmjar's last
  slide is -0.0324: no 8.8 fraction gives moveTo's 31 (8/256 gives 32), so she moves on
  another step and stays a pixel off while stunned. Both are the accepted 8.8 noise.
- **Writing these tests:** the player starts facing right (`sStandLeft` drawn
  mirrored), picks up only what is within about 8 pixels, and a snake on the row breaks
  a thrown jar first. `build/harness/jartrace.py` (who destroys a jar) and
  `dmytrace.py` (her y, counter or xVel writes with the event stack; `DMTR=xVel`) find
  such things in the reference; `playerlog.lua` with `DBGW=1` writes the cart's side
  (her y and counter writes with the PC, and each row test's inputs) to `dbgw.txt`.

## Blood, flames and smoke: the particles (2026-12-03)

The user asked whether flames and blood were doable; the plan was a separate pool of
cosmetic particles, simplified flight, trails off at first, then a measurement.

**What the original has** (oDetritus and its children, `scrCreateBlood`,
`scrCreateFlame`):
- **oBlood, oFlame** (parent oDetritus): xVel random(4) - random(4), yVel -1 -
  random(2), grav rand(1,6) * 0.1, life 60 (20 once on the floor), bounds -4 .. 4.
  moveTo, then (bounce) yVel += grav below 6, a ceiling while rising: yVel * -0.8, a
  wall: xVel * -0.5, the floor: yVel * -0.5 over 1, else 0. yVel past 6, out of the
  view or more than 32 detritus: gone. Blood animates (3 frames at 0.3) and leaves
  oBloodTrail every 4 steps when `graphicsHigh`; a flame leaves oFlameTrail every 2 and
  an oSmokePuff when it goes. `scrCreateBlood`/`scrCreateFlame` make one only while
  fewer than 16 detritus exist.
- **oSmokePuff**: up 0.1 a step, 8 frames at 0.4, gone at the end. **oBurn** (burning's
  flame): up 0.1, 9 frames at 0.4, gone at the end or inside a solid.
- **Who makes them, in the Mines:** a bomb's blast (3 flames at its middle); an enemy's
  death (snake, spiders, bat: 3 blood at x + 8, y + 8; a giant spider 4 at x + 16,
  y + 24); the caveman (in a solid: 3; its first landing stunned: 1; the whip: 1; a
  thrown thing: 1); the player (the first landing dead or stunned: 3; life under -99:
  3; a fatal long drop: 3; an arrow's hit: 3; dead on spikes: rand(1,8) == 1 gives 1;
  burning: a flame at rand(4,12) - 8 each way); the damsel (in a solid: 3; spikes: 3; a
  thrown thing or jar: 1; burning: a flame at x + rand(4,12)); a jar or skull broken: a
  smoke puff.
- **None of it matters to play** in the Mines: only the Kapala (not in the Mines)
  collects blood. The reference twin draws their numbers from Python's own generator,
  not the level stream, so the comparisons never see them.

**The cart** (`src/mines2.asm`, bank 4, `dz_*`; RAM `DZ*` in `src/enemies.asm`):
- **A pool of 8**, outside the 32 slots, in the CPU's bank RAM the generator uses only
  while it makes a level: its room template (`GTMP`, $7F00-$7F4F) and the gap after
  `things.asm`'s `TBS` ($7F9C-$7FCD). A level's start (`xm_build`) empties it. A new one
  takes a free entry from the next in turn, else the next in turn (the oldest made).
- **Their own random numbers**: a 16-bit LFSR (taps $B400) in `DZR0/DZR1`, 8 shifts a
  byte. The level stream is untouched; the burning flames' two positions still come
  from it, as before (they were drawn and thrown away).
- **Flight, simplified:** x, y in 8.8 with a fraction byte each; after each axis's
  move, the side it moves to is tested at one point (x + 4, x - 5, y + 4, y - 5, from
  the bounds) and, in a solid map cell or off the map, it goes back to that cell's edge
  (moveTo stops there: x + 4 at the cell's start, x - 5 at its end, so x = start - 4
  or start + 20; y the same). Then the original's gravity and bounces; the wall, floor
  and ceiling they test are the ones the two moves met (no more map tests; a wall on
  the side it isn't moving to is missed). * 0.8 is 0.8125 (v - v/4 + v/16). Push
  blocks are not looked at. No trails and no view test (the draw leaves out what is
  off screen); life does the rest.
- **Cost** (CPU time, `--nodma`, `SPL_PROFBANKED=1`, marks 80 step and 81 draw): about
  100 cycles a step each for an empty pool; about 700 a particle to step (2 map tests)
  and 300-450 to draw.
- **A flame gone becomes a smoke puff** in its own entry. Blood animates; smoke and
  burning's flames rise 0.1 and step their frames by 6/16 (0.375 for 0.4).
- **Drawn** after the enemies (`DZ_DRAW` through `area2` from the sprite phase), at
  ((x - 4) / 2, y - 4), one byte wide; the step runs after the animation phase (bank
  1's `AREA_ANIM` entry is `an_dz`: `en_anim`, then `DZ_STEP`).
- **Art:** `area.PART_KEYS` (sBlood 0-2, sFlame, sSmokePuff 0-7, sBurn 0-8: 21 frames,
  one column each) in the window block, each frame in its closest palette, as the late
  frames are; `stbuild.mines2_tables` writes `DZGLO/DZPW/DZPG` and the map's size.
- **The hooks:** bank 1 `en_bleed` (the snake's, the spiders' and the caveman's deaths),
  `dz_exc` (the slot being run, + A, + Y), `cv_bld1` (slot X + 8), `pl_bleed3` and the
  header's `AREA_PBNC`, `AREA_PGIB`, `AREA_PBLIF`, `AREA_PBURN` ($8033-$803C) for the
  fixed bank's player sites; bank 4 `dz_bleed`/`dz_gsbleed` (the bat, the giant
  spider); bank 3 `dm_blood`, `dm_bloodx`, `dm_dz`.
- **The pool in use** (`DZN`): a spawn sets it, the step clears it when none is left,
  and the step and the draw are skipped while it is 0. Without it the empty pool's two
  `area2` calls and loops cost a few hundred cycles every step, and a busy scene's
  borderline steps went late (dm1, which makes no particles: 23 late steps before, 39
  with the empty pool running, 24 with `DZN`).
- **Late steps** (the 66 comparison runs, `headroom.py`, DMA on): 25.6% before; 27.4%
  with the first build (six map tests a particle, no `DZN`); 27.1% with two map tests;
  **26.5%** with `DZN`. Median spare 11,092 -> 10,960; the worst blast step 8 frames ->
  9 (webbomb). The full regression is as before in all three.
- **Sizes:** fixed bank to $FF3C (3 bytes fewer than before: the player's sites became
  JSRs into bank 1, the draw's `DZN` test added 5), bank 1 16,208 (+396), bank 4 6,932
  (+1,275), bank 3 2,284 (+143). Checkpoint `build/KEEP_particles`.
- **Not done:** trails, the enemies' own burning (no enemy burns in the cart yet), the
  jar's hits on enemies, a shopkeeper's blood, lava and water.
- **Checked:** the full regression is unchanged (`fullreg_dz3.txt` against
  `fullreg_dm6.txt`: only drop's run ends a step sooner, same result); the snapshots
  (`build/harness/dzsheet.py`, a contact sheet of a run's `SNAPEVERY` snapshots) show
  the blast's flames bouncing and turning to smoke, the player's blood on spikes, the
  damsel's burning flames. `playerlog.lua` with `DZLOG=1` writes the pool each step to
  `dz.txt`. A drop that seemed stuck in the air had grav 0.1 (rand(1,6) * 0.1 allows
  it): it rose for 17 steps and landed on a ledge, as the original's would.
- **Colour:** at first blood came out brown-orange: none of the eight palettes had a
  red, and the HUD's heart was grey for the same reason. See "A red in the sprite
  palettes" below.

## A red in the sprite palettes (2026-12-03)

The user: "Red is kind of an important color. Try making room for it." Blood, the HUD's
heart and the damsel's wounds want one red, so one sprite palette keeps it.
- **How it is placed** (`area.Sprites`, after the groups are made): the red is
  `nearest7800((192, 0, 0))`, sBlood's main colour, which is **$34** (130, 42, 13) in
  the fork's NTSC table. That table has no saturated red at this brightness; $44
  (131, 32, 60) leans to purple. For each group, its three colours are fitted twice:
  - free (k-means, as before);
  - with the red fixed and the other two fitted around it (20 Lloyd steps).
  The red goes to the group that loses least, **among the groups whose palette keeps a
  white** (the HUD's heart is red with a white rim, and its digits are colour 3). If no
  group keeps a white, it goes to the cheapest group overall.
- **The cost a pixel** (the frames' squared RGB error, with the red minus without): P2
  550, P3 107, P4 1,267, **P5 219**, P6 1,046, P7 302.
  - The cheapest, P3 (the spiders, push blocks, chests, Kali's and the tiki's heads),
    was tried first: $02,$04,$06 became $03,$34,$06. Its brightest colour is a mid
    grey, so the heart could not use it with readable digits.
  - P5 (webs, bones, skulls, rocks, dice, paste, the bomb bag, the compass) takes it:
    $06,$0B,$0F becomes **$34,$08,$0D**. Its greys lose a step (two greys, not three);
    in the snapshots webs and bones still read as grey.
- **The HUD:** with the red in P5, the heart picks P5, red with a white rim and white
  digits. The bomb's dark grey then went to the red, because $34 is about as near to
  it as $08. So the HUD's chooser now adds the difference in chroma (max - min channel)
  twice to each pixel's distance, and a grey stays grey. Chosen: heart P5, bomb P6 (its
  body $03, dark; its digits $3C, a pale peach), rope P6, dollar P6.
- **The particles' and late frames** pick their nearest palette as before: blood and
  the damsel's wounds now land on the red. Flames, burns and smoke are unchanged
  (orange and grey).
- `SPL_NORED=1` builds without the red; `SPL_REDPAL=n` forces it into palette n (a
  trial knob).
- **Sizes:** unchanged (bank 2 15,900; the packed sprite image was 100 bytes smaller
  with the red in P3).
- **Checked:** the comparisons are unchanged (spike, gsp, cvbomb, dmbomb with
  `SNAPEVERY`), and the full regression is the same (`fullreg_red.txt` =
  `fullreg_dz3.txt`); checkpoint `build/KEEP_red`. Images: `build/dz/red3way.png` (no red, red in P3, red in P5), `red_hud.png`,
  `red5_blast_cmp.png` (the damsel's blast before and after: her blood is red now).

## The shopkeeper (started 2026-12-03)

The original: `oShopkeeper` (an `oEnemy`, hp 20, `hasGun`), made by the room generator
with `style` (the shop's type). His states (`status`): IDLE, WALK, ATTACK, THROW,
PATROL, FOLLOW, STUNNED (98), DEAD (99). The user's choices: buying is **up + button 2**
(as opening a chest), and the shop's messages are **text in the HUD row**.

**The plan, in steps:**
1. **Him as an enemy** (bank 3, after the damsel): his body, his states, stomped,
   whipped, hit by thrown things, crushed, dying (gold nuggets, the murderer flag).
2. **The shotgun:** the blast (the flash, six bullets), and the dropped gun as an item he
   can take back. *2a and 2b built.*
3. **Selling:** prices, FOLLOW, buying, theft, what angers him; murderer and thief
   meeting later shopkeepers at the exits. *Built (the goods the cart has as items:
   bags, rope piles, bomb boxes, the shotgun; the user's choice).*
4. **The messages** in the HUD row (the welcome, prices, "THIEF!").
5. **The dice house and the kissing parlour.** *The parlour built (5a); the dice house next.*

*The remaining Mines and shop work, the room plan and the other areas' ideas: docs/PLAN.md
(a team study, 2026-12-04; its agents' notes in build/team/).*

### Step 1: his body and his states (2026-12-03)

- **His slot:** type `ET_SHOP` = 9. Bank 1's `cave_step` runs his body as a caveman's
  (in view, held, spikes, thrown things, moveTo, gravity, the collisions `BFL`..`BFT`,
  crushed, dead), then `dm_call 36` (`sk_step`, bank 3) for his states, then `cv_after`
  (the friction; while throwing he keeps his throw's sprite).
- **Bank 3's entries** (`src/damsel.asm`'s header): 36 `sk_step`, 39 `sk_anim`, 42
  `sk_init`, 45 `sk_crush` (carry set: not crushed, held and not stunned), 48 `sk_col`
  (the player meets him: a stomp, a hurt), 51 `sk_whip`, 54 `sk_hit` (a thrown thing or
  a flying enemy), 57 `sk_draw`, 60 `sk_bcol` (the bullets' collisions); entry 15
  (`dm_t35`) steps "HELP!" and the bullets.
- **IDLE:** pushed out of a wall, facing the player, PATROL for a murderer or thief
  (`SKCRIME`), else the welcome: with the player in his room's cell (`sk_cellx`,
  `sk_celly`), his name's number `rand(1,32)` into `SKWEL` (the message comes with step
  4; the draw matters now: see FINDINGS "The shopkeeper's first comparisons").
- **PATROL / WALK:** the counter down on the ground, then WALK with `facing = rand(0,1)`;
  WALK turns at walls, pauses (`rand(20,50)`) where the floor ends, at 1.5 a step, and
  pauses at `rand(1,100) == 1`. The player near (alive, within 64, not far below) or
  right under him: ATTACK.
- **ATTACK:** the first time, `SKANG` = 1 and `SH_IMFREE` (bank 2's `im_free`) makes the
  shop's bags, rope piles and bomb boxes free slots (picked up by touch). turnTimer,
  walls, xVel +-3, the gun, jumps at walls and gaps, +-1.5 in the air with the player
  below; the player dead: WALK.
- **STUNNED / DEAD:** the stun's counter; dead: the murderer bit, `rand(1,4)` gold
  nuggets (`th_call SH_TRMAKE`), his cry. The gun's two random numbers are drawn when he
  drops it; the gun itself is step 2b.
- **RAM:** `SKCRIME` $213F (murderer bit 7, thiefLevel bits 0-6; kept across a load;
  `game_new` clears it), `SKANG` $7F80, `SKBUL` $7F81, the bullet box $7F82-$7F89,
  `SKWEL` $7F8A (in `GEXT`, set at a level's start by `xm_build`; they were first put at
  $7FD4-$7FDE, inside `WRP`: FINDINGS "Off-screen, as the original"), `SKTURN` = `EN0F`
  (the start table, free after `en_init`).

### Step 2a: the shotgun's blasts (2026-12-03)

- **Firing** (in ATTACK after xVel +-3; `sk_gunfire`): with the gun, firing at 0, the
  player within 32 of his y + 8, the distance under 96 and the player on the side he
  faces. The flash is a particle (`DZ_BLASTL`/`R` = 5/6, bank 4) at (x, y + 9) or
  (x + 16, y + 9). Six bullets: xVel -+(rand(6,8) + 3), yVel random(1) - random(1) in
  8.8; one made inside a solid is skipped, its numbers drawn all the same. Then yVel -1,
  xVel 0, firing 30, `SN_SHOTGUN` (40, TIA 1).
- **Bullets** (`ET_BULLET` = 36, slots; the slot keeps x - 4): x + xVel, y + yVel. Their
  collisions run from bank 1's `ex_all` (`dm_call 60` while `SKBUL` is set): the damsel
  (hp - 4), then the player (life - 4, knocked, stunned 20, blood), then a solid (a
  puff of smoke). They are `safe`: they never hit enemies.
- A bullet made during the steps is marked `ESTAT` $80 and steps from the next step, as
  the original's instances made in the step phase do (they collide in that step's
  collision phase, after older ones).

### Step 2b: the shotgun as an item (2026-12-03)

- **The type and kind:** slot type `ET_GUN` (37), item kind 13 (`sShotgunRight`, light:
  held at y + 2, carried and thrown as a key is; oItem's flight, bank 1's `hv_step`;
  origin 8, 4). Both logs list guns as `G` (the shops' still ones too: thing code 17).
- **Dropped** (`sk_gun`: stunned, dead or crushed, with the gun): an oShotgun at (x + 8,
  y + 8), yVel `rand(4,6)`, xVel `rand(4,6)`, minus with his xVel below 0, through the
  shell's `im_make` (new entry `SH_IMMAKE`). `SKBUL` now means bullets or a gun lie about.
- **Taken back** (`skc_gun`, in the bullets' pass): attacking, hp left, no gun, his box
  (16 x 16) meeting the gun's: the gun goes (let go if held), `hasGun`.
- **A blast throws it** (`ex_guns`, bank 1: the gun has no level entry, so `ex_items`
  doesn't see it).
- **Brought forward from step 3:** a bomb in his shop within 96 of him angers him
  (`sk_bomb`; FINDINGS "The shotgun as an item").
- **Also built on the way:** enemies' burning after a blast (cavemen's and his bodies:
  `en_burn`, bank 4), a dead enemy's hp stopping at -128, `im_make` clearing carry when
  it makes a slot, the arrow traps' builder moved to bank 4.

### Step 3: selling, theft and crime (2026-12-03)

- **Goods:** the shop's bags, rope piles, bomb boxes and shotguns can be picked up (duck +
  button 1). Picked up while the shop deals they are for sale (`EFACE` bit 7): he follows
  a player holding one in his room (FOLLOW), and touch doesn't take them.
- **Buying** (the user's mapping: up + button 2 holding goods for sale is the pay key;
  a free item is still thrown): cost base + 10% a level past 2; short of money, the goods
  drop; else paid: a bag 3 bombs, a box 12, a pile 3 ropes, the shotgun kept.
- **FOLLOW** (`sk_follow`, bank 3): turned at walls, faces the player (turnTimer 10),
  speed `dist / 16 * 1.5` (at most 3; 0 under 12 or with the player above); the player
  no longer holding goods for sale: IDLE.
- **Theft and anger:** goods carried or thrown out of the shop's room, or a shop wall
  blasted: he attacks, thiefLevel + 2 (+ 3); his first attack frees every good.
- **Crime across levels:** a murderer or thief meets a patrolling shopkeeper at the exit,
  finds the shop's goods free, and the shopkeeper in the shop patrols; the thief level
  drops by one at each exit.
- **Banks:** selling, theft and the anger in bank 4 (`sk_pay`, `sk_anger`, `sk_theft`,
  `sk_goods`, `sk_exitman`, `sk_sqrt`: entries 66-78); bank 3 has FOLLOW (7,020 of
  7,168 bytes). Details and the test hooks: FINDINGS "Selling, theft and crime".

### Step 4: messages in the HUD row (2026-12-03)

- While the original's `messageTimer` runs, the HUD row shows its two lines as white and
  yellow 320A text, in the title's small font. Details: FINDINGS "The messages in the HUD
  row".
- **Messages:** the welcome on entering a shop, the price and the pay key, "YOU GOT ...",
  too poor, the shopkeeper's anger (thief, vandal, terrorist, crimes), and the level
  feelings (dark, snakes).
- **Code:** composer and texts in bank 4 (`msg_show`, `msg_anger`, `lv_feel`); the DLL's
  two message zones, the HUD's DLI and its way back in the fixed bank.
- A hang at `FINE` = 15 (the DLI's way-back token was a CHARBASE value) is fixed: see
  FINDINGS.
- The messages match the original in the whole regression (checkpoint `build/KEEP_msg`).

### Checks (2026-12-03)

- Seed 17 level 2 (a Bomb shop; he stands at its left end under a one-tile ceiling, with
  a wall to his left, so he can't be stomped there):
  - `--start 256,120 --script "40:-;30:l;30:r"` (idle): everything matches.
  - `--start 236,120 --script "20:-;2:l;6:a;170:-"` (whipped, he fires, the player dies,
    he patrols): everything matches on all 197 steps with the twin's view on
    (now the twin's default), after the three fixes in FINDINGS "The shopkeeper's first
    comparisons".
- The full regression is unchanged (`fullreg_shop2.txt`); checkpoint `build/KEEP_shop1`.
- Seed 17 level 2, `--start 240,120 --script "20:-;5:d;1:da;180:-"` (a bomb dropped
  beside him: he's angered, shoots the player, the blast kills him, the gun drops and is
  thrown): everything matches but his bouncing body (a pixel, steps 182-186) and a jar
  at the region's foot (the edge timing, the last step).
- `fullreg.sh`'s shop runs (seed 17 level 2: idle, whipped, bombed, bought with
  `SPL_MONEY=5000`, too poor with 2,000, stolen) and crime runs (`SPL_CRIME=2`: the
  level's start, the exit's shopkeeper attacking) match, but for a pixel in the exit
  shopkeeper's jump (5 steps) and the bombed run's two.
- **Not yet:** him taking the gun back and the player carrying it, compared; the stomp,
  a thrown rock and the crush compared; the player's wallHurt;
  the throw dropping his held item with speed; carrying him stunned; a murderer or thief making the items free at a level's start; step 2b
  onwards.

### Step 5a: the kissing parlour (2026-12-04)

The original's "Kissing" shop (`scrRoomGen`'s shopType 7, sign `sSignKissing`): a damsel
for sale (`forSale`, status SLAVE, `cost = getKissValue() * 3`) beside the shopkeeper.
- **The prices:** a kiss is `getKissValue()` = 10000 + 5000 * (level - 2), which is
  5,000 * level; she costs three kisses. BCD from `GLV` (`kz_kval`, `kz_dval`, bank 4).
- **The welcome:** "WELCOME TO <name>'S KISSING PARLOR!" / "$<kiss> A KISS. PRESS UP +
  BUTTON 2." (`msg_show` swaps `M_WELCOME` for `M_KISSWEL` when the sign is the
  parlour's).
- **The kiss** (oPlayer1 lines 1695-1729; the user's pay key, up + button 2, with nothing
  held): not dead or stunned, no crime, in the shopkeeper's room, a parlour, the damsel for
  sale within 16 (`distance_to_object`: the gap between the player's box and her
  `sDamselLeft` box). Money enough: money - the price, a life, her status KISS (6) and
  sprite `sDamselKissL` (image_index kept), "NOW AIN'T SHE SWEET!". Else "YOU NEED $<kiss>!"
  / "GET OUTTA HERE, DEADBEAT!". Up + button 2 elsewhere still throws a rope.
- **Her kiss** (oDamsel): at image_index 7 a heart (oHeart: x - 8, or x + 8 facing right,
  y - 8; up a pixel a step, its two frames in turn, gone after 30) and `sndKiss`; at the
  animation's end SLAVE again. The heart is a particle (`DZ_HEART` 7, bank 4).
- **Buying her** (holding her, the pay key): her price paid: "YOU MUST BE IN LOVE!"
  (`scrStealItem`, the message 80 steps), no longer for sale, still held. Too poor: let go,
  and the parlour's "YOU NEED $<hers>!" / "GET OUTTA HERE, DEADBEAT!" over the shop's.
  While she's held for sale he shows "I'LL LET YOU HAVE HER FOR $<hers>!" / "PRESS UP +
  BUTTON 2 TO PURCHASE." and follows the player, as for goods.
- **Theft and anger:** carried out of the shop's room: "YOU MUST BE IN LOVE!", then
  "COME BACK HERE, THIEF!" and his attack (oPlayer1 line 816); out of the room on her own
  (thrown): the anger (oItem line 75). Whipped or hit by a thrown thing while for sale, or
  her hp 0 or less: "HEY, ONLY I CAN DO THAT!" (`scrShopkeeperAnger(3)`: the cart's why
  4). A crime, an anger or no shopkeeper: no longer for sale (oItem line 63, in view).
- **For sale** is `ECFL` bit 5 (`DF_SALE`), set by `dm_init` when she starts as SLAVE (the
  shell's `im_dmshop`). One test for "something for sale held" (`kz_hsale`, bank 4,
  entry 96) serves bank 3's three sites and the theft.
- **Art:** her kiss's six distinct frames each facing are 26 columns
  of MARIA's RAM block `$40` (columns $BC-$D5), above the level's characters, copied from
  bank 2 (`KZART`) at a parlour level's start (`shop_art`, from `kz_art`). She stands on a tile, so they
  never straddle two zones; nothing that can may be there (the heart was, till 2026-12-23: FINDINGS
  "The dice's scraps"). The heart is in window block `$80`. The level's
  characters may now take 83 of the set (the most seen in 100 levels is 60).
- **Sound:** `sndKiss` converted as the tenth POKEY effect (`SN_KISS` 10, 9 frames, 19
  bytes, bank 2; the other effects unchanged).
- **Also:** the damsel's `dm_struck` now treats any thing's `safe` (ESTAT bit 0) as the
  original does, not only a bomb's; test carts start with `GLV` at their level
  (`playercmp` passes `--genlevel`), so prices past level 1 are right in tests.
- **Code:** bank 4 `kz_*` (entries 87 `kz_near`, 90 `kz_look`, 93 `kz_step`, 96
  `kz_hsale`), `sk_pay`/`sk_theft`/`sk_goods`/`msg_show` extended; bank 3 hooks (her
  look, step, animation's end, whip, struck, init); bank 2's key mapping (`imk_kz`); bank
  1's `hv_go` (her for sale: `sk_goods`).
- **Sizes:** fixed bank unchanged ($FF38); bank 1 16,174 (+14); bank 2 16,292 (+34: 92
  free); bank 3 7,119 (+56: 49 free); bank 4 12,811 (+1,655, 448 of it the art).
- **Checked** (seed 12 level 2: the parlour, the shopkeeper at 368,112, the damsel at
  424,120; `build/harness/kissfind.py` finds parlours by seed): the kiss, too poor for a
  kiss, buying her, too poor to buy her, whipping her and carrying her out all match the
  original on every step (`fullreg.sh`'s kiss1, kisspoor, dmbuy, dmbuypoor, dmwhipsk,
  dmsteal2). In dmsteal2 his shots then break a jar in the original and not in the cart
  (the bullets' jar and skull events: not yet built, step 2a's gap). The heart checked on
  snapshots (`build/dz/kisssnap_32_47.png`).
- **Not yet:** the sparkle over things for sale (`sSmallCollect`, goods and her), the
  bullets breaking jars and skulls, kisses counted (`kissesBought`: no stats yet).

## Off-screen: oLevel's deactivation and the screen shake (2026-12-03)

oLevel's step (after the player's): the shake, then everything outside the view +-96
deactivated and everything inside it activated. The cart's `lv_step` (bank 4, entry 54,
called first in `en_step`) does the same:
- **The shake:** while `SHAKE` > 0 (an explosion sets 5), OVY and the screen's camera move
  3 a step, alternating by `SHTOG` (+3 at the room's top), and the original view's follow
  uses border 0 within 96 of the room's top or foot. The picture scrolls as for looking
  up or down (no jolt: FINDINGS "The screen shake: what the original does").
- **Slots:** active if their box (the sprite's bounding box: `ETAX`, `ETAY`, `ETAR`,
  `ETAB`) meets VX-96 .. VX+416 by OVY-96 .. OVY+336. Skulls, jars and the damsel take
  the level's first step wherever they are.
- **The map:** cells outside the region read empty in the things' neighbourhood (`NB`,
  `nb_edge`), as the original's deactivated solids, webs, spikes and ladders; the region's
  cells `ACLO`..`ARHI`, every cell on the first step.
- **Arrow traps:** a trigger box outside the region can't be met; a box met whose trap is
  outside goes without an arrow (`TTF` bits 4 and 3).
- **Still things at the foot:** when OVY changes, the row above the region's foot is
  checked for loose things (a floor outside the region: it falls a pixel).
- **Known difference:** the edge's timing. The original's level objects step with the
  previous step's activity and floors, the things made in play with this step's; the
  cart uses this step's for all (FINDINGS "Off-screen, as the original").
- **RAM:** `SHAKE`, `SHVB`, `OVB`, `OVD`, `OVS` $7F8B-$7F8F; `SHTOG` $5FFF (above the RAM
  tables, kept from level to level); `ACLO`..`ARHI` $7FFB-$7FFE, `NBT0` $7FFF, `LVOY`
  $7FF0, `LVX` $7FF1.
- **Cost** (real step time, DMA on, `steps.txt`, against `KEEP_shop1` on the same runs):
  median spare default run 11,524 -> 12,442, snakes 14,975 -> 15,224, a blast -17,661 ->
  -16,613; looking down (the view moving every step) 245 cycles a step faster on
  average, with a rare spike of about 8,000 when the foot's re-check runs. The first
  try cost 2,500-4,300 a step (four 16-bit tests a slot, the traps and the cell range
  every step); the activation now decides on the high byte of x - (VX - 96) and
  y - (OVY - 96) and reads the box tables only at the edges, and the cell range, the
  traps and the neighbourhood's reset run only when the view moved (`LVX`, `LVOY`).
- **Sizes:** fixed bank $FE68 (280 bytes free: `en_activate` and its tables moved to
  bank 4), bank 4 8,079, bank 1 16,369 (15 free). `--prof` builds no longer fit bank 1
  (16,453 with the marks, since the shopkeeper's hooks): `SPL_PROFBANKED=1` doesn't help
  there; time with `steps.txt` instead.

## The sound queue deepened: seven frames (2026-12-03)

The user asked whether the game's speed affects the music, then: "okay, fix it."
- **Why:** the music is queued at each step's end and played by the HUD's DLI one frame a
  frame, so it keeps time while a step is late, as long as the queue lasts. At four
  frames, a blast's steps (6-9 frames) ran it dry and the notes held.
- **Now:** `snd_fill` tops the rings up to seven frames of eight (`CMP #7`). An effect's
  latency is unchanged: a new effect is written into the frames already queued, from the
  next the DLI plays.
- **Measured** (`SNDHOLD=1` in `tools/playerlog.lua`: frames in play where the DLI took
  no queued frame, as runs of length@step, into `sndhold.txt`; the level's start, when
  the DLI isn't running yet, always shows one run of 65-68):
  - cvbomb: 2 held frames -> 0;
  - webbomb (back-to-back 8-9 frame blast steps): 39 held frames in runs of 2-6 -> 13
    in runs of 1-3;
  - the default run and the snakes: none either way.
- **Cost:** the same music ticks, in bigger lumps after a long step: medians unchanged
  (webbomb -25,132 -> -25,159, cvbomb -16,613 -> -16,658), the worst blast step about
  2.6% longer.
- **Checked:** the title song on the cart is the model's on all 1,179 frames and its
  drums all 60 on their frames (`sndcmp.py --song 1`, `drumcheck.py`); the four timing
  runs match the original every step.

## Room work: docs/PLAN.md's O1-O15 (started 2026-12-04)

Each step: build, every build kind assembles (game, --fixed, --verify, --measure, the
scroll test), the full regression (`fullreg.sh`) compared line for line with the last
one, no rules warnings, a `KEEP_` checkpoint. Patch scripts in build/harness (patch_o*.py).

| Step | What | Bank: freed |
|---|---|---|
| O1 | dead code: `input` (the scroll test's stick), col_left/col_right's heads, kbn_abs40 | fixed: 148 |
| O2 | `abs_xv` (6 sites) and `pl_bx` (3 sites, X = PSPR kept) shared | fixed: 106 |
| O3 | ex_things/ex_tnext were wb_first/wb_next; ex_one's box is ex_one_box | 1: 87 |
| O4 | CVPW, CVPG, EXPG, ARPW, ARPG, JSPG one value each: equates (`const` in stbuild asserts it), loaded as immediates; CXT halved (symmetric about 0, read at abs(ECXS)) | 1: 180 |
| O5 | iml_f's place code is im_tplace; the shell's clear loops through sc_pages | 2: 65 |
| O6 | the damsel's and shopkeeper's PW/PG by (sprite, facing) (DMSPW/DMSPG, SKSPW/SKSPG; stbuild asserts every frame of a sprite and facing shares them); one sk_pblood | 3: 275 |
| O7 | CPU time (opt-cycles 2-4): im_load's kind by table (IGOK, IGO gone); im_bags' cheap pre-pass; the push block candidates kept while the view and the blocks are unchanged (VBV = ENVG + 1 when built; lvs_nb sets VBV = ENVG, never ENVG + 1, the skeptic's fix for ENVG = $FF; en_nearv tests with A only, so X is kept as before) | fixed -12, 2 -56, 4 -1 |
| O8 | a test cart's preloaded level in bank 5 (image $8000-$9BFF, play state $9C00-$BFFF: the whole bank; PREB, PSTSRC); bank 3's code from $8000 (dm_call's header there) | banks 0 and 3 low: 16,384 + 9,216, in every cart |
| O9 | bank 4's shop, parlour and message block moved to bank 3 after the shopkeeper; its entries 66-96 keep their numbers in bank 3's header, plus 99 kz_art and 102 sk_exitman; banks 1 and 2 call them through dm_call, bank 3 directly (14 sites), bank 4 through dm_call; the messages, the parlour's art and a copy of MGRL/MGRH are bank 3's tables | 4: 3,908 (bank 3 +3,976) |
| O10 | the test-only code tagged: `;@VERIFY` (bg_verify, its call) only in --verify builds, `;@MEASURE` (hud_dbg, hex2, the 128-frame minimum, the HUD's switch) only in --measure builds, as `;@PROF` | fixed: 244 |
| O11 | the common bank: src/bank0.asm, bank 0 from $8000, through the fixed bank's b0_call (17 bytes; A an entry's offset; X, Y and carry kept; CURBANK set): pl_still (+ vneg_set), pbm_go, prp_go, hud, gn_init (game_new's body), camera_snap, snd_quiet, blk_init, obj_hide, tr_bank. Bank 4: en_dist90 (66) and en_init's body (69; the fixed bank keeps JSR AREA_EINIT after it). Bank 1: en_chance | fixed: 1,446 (bank 0 +1,014, bank 4 +478, bank 1 +44, bank 2 +12) |
| O13 | bank 2's data to bank 6: the RAM tables' constants packed (922 bytes, TAB6, staged to the CPU's $6000 and unpacked to TABDST), the RAM sprite image raw ($B000, bank_copy to MARIA's $6000), the title's list page ($AF00); a test cart's level block (2,560 raw) at bank 0's top ($B600); pk_runs and the level block gone from bank 2 | 2: 4,380 (bank 6 -5,376) |
| O14 | CPU time (opt-cycles 1 and 5): hv_step's things at rest skip their step (ESTAT bit 6, EANL = ENVG, speeds 0, not for sale, not held; x, y kept in $7F98-$7F9B); dz_rand eight shifts at once by two 256-byte tables (DZRTL/DZRTH; proved for all 65,536 states by the team's lfsr_check.py) | bank 1 +157, bank 4 +511 |
| O12 | bank 1 to bank 4 (entries 72-84): the explosion's terrain part (ex_solids .. ex_pblocks, ex_anger, tt_gone; ar_new and ex_meet copied), en_einit + wb_init (the w4_ web helpers copy bank 1's wb_), pl_burnf, bomb_blow, ex_player (+ exl_abs, ex_one_box copied) behind a stub that looks for an active explosion first; bank 1's MGRL/MGRH dropped (nothing there reads them now); bank 4 gets the arrow's frame-0 header (ARGLO, ARPW0, ARPG0). Also N1: CLD first in the NMI | 1: 2,304 (bank 4 +2,543; fixed +1) |

- **Room after O6:** fixed bank to $FE3A (325 free below $FF80), bank 1 15,907 (477
  free), bank 2 16,227 (157), bank 3 6,844 (324 from $A400), bank 4 12,811 (3,573).
- **Room after O9:** fixed bank to $FE46 (313 free), bank 1 15,907 (477), bank 2 16,283
  (101), bank 3 10,820 from $8000 (5,564), bank 4 8,904 (7,480); bank 0 empty (16,384)
  in every cart; bank 5: the generator in the game cart (1,398 free), the test level in
  test carts (full).
- **Room after O13:** fixed bank to $F7AC (2,003 free below $FF80), bank 0 1,014 code
  (+ a test cart's level block at $B600: 13,302 free below it), bank 1 15,951 (433), bank
  2 11,915 (4,469), bank 3 10,820 (5,564), bank 4 9,382 (7,002), bank 5 14,986 in the game
  cart (1,398), bank 6 to $9C75 + data from $AB00 (3,722 free).
- **Room after O12:** fixed bank to $F7AD (2,002 free), bank 0 1,014, bank 1 13,647
  (2,737), bank 2 11,915 (4,469), bank 3 10,820 (5,564), bank 4 11,925 (4,459), bank 6
  3,722.
- **Room after O14 (the room work's end):** fixed bank to $F7AD (2,002 free below
  $FF80), bank 0 1,014 (13,302 free below the test level block), bank 1 13,804 (2,580),
  bank 2 11,915 (4,469), bank 3 10,820 (5,564), bank 4 12,436 (3,948), bank 5 14,986 (1,398
  in the game cart), bank 6 3,722 free. About 37K of code room in all, against about 4K
  before.
- **O15, the headroom after O1-O14** (build/harness/headroom.py's measure over the
  baseline's 91 regression runs, build/team/opt-cycles/headroom_cur.txt before): late
  steps 7,241 of 21,995 (32.9%) -> 6,648 (30.2%); the median spare 8,025 -> 10,372
  cycles. Most gain where the team measured it (crime1 97 late -> 2, b_spwalk 234 -> 26,
  shopsteal 102 -> 75); the giant spider's runs, whose medians sit near 0, have more late
  steps (gsp1 70 -> 107, gspwhip 65 -> 95) with their medians a little better. The --prof
  builds assemble again (O10/O11 made the room).
- **O12's copies stay in step:** build/harness/samenames.py compares every name defined in
  two banks' own assemblies (equates by value, tables by bytes): banks 1 and 4 share 138
  names, all the same. Run it after any change to a copied routine or table (ex_meet,
  ar_new, the w4_ helpers, exl_abs, ex_one_box).
- **Why O13 came before O12:** after O11 the seed-38 test carts (the giant spider runs)
  no longer built: bank 2 held the RAM tables packed together with the preloaded level's
  block, so its size depended on the level (seed 38's packed 92 bytes bigger than
  79191's) and O7 + O11's 68 bytes took the margin. O13 takes the level out of bank 2.
- **O11's review** (three reviewers, no problems): bank 0's and bank 3's names now go to
  the symbol file (b0., b3.); the build asserts that a game build's bank 0 is the common
  bank's; an older hazard noted: the NMI has no CLD while tr_bank and the treasure code
  run SED blocks with DLIs on (see FINDINGS).
- **O7's one regression line:** the rope run compares 121 steps (its whole script)
  instead of 120: the faster step logs the last one inside the run's frames. Every
  compared step matches.
- **The loop test after O7 and O9:** the same level 2 in both chips' RAM; the scratch
  bytes caught mid-step at the dump (CURBANK, A2V, the item passes' temporaries, the
  drums' accumulator) differ because the step is quicker. The new game after the death
  starts at a different frame (O7 777, O9 769, the parlour's 770): its seed is POKEY's
  free-running RANDOM read at the press, so a different cycle gives a different level 1.
  O8 (no running code changed) gave O7's frames exactly.
- **Checked:** fullreg identical after O1, after O2-O4 and after O5-O6; gate.lua (1,800
  frames from the title) with no rules warnings; looptest.lua on --genseed 0x12345678
  carts from the last commit and from O6: the same frames (exit, level 2 built 198
  frames after up, a new game), and both chips' RAM in level 2 identical but for DRPL
  (the drums' pointer: bank 2's data 65 bytes lower).
- **A baseline builder:** build/o1/wt is a git worktree of commit 5112cda with
  build/gmk copied in (the dump isn't in git); `ST_TOOLKIT=<toolkit>/tools python -I
  tools/stbuild.py ...` there rebuilds the committed cart byte for byte (sha256
  aee1e5ffce5f19af), for before-and-after runs of the layout steps.
- **Deferred:** opt-bank2-P7 (the cave song's order lists hold its 24 entries twice,
  72 bytes): the lists come from pokeymusic.py, so the trim belongs in the converter.
- **Found on the way:** in Git Bash `ln -s` copies a folder instead of linking it (no
  symlink permission): never use it to share build/ with a worktree.

### Room work before G5 (2026-12-22): R1-R4

Patches: build/harness/patch_r1.py, patch_r2.py, patch_r3.py, patch_r3b.py.

| Step | What | Bank: freed |
|---|---|---|
| R1 | the area's RAM sprite block packed in bank 6 (lz: 4,096 -> 1,932 bytes): `sh_unpk` (src/shell.asm) copies the packed pages to the CPU's $6000 and unpacks them to $6800, then 16 pages go to MARIA's $6000. The level's own RAM, made again after every load. Bank 6's data lies against its top with no page rounding (SPR6, TTL6, TAB6, IK6) | 6: 2,253 |
| R2 | dz_rand's tables 512 -> 96 bytes: the low one repeats every 32; the high one is the byte itself EOR one of 64. 25 cycles more a number, four numbers a particle made | 4: 402 |
| R3 | the shop's art (KZART, DCART) and its copy at a level's start to bank 2 (`shop_art`, SH_SPARK: with the sparkle's) | 3: 971 (2: -939) |
| R4 | the level-complete room's icons packed in bank 6 (1,640 -> 1,286), unpacked to $6800 (IKART) when the room opens (`sh_icons`, SH_ICONS $4B); a test cart's level block no longer at bank 0's $B600: packed in bank 5, with the characters | 0: 1,635, and the test carts' 2,560 (6: -1,286) |
| - | wb_cell (nothing called it) | 1: 21 |

- **Room after it** (free, every kind of cart): fixed 550, bank 0 5,826, bank 1 806, bank 2
  1,457, bank 3 1,404, bank 4 807, bank 6 987 (from $AAF1): 11,837 bytes. Before: 8,809 in the
  game cart, 2,560 of it not usable in a test cart, with bank 3 at 433, bank 6 at 20.
- **A level loads 6 or 7 frames later** (a tenth of a second: the sprite block unpacked each time).
- **Checked:** MARIA's RAM after a load byte for byte as before; the level-complete room's 101
  pictures and the dice house's the same; the full regression (build/harness/fullreg_r4.txt).

### Room work before the high scores and saving (2026-12-23): R5, R6

Patches: build/harness/patch_r5.py, patch_r6.py.

| Step | What | Bank: freed |
|---|---|---|
| R5 | **a denser lz** (tools/pack.py): a repeat from 1-255 bytes back takes two bytes instead of three. The sprite block 1,908 -> 1,718, the RAM tables' constants 898 -> 832; its unpacker is longer | 6: about 370 before the ghost |
| R5 | **the ghost's 19 frames** (1,368 bytes) out of bank 0: packed in bank 6 (GH6, two blocks), unpacked by `sh_ghost` (src/shell.asm) at every level's start to the CPU's $65B8-$69EF (15) and $7200-$731F (4). `gh_draw` streams them from there as before (GHFL, GHFH) | 0: 1,368 |
| R5 | **the level-complete room's tables** (IKW .. IKOH, TNLSI, TNDLLI, TNFLO, TNFHI, TNHB: 971 bytes) packed in bank 5 (RM5, 665 bytes at the generator's bank's top; in a test cart after its level block), unpacked by `sh_icons` after the icons, from RMTAB to $7233. `tn_run` unpacks first now | 0: 971 |
| R6 | **bank 1's repeated code** as 20 subroutines (sb_*, at src/mines.asm's end): 102 places. Each leaves A, X, Y and the flags as the run did. Left in place for their time: the cell loops' repeats and the two busiest calls (the trap boxes' loop, `exe_bx`), up to 22 of 32 calls a step (build/harness/subcount.lua) | 1: 673 |

- **The RAM:** $65B6-$69FF and $7200-$733F are the only large stretches there with no owner, and nothing touches them in play (build/harness/ramuse.lua,
  twelve scenes; gapw.lua, three game loops). The generator's clear runs over them, so the ghost's frames are unpacked after it, through the lists' RAM at $2200
  (DMA off, zeroed again). **They are taken now:** 16 bytes at $69F0 and 32 at $7320 were all that was left of them; the 16 ropes have those.
- **Room after it** (free): fixed 163, bank 0 2,835, bank 1 743, bank 2 318, bank 3 1,036, bank 4 356, bank 5 280, bank 6 391.
- **Still there if it is needed** (build/harness/peep.py's estimates, not built): repeats in bank 4 about 430, bank 5 440, bank 3 350, bank 0 190.
- **Checked:** the ghost's frames in RAM as the last cart's in ROM; MARIA's RAM on level 2 and the room's pictures the same on three seeds; ten kinds of cart;
  the loop test on three seeds with no warnings; the stack's deepest $01E2. The full regression (fullreg_r6b.txt): 398 results, all as G6-3's (one compares a step fewer), no rules warnings. Late steps 29,707 -> 29,909 of 55,294 over the same 387 runs.

### Room and time after saving (2026-12-23): R7, R8

Patches: build/harness/patch_r7.py, peep2.py, tails.py, patch_r8.py.

| Step | What |
|---|---|
| R7 | repeated code in banks 0, 2, 3, 4, 5 and the fixed bank as subroutines (s0_, s2_, s3_, s4_, sg_, sf_*), as R6 did for bank 1; then what costs no time: a JMP that can be a branch (177), a SEC or CLC the branch above makes needless (71), JSR + RTS as JMP (27) |
| R8 | **the banked calls** (`area2`, `th_call`, `dm_call`, `b0_call`: about 15 a step) no longer write their jump's high byte: `sh_boot` sets A2V's ($80) for good, and the dark levels' `dk_call` has its own (A2W, $4E72, $9C). The busiest of R6's and R7's subroutines put back in line |
| | the ropes' drawing (above) |

- **Room now** (free): fixed 297, bank 0 1,047 (with the clearing), bank 1 791, bank 2 560, bank 3 1,150, bank 4 497, bank 5 681, bank 6 395.
- **Checked:** the generator on 150 seeds (levels 1-4, dark ones too); ten kinds of cart; the loop test on three seeds, no warnings. The full regression (fullreg_r8.txt, the next baseline): 398 results as before (one run a step shorter) and 3 new ones (rope16, rope_walk, rope_dark); late steps 30,013 -> 30,080 of 55,294.

### A1: the enemy block's art by level (2026-12-22)

The boulder (32 columns) and the skeleton (36) left window $80 for MARIA's RAM block $60. Patch:
build/harness/patch_a1.py.

- **Where:** no art moved. The two go in as one run of 68 columns, over art the level doesn't use:

  | The level has | Base column (LVART $7ED5) | Over |
  |---|---|---|
  | no giant spider | 80 (LVA_GS) | the giant spider's 112 |
  | a giant spider | 12 (LVA_CV) | the caveman's 68 |

  The boulder is at base + 0, the skeleton at base + 32 (tools/area.py `LV_AT`). The boulder's hole
  (8 columns) stays in window $80: the Kali head uses it too.
- **At a level's start** `lv_art` (src/items.asm, bank 2, first in `shop_art`) scans the level's
  things, sets LVART, and unpacks what is needed (489 and 430 bytes packed) to $6FC0, then copies
  it to MARIA's RAM through $E000. A level with neither a tiki head nor fake bones copies nothing.
- **When drawn:** `bl_two` (src/boulder.asm), src/mines.asm and src/skeleton.asm add LVART to the column.
- **The cap:** a giant spider, a caveman and a tiki head or fake bones in one level don't fit. That
  level is made again from the random numbers as they then are (the user's decision,
  2026-12-04): `gen_cap` in src/gen.asm, `over_cap` in tools/levelgen.py. 6 of 399 generated levels
  (1.5%). Such a level loads about a second and a half later.
- **Two more caps, made again the same way** (the user's decision, 2026-12-23): more than 16 push
  blocks (6 of about 2,900 levels) or 48 treasures (none seen; 45 the most). `gen_cap` counts the
  push blocks in the grid's six pages. A level whose list of solids fills with 800 standing ones
  (2 of 2,536) can't be finished: `gen_over` leaves it at once and starts again from the number
  after the one the attempt began with (levelgen.py: `Full`, `count_solids`).
- **Free after it:** window $80 80 columns (was 12), block $60 10. Code: fixed 550, bank 0 5,804,
  bank 1 802, **bank 2 354** (was 1,457), bank 3 1,404, bank 4 807, bank 6 987.
- **Checked:** the generator on 72 ordinary seeds (24 of them with dark levels allowed) and the six
  made again, all the same as the original's code; the level builder on one made again; 372
  pictures of the boulder, the skeleton and Kali against the build before (FINDINGS.md); level 1
  to 2 and a new game, one of them from a level made again; the full
  regression identical on its 1,566 lines (build/harness/fullreg_a1.txt).

### A2: the ghost streamed (2026-12-22)

The ghost's 114 columns left window $80. Patch: build/harness/patch_gs1.py.

- **Its art** is in bank 0 (GHD0-GHD18, tools/area.py `gh_data`): 19 different frames, 72 bytes each
  (3 columns of 24 lines), 1,368 bytes, not packed.
- **Two slots of 6 columns** in MARIA's block $60 (GHC0; the ghost's 16 lines and 8 lines). `gh_draw`
  (src/ghost.asm) copies a new frame into the slot the last one didn't use, since MARIA still shows
  the last list while the new one is built. GHCUR ($7ED8): the frame, bit 7 the slot; $7F when the
  ghost is made.
- **Room for the slots:** ten columns were free; the hanging bat's still frame (2) went to window $80.
  The snake's can't: a jar's snake and spider share one page constant (the build refuses it).
- **Cost:** about 900 cycles for a new frame, every second step: 200 a step on average. Late
  steps over the regression: 16,342 of 26,907 (16,344 before); g3_ghost was late on every
  step already, w2_ghost on 12 (FINDINGS.md).
- **Free after it:** window $80 **192 columns** (was 80), block $60 none, fixed $E0 17, window $A0 8.
  Bank 0 4,343 bytes (was 5,804); the rest as after A1.
- **Checked:** the 29 frames' bytes the same as the old art's; three ghost scenes (killed at once,
  running, a dark level), every step's picture and log; 12 scenes of the things whose columns
  moved; every kind of cart builds; level 1 to 2 and a new game; the full
  regression identical on its 1,566 lines (build/harness/fullreg_gs1.txt).

## Saving: the High Score Cart and the SaveKey (planned 2026-12-03, the records built 2026-12-23)

**Built** (src/save.asm, bank 0; its device routines are Triangulum's; build/harness/make_save.py writes it from them):

- **The save** is 25 bytes, one HSC table, the same on both devices: the 16 record bytes as they are in RAM
  ($5FC9-$5FD8: money, kills, saves, plays, deaths, wins and, since 2026-12-24, the tunnel man's three), 8 bytes kept as read (zeros now: room for the best time
  and the mini-games, so this cart won't wipe what a later one adds), and a checksum (the bytes and the version, 1, sum to 0).
  A save made before the tunnel man still reads: his bytes were zeros there, and 0 is "never met".
- **The HSC:** its table under ID $53,$50, difficulty 0, laid out as 7800basic does. The HSC's own list shows it as nonsense.
  **The SaveKey or AtariVox:** one 32-byte record (ID, part 0, the 25 bytes, 4 zeros) in $6000-$7FDF.
- **Which one:** the HSC while it has our table or a free slot, else the SaveKey. Reading takes the HSC's if its sum is right, else
  the SaveKey's. So records on a SaveKey move to an HSC at the first save with one plugged in.
- **When:** read at the boot, before the title (entry 162). The records are saved at the death, as the original does (since 2026-12-31: "Saving at the
  death", below); all of it, the stats too, when a press leaves GAME OVER for the high scores (entry 165), with DMA off.
- **A record is never lowered by what is read** (`sv_merge`): the higher of the two, each record on its own. A save reads the device again
  first, so one missed at the boot or plugged in later keeps its records. (NEW may then show beside a score that the device's own record beats.)
- **Only the real game saves.** Its header says so (byte 58 $03, port 2's type 10). Test carts (a preloaded level, `--genseed`) never touch a device.
- **The extended stats too, since 2026-12-24** ("The extended stats", below): four more parts of the same form (1-4: 24 bytes, 12 counters each, and a
  checksum). The HSC takes five of its 69 slots (the part as the difficulty), the SaveKey five of its 255 records. With too few slots free in the HSC the
  parts left over go to the SaveKey. A save from before them reads as it did, the stats 0.
- **Not saved yet:** the best time (no win yet), the mini-games.
- **Clearing them** (2026-12-23; the original has a button to stand on in the high scores' room): RESET on the score screen shows the
  original's THIS WILL CLEAR EVERYTHING! in place of its hint, RESET again clears every record (`sv_clr`), with the thump; either button
  leaves without clearing. Our table in the HSC and our record in the SaveKey are both written as zeros, each only if it is there, the 11
  kept bytes too. (A later cart must take 0 there as "never saved": the original's tunnel1 = 0 means the shortcut is paid.) 147 bytes of bank 0.
- **Cost:** 938 bytes of bank 0 (1,061 free then), 5 of bank 2. The screen is dark 21-38 ms at a save in MAME.

The design notes it was built from:

- **The ID:** $53,$50 ("SP"), the user's choice. The user checked AtariAge's "High Score
  Cart values" list (2026-12-03). The list may move to a github.io page if its keeper,
  pacmanplus, agrees, so look for it there as well as in the thread. Bit 7 of the first
  byte is the HSC's "score x 10" flag; $53 has it clear.
- **What the original keeps** (scrUpdateHighscores, scrWriteStats): its best money, its
  best time (only when no shortcut was used), its kills and damsels saved; the tunnel
  man's progress (`tunnel1`, `tunnel2`), and the three mini-game records. It also keeps
  extended stats (crates, chests, idols, damsels, kisses, ...). The cart has no tunnel
  man or mini-games yet.
- **Already in place:** port 2 is free (the two-button setup writes CTLSWB $04, port 1
  only), so a SaveKey or AtariVox can sit there. Nothing uses $1000-$17FF, the HSC's RAM.
- **Both devices store the same data** (the user, 2026-12-03). The HSC's format differs,
  but it holds the same structure: the same save can go to either.
- **To reuse:** Triangulum's `src/save.asm`. Triangulum has no high score list: its HSC
  slot holds its save, laid out as 7800basic's `includes/hiscore.asm` lays out a table.
  Its SaveKey records go in the SaveKey's 7800basic area at $6000-$7FDF (32-byte
  records: the ID, the difficulty, 29 bytes).
  Notes: Triangulum FINDINGS "Step 6a: the save", "The save packed into one high score
  table, for the HSC too".
- **Was open, now decided by the build (as data):** whether to use the HSC's own name-entry screen for the money (through its ROM
  at $3FF7/$3FFA/$3FFD). That needs its DLL fragment copied into console RAM, our NMI
  kept out of its way, and fixed-bank callbacks (the `7800-game-shell` skill). The other
  choice is to keep the scores as data in its RAM, as Triangulum keeps its save.
- **What to save** (the user, 2026-12-03): everything the original keeps, and maybe
  more, if the game spans several carts. The Mines alone fill this one; AREAS.md projects
  far more code than a cart holds.
- **A game on several carts (an idea, not decided):**
  - **Where to break:** at an area's end (after 1-4, 8 and 12). There the original
    already moves the player through the tunnel man's room. A later cart can also start
    on its own: the original's shortcuts start a run at the Jungle, the Ice Caves or the
    Temple with fresh supplies, opened by paying the tunnel man (`tunnel1`, `tunnel2`
    saved).
  - **The hand-off** carries a run on from one cart to the next: the level, life, bombs,
    ropes, money, time, kills, damsels, the 16 `has*` equipment flags, the held item
    (`pickupItem`), the thief level and murderer flag, Kali's favour, gift and
    punishment, the Udjat eye, the black market and the City of Gold, `usedShortcut`, and
    the treasure counts. That is roughly 40-60 bytes, two 7800basic SaveKey records.
    Loading it should mark it used, so a run can't be replayed from it.
  - **The records:** the four high scores, the tunnel man, the mini-games and the
    extended stats take about 2 more records, all under one ID ($53,$50) shared by every
    cart. The HSC or the SaveKey can hold all of it. With neither, a password at the
    break could carry the hand-off, as Triangulum's passwords do.
  - **The Pocket:** its 7800 core supports both the HSC and the SaveKey (the user,
    2026-12-03).

## G0: four bugs in what was built (2026-12-04)

docs/PLAN.md's G0, after the room work (commit a157bed). Details and tests: FINDINGS "A
loose shotgun taken for a shop's goods" (Fixed) and "G0: the gun, the murder, the flare
crate". Patch scripts: build/harness/patch_g0a.py, patch_g0b.py (its FL bytes then moved
to $7E48-$7E4F), patch_g0c.py (the player's region in fl_act, after the review).

| Bug | Fix | Test |
|---|---|---|
| Loose bags, piles, boxes and shotguns were taken for goods on a shop level | the generator's `si_put` sets the thing's var to 1 (scrShopItemsGen's forSale); `im_conv` takes EFACE bit 7 from it; from_twin, gentwin and gencmp carry it | loopcrime2.lua (build/o1/lt_g0a); gencmp L2 x 40 |
| The exit shopkeeper never took his gun back on a crime level | `skg_no` goes on to the next shopkeeper | g0gun |
| A shopkeeper killed before any anger left the still bags for sale | `sk_murd`: the murderer bit, SH_IMFREE unless SKANG | g0mur (an injected death: PC_TWIN/PC_LUA) |
| The flare crate's sparks drew no numbers (dark levels' level stream drifted) | `en_alarms` steps the LFSR 4 times every 2nd active step; `fl_act` (lv_step) the last step's activity, the view's region or oLevel's player region (x-16 .. 2x by y-16 .. 2y); `fl_init` (en_einit); opening clears FLAL | g0dark41, g0dark14, g0dark14p, g0dark14w |

- **Reviewed:** a workflow (three lenses, each finding checked by a refuter): the player's
  activation region (fixed for the crate; the slots' queued), a shop shotgun for an angry
  gunless shopkeeper (older, queued), one claim refuted.
- **Checked:** the full regression identical to O14's (build/runs/fullreg_g0b.txt, then g0c);
  gencmp level 1 x 20, level 2 x 40 (39: the 40th an older difference), level 3 dark x
  20; no rules warnings.
- **Room after G0:** fixed bank unchanged ($F7AD); bank 1 13,845 (2,539 free), bank 2
  11,917 (4,467), bank 3 10,835 (5,549), bank 4 12,769 (3,615), the generator 15,000,
  bank 6 3,722 free.
- **RAM:** FLAL, FLACT, FLXL/H, FLYL/H, FLT0/1 at $7E48-$7E4F (the generator's GU0-GP1).
- **New tool hooks:** playercmp's `PC_TWIN` and `PC_LUA` (wrappers for injected tests);
  build/harness/flwho.py (the twin's level-stream draws by step and object),
  flprobe.lua, flprobe2.lua, murtwin.py, murcart.lua.

### After G0: the generator's full list and oLevel's player region (2026-12-04)

- **The generator** stopped at its BRK on level 2 seed 0x2ca7e1a7: the solids' list
  (800) was full of dead entries. `gsol_pack` takes them out when it fills (bank 5
  +196). gencmp level 2 x 40: 40 of 40.
- **oLevel's player region** (x-16 .. 2x by y-16 .. 2y) now counts for the slots, the
  cells, the traps, the loose re-check's foot and the push blocks (BKV bit 7: asleep),
  as the view's region does; explosions and thrown ropes are always active, and lv_step's
  "first step" is a flag (LSTEP wraps at 2000). Details, tests, the hang on the way, the
  cost and the second review: FINDINGS "oLevel's player region for the slots, the cells,
  the traps and the push blocks" and "The player region's cost, and the second review".
- **A shop's still shotgun** goes to an angry gunless shopkeeper (`sk_sgs`, bank 3).
- **Cost:** against O14 over the same 89 runs, the runs' medians -565 cycles, late steps
  +280 (6,298 of 21,803). Most is jars and skulls the player's region makes active (as
  the original), whose step has no at-rest shortcut (PLAN opt-jar-rest).
- **Room:** bank 4 14,114 (2,270 free), bank 3 11,141 (5,243), bank 5 15,196, fixed bank
  $F7B2 (1,997 free below $FF80).
- **New regression runs** (fullreg.sh, at its end): g0dark41, g0dark14p, g0gun, g0mur,
  g0sgun (injected through PC_TWIN/PC_LUA), p_t160, p_j39a, p_j39b, p_d17, p_j102.

## G1: the item framework (started 2026-12-05)

The plan: build/team/g1/plan.md (steps G1-0 .. G1-11) with build/team/g1/critique.md's
fixes; the surveys beside them (original.md: the original's items; cart.md: the cart's
extension points; art.md: the columns). The user's decisions: docs/PLAN.md G1. Patch
scripts: build/harness/patch_g1_*.py.

| Step | What | Test |
|---|---|---|
| G1-0 | tools/g1kinds.py: one kind list (18 new kinds 14-31, slot types 38-55, log letters, type strings, origins, equipment flags); the twin's and playerlog's item letters from it (playerlog's list now sorted by bytes, as the twin's: Lua's sort followed the locale); SPL_LRSEED (the level stream's seed: twin and cart, GLRL/GLRH), SPL_CARRY (an object name or kind + 1: the twin's pickupItem), SPL_EQUIP (the twin's has* flags; the cart's in G1-7). Game ROM unchanged | fullreg: 17 runs only list more items (still equipment both sides); keylock shows the original's Udjat eye (G1-7) and the giant spider runs its paste drop (G5, W17) |
| G1-1 | bombs and ropes binary: im_bags and sk_stealit added BCD while the throws and the HUD are binary (4 bombs and a box showed 22); the box's count 12, not $12 (critique H2); capped at 99 at the step's start in im_keys, as oPlayer1:283-284; the log prints them decimal. Bank 2 +21, bank 3 -2 | g1_bcdbox (SPL_LRSEED=090D: the crate's bomb box): 4 -> 16 on step 10, both |
| G1-2 | the kinds and slot types: 18 IK rows (bank 2: tools/g1kinds.py; the jetpack heavy), IGO, IKFL (bit 1 clear for the new kinds: an item enclosed in its brick isn't a slot until the brick goes; bit 3 the weapons; bit 4 not re-made at the exit: the bomb, bag, pile, box and the passive kinds), ET_ equates 38-55, the type tables appended for 38-55 by build/harness/g1_typetabs.py's rules (which reproduce types 24-37's bytes: 0 differences), TYK (type -> kind, replacing the kind search), types 37+ to hv_step, the Udjat eye's frame in $E0 (239 of 256), an interim guard (new goods can't be had while the shop deals, until G1-9). Fixed +72, bank 1 +108, bank 2 +344, bank 3 +22, bank 4 +72 | fullreg identical; g1_brick (seed 6 L2: the machete in its brick, bombed, falls, picked up) every step; a snapshot confirms items in bricks are drawn (D4, G5) |
| G1-3 | weapons (IKFL bit 3: the shotgun, mattock, teleporter, web cannon, pistol, machete, bow) aren't thrown: down while ducking puts one down (scrUseItem 123-145: safe 10 steps, xVel (+-8 + xVel) * 0.4, yVel 0.5; no y - 2, no wall nudge, no sound); otherwise imu_use, the G2/G5 entry (X the held slot, IMQK its kind), nothing yet: the shotgun is no longer thrown by button 2. Also an older bug: a dead or stunned player picked items up (oPlayer1:1223 wraps the item chain in `if (dead or stunned ...) else`): imu_free now refuses. Bank 2 +136 | fullreg identical; g1_gunput (seed 10 L2: the shotgun bought, put down) every step; g1_brick every step (the dead player no longer re-takes the machete) |
| G1-4 | blasts: ex_items throws every still item kind it meets (TITEM bit 3; before only a rock, crate, chest, locked chest, key; any other item drew one number and stayed), the same draw count; ex_guns every item slot with no level entry (ECNT $FF: im_make's), not only the shopkeeper's gun, not the jar and skull; a bought shotgun is no longer thrown twice a step. Bank 1 +12 | g1_blastpush (seed 6 L2: the fallen machete carried by a second blast) every step; g1_crateblast (the crate's pistol thrown by a bomb) the jar edge only; fullreg identical (shopbomb's bags are slots already: anger frees them first) |
| G1-5 | the exit: a light kind not in scrHoldItem's list (IKFL bit 4) isn't carried: an armed bomb is let go, the rest gone (oPlayer1 1088-1125); before, every light kind was re-made next level. tools/levelbuild.py from_twin leaves out a held thing (SPL_CARRY's item was a level thing too). Bank 2 +13 | g1_carry (SPL_CARRY=oPistol: held from the start, put down) every step |
| G1-6 | every crate roll made: CRTK (the kind per roll, oPlayer1 889-907); before only the box, pile and bag. Bank 2 -6 | g1_crate_jet/_pistol (picked up)/_cape/_specs/_bag (SPL_LRSEED 0002, 0003, 0108, 0001, 0021): the item where the original's is; the jar edge only |
| G1-7 | the Udjat eye: the locked chest makes it (kind 30) at its place, xVel rand(0,3) - rand(0,3) (the cart's two dropped draws), yVel -2, stepping from the next step (made in the collision phase: ESTAT 0); EQF $5FF8 / EQF2 $5FF9 (game_new from SPL_EQUIP); madeUdjatEye in bank 5 (critique H1): no Udjat roll once EQF2 bit 4 is set, set where a key is made; a --fixed build takes the twin level's madeUdjatEye; the log's m field gains EQF2 EQF (4 hex). Bank 2 +53, bank 0 +10, bank 5 +15 | keylock and g1_eyebomb (seed 111 L2: the eye made, flies, bombed) every step; gencmp L2/L3/L4 x 40, with and without the made bit: 240 of 240 |
| G1-8 | scrStealItem for every kind: bank 3's sk_got (dm_call 105) acts on the held slot by its type (SKACT/SKMSG/SKFM, types 31-55, from tools/g1kinds.py): a bag +3 bombs, a pile +3 ropes, a box +12; a weapon at cost > 0 no longer for sale (still held), at cost 0 nothing and silent; a passive kind or the eye sets its EQF/EQF2 bit; the cape swaps out a worn jetpack and the jetpack a worn cape (scrStealItem 204-242: the other made at the player, cost 0, yVel -1, made last because IMQ shares SKT0-SKT3's bytes: critique M2); each with its YOU GOT line (17 new MESSAGES) and SN_PICKUP. sk_stealit (paying, theft) is now the same code (SKGOT gone). im_use: an item picked up at cost 0 goes through sk_got (oPlayer1 line 1570) and a used-up one is gone. A review workflow (three lenses, each finding checked by a skeptic) found one defect: the swap cleared the worn one's bit before making its item, so with all 32 slots taken the worn jetpack (or cape) was lost; now the bit is cleared only once the item is made, and with no slot the player keeps both bits (a full-pool-only deviation: the original always drops it). Bank 2 +30, bank 3 +789 (mostly text) | build/harness/g1_8.sh: each crate kind opened and picked up (SPL_LRSEED 0001 spectacles, 0002 jetpack, 0108 cape, 5200 gloves, 0009 mitt, 000D paste, 0821 spring, 0841 spike, 003D compass, 0033 parachute, 0003 pistol: silent, 0021 bag: 4 -> 7), the swaps both ways (SPL_EQUIP=jetpack with the cape, cape with the jetpack): the flag, message and item list as the original's, the jar edge only; g1_8eye.sh (seed 111 L2: the eye picked up, EQF2 $14) every step; g1s_swapfull (build/harness/fullcart.lua fills the pool at step 45): the cart keeps EQF $60, makes nothing, runs on; fullreg (with these runs) as G1-7's plus the new runs |
| G1-9 | the shop's goods for every kind: tools/stbuild.py GOODS (20 goods: 0-3 as before, 4-19 G1's 16 kinds; each cost from its object, its names at levels 1-2 (the buyMessage) and 3 on (shopDesc, else "A " + the type: only the jetpack, spectacles and spike shoes change, as the rope pile does)); SKGN by type 31-55 ($FF: the damsel, the eye, the Kapala, never goods in the Mines; the pay key does nothing and the message prints no name or cost for one, critique L6); SKCB1/2 and SKCI0/1 generated (SKCB0, SKCI2 always 0: gone; the rise a tenth per level past 2 from the level itself); one string per distinct name (critique L17); sk_goods' shotgun and damsel cases gone (SKGOY has them); sk_theft's leftover goods number gone; bank 2's interim guard gone. Bank 2 -39, bank 3 +308 | build/harness/g1_9.sh (now in fullreg): gloves bought (seed 39 L2: CLIMBING GLOVES FOR $8000., money 10000 -> 2000) and refused (5000), spring shoes (seed 7), theft (thief, shot at), goods thrown (still goods), the L3 name (A SPECTACLES FOR $8800.), paste (seed 1, critique L5), one buy each of compass, web cannon, teleporter, spectacles (seed 5), pistol, machete (8), mattock (16), bow (59), parachute (6), spike shoes (63), mitt (39), pistol (10): every step; g1b_swap63 (jetpack, then the cape: the jetpack drops out) the 8.8 friction pixel from step 70 (1.8047 against 1.8); g1b_bow a still bomb box 1-2 px low from step 0, older than G1-9 (FINDINGS) |
| D12 | the level stream varied per level in a real game (critique M3, the user's decision): sh_start seeds LRNL/LRNH from the generator's state after the level (XS0 with bit 0 set, so the LFSR can't be zero; XS1), when the build is a real game (GLRV: generated levels, no --genseed, no SPL_LRSEED). Before, every level of every game started at $ACE1, so a level's first crate gave the rope pile nearly always (200 seeds and 200 waits all did). Every test build keeps GLRL/GLRH ($ACE1 or SPL_LRSEED), so the comparisons don't change. Not the original's way (GameMaker's one random runs on across levels and the generator draws from it too) but the same effect: each level's rolls unknown. Bank 2 +8 | build/harness/lrseed.lua (the seed written at each level start, random play): presses at frames 300 and 377 gave $5F1B, $5575, $7EB7 (three level starts) and $8937; fullreg identical |
| G1-10 | held items face as the player does (each object's step while held: `if (oPlayer1.facing == 18) sprite_index = s...Left`): the key (critique L15), shotgun, mattock, web cannon, pistol, machete and bow (frame 0; its draw frames are G7). The six new left frames (each the mirror of its right one, 16 x 8-16: no new origins) in window block $80 (decision D2; the Pocket straddle test passed 2026-12-19), 12 of its 214 safe columns, placed by tools/area.py W80_KEYS; stbuild's window check now allows block $80 in columns 0-213 only. im_hold finds the held kind in GNK (7) and writes the look from GNHB (left, right; 42 bytes; the shotgun's old two rows folded in). Kept quirk: let go, the look stays as it was. The SPL_W80 test hook is gone. Bank 2 +57 | lk_pistol, lk_machete, lk_mattock, lk_bow, lk_webcan (bought, then turned left: build/team/g1/look/look_zoom.png), lk_key (keylock's pick-up), g1_lookkey (SPL_CARRY=oKey from the entrance, turned right and left: build/team/g1/look/look_key.png): every step (the bow run's still bomb box as before). With --start the twin makes a carried item at the entrance before the player is moved, and the original's activation region then leaves it there: carry tests start at the entrance |
| G1-11 | the close (G1-10 waits on the $80 Pocket test). Every kind of build fits: game, --fixed, --verify, --measure, --prof (columns used 192: 256, 224: 239, 96: 204, 160: 248). Room (the game cart): fixed bank to $F7FA (1,926 free below $FF80), bank 0 1,029 code, bank 1 14,150 (2,234 free), bank 2 12,565 (3,819), bank 3 12,258 (4,126), bank 4 14,195 (2,189), bank 5 15,211 (1,173), bank 6 3,722 free; PLAN 2.3's measured G1 row. Headroom (build/harness/headroom.py over the 91 runs also in build/o1/headroom_g0l.txt; build/o1/headroom_g1all.txt): late steps 6,721 -> 6,750 of 21,012 (+29, about 0.1 point), the runs' medians -69 (the median change); g1_brick median -3,376, g1b_swap63 25,117, jar1 -4,321 (its pick-up run) | fullreg (with the G1-9 runs) identical to G1-9's: fullreg_d12.txt |


## The dark levels (W2, started 2026-12-22)

FINDINGS "W2" has the original's rules, the looks chosen, the times and the checks.

### W2-1: the light (`src/dark.asm`, bank 6 from $9CF0 ($9C90 before G5-8); $9CA0 before W2-3)

Three entries, called through the fixed bank's `dk_call`:

| Offset | Entry | When | What |
|---|---|---|---|
| 0 | `dk_build` | frame_build, in place of the background's builder, on a dark level (DKLV) | the lights, the lit spans, the dimming's step, the background's headers |
| 3 | `dk_start` | a level's start | DKLV from GDARK; the lamps' cells (lit levels too, W2-3) and the flare crate's thing found in GOFF |
| 6 | `dk_pals` | the flip, if NDK is not DKCUR | the palettes for the shown set's step (0 lit, 1-5 dimmed), and the values the DLI needs |

- **Spans:** DKN, DKLO, DKHI: per zone, up to 3 spans of lit columns from COL. dk_light makes a
  circle's (DHLO/DHHI's half widths), dk_tile a still light's (DTW), dk_ins joins them; a fourth span
  apart from the rest takes a narrower one's place, or isn't lit.
- **Still lights kept:** DKSN, for columns COL-2 to COL+22 as they were made (DKSC0, DKSR0);
  thrown away by DKSV = $FF (`cell_fix`), by the crate moving, or by the camera leaving them.
- **Headers kept:** DKSA, DKSB, DKSC hold each zone's spans packed; DKVER against the set's DKVB
  says nothing changed at all, and then the lit builder's `bg_patch` does the work.
- **Sprites:** ZLIM 0 on a dark set sends `se_place` to `dp_go` (fixed), which tests the
  sprite's middle column against the zone's spans.
- **The HUD** keeps the full colours: the NMI writes palettes 5 and 6 full at the HUD (not
  under a message), dims them on its last (blank) line and palette 6's second colour (with a
  message 7's too, and CTRL) on zone 1's first: nmi_rd, armed by DLIV $20. On a dark
  level the DLL has a DLI on zone 1 even without a message.
- **Dead:** the lit builder takes over from nothing, as the original drops the darkness.
- **RAM:** $4594-$45FF (past the logic map), $4900-$4962 (the builder's row space),
  $5FE8-$5FF7, $1EB0 and $1ED0 (the lit builder's FRT, LRT), $2180, $218D-$2190, $219D-$219F.
- **Tables:** tools/stbuild.py `dark_tables` (the dimmed palettes, the circles' half widths, the
  radius and the step by the distance).
- **Tests:** SPL_DARKLOG=1 adds a `D` field to both logs; `python -I tools/darkcmp.py TAG...`
  compares. build/harness/darkrun.sh, darkrun2.sh, darkrun3.sh run the scenes; seven are in
  fullreg.sh.

### W2-2: the flares, and the crate carried (built 2026-12-22)

- **Two item kinds** (tools/g1kinds.py): 34 the flare crate (slot type 59, `ET_FLCR`: heavy,
  origin 8) and 35 the flare (type 60, `ET_FLARE`: origin 4, made again past the exit).
- **Opening the crate** (`imo_fl`, src/items.asm), still, moved or held: the pick-up sound, three
  flares (their speeds from the level's numbers, as the original's), the crate gone.
- **The sparks' numbers** (`eal_spk`, src/mines.asm): the crate and every active flare draw 4 of
  the level's numbers every 2nd step. The sparks themselves aren't drawn.
- **As lights** (src/dark.asm): radius 96, like the crate. A flare at rest joins the still
  lights (DKFH $219F, a hash of their places: a change makes them again); one held or flying is
  made each time set A's light is. The crate carried lights from its slot; one the original
  has switched off, far away, gives none.
- **At rest, an item costs almost nothing:** `en_step` tests an item slot's rest (ESTAT bit 6
  and hv_step's own conditions) before loading it, for every item type, lit levels too.
- **The picture:** two frames alternating, red and white like the original's (the user's
  choice, 2026-12-22; tools/area.py; SPL_FLPAL=7 builds them orange and cream, 6 peach).
- **Tests:** build/harness/flarerun.sh (11 scenes), flaretime.sh and flyprof.sh (the time);
  seven scenes in fullreg.sh (`w22_*`).

### W2-3: the lamp that falls (built 2026-12-22)

- **When** (`ex_lamp`, src/mines2.asm, at the end of `ex_solid`): the block over a lamp goes, by
  a blast or the boulder, and its kind is one that calls oSolid's destroy event (`ex_inh`: a
  brick, a smooth brick, a shop's ice block). The lamp leaves the lamps' list and GOFF, and
  the item is made at the lamp's x + 8, y + 12. A blast's lamp takes its first step the next step.
- **The shopkeeper's anger** at a broken shop wall asks `ex_inh` too: an `oBlock` in it doesn't
  anger him, as in the original.
- **Two item kinds** (tools/g1kinds.py): 36 the lamp (slot type 61, `ET_LAMP`) and 37 the red one
  (62, `ET_LAMPR`): heavy, origin 12, held as the idol is, drawn with the level's lamp's art, dropped
  at the exit (scrHoldItem has no "Lamp").
- **As a light** (src/dark.asm): the item lights like a flare, radius 96 round its x, y - 4; the red
  one gives none.
- **Arrow traps** (`ttc_fire`, src/mines.asm): every moving item sets one off now, not only bombs,
  ropes, arrows and treasure.
- **Tests:** build/harness/lamprun.sh (seven falls on dark levels), lamplit.sh (six on lit
  ones), traprun.sh (things thrown at traps); ten `w23_*` scenes in fullreg.sh.
  `SPL_LAMPAT=x,y` moves the level's lamp for the original's run and the cart alike;
  `SPL_CARRY=oLampItem` (or `oLampRedItem`) starts with one in hand.

## G5: the equipment at work (started 2026-12-22)

The step plan: build/team/g5/plan.md. Patches: build/harness/patch_g5_*.py.

- **G5-1, tools:** the log's `y` field on both sides (fuel, kJumped, the cape open, a parachute; printed
  only with a jetpack, a cape or a parachute had); `SPL_HPLOG=1`, every enemy's hp (field `H`); paste's two
  conditions read from left to right by the twin (tools/playertwin.py, `PASTE_OR`); the g5_* scenes in
  fullreg.sh. A scene of a step not built yet differs: that is what it's for.
- **RAM:** `JPFUEL`, `KJUMPED`, `CAPEO`, `PARAO` at $7EF0-$7EF3, 0 at a level's start (src/shell.asm). $7EF4-$7EFE
  are free in play too: eleven more.
- **G5-2, spring shoes** (`ps_jadd`, src/player.asm): yAcc x 1.5 at the jump; grav left as it was, as the original.
- **G5-2, gloves:** falling (yVel > 0), any wall at the player's height is held, not only a ledge's
  corner (`ledge_at`); hangCount 5 on walking off an edge, 10 on letting go with down and jump.
- **G5-2, spike shoes** (`st_spk`, fixed bank): three times the stomp's damage and a drop of blood at the
  player's (x, y + 8); called by the four stomps (enemies', caveman's, giant spider's, shopkeeper's).
- **Tests:** g5_spring, g5_spring2, g5_gloves, g5_gloves2, g5_all (the three at once), g5_spike (a caveman),
  g5_spsnake, g5_spgsp (a giant spider: hp 10, 7, 4), g5_spsk (the shopkeeper: 20, 17).
- **Room after it** (free): fixed 420, bank 0 4,343, bank 1 799, bank 2 342, bank 3 1,401, bank 4
  804, bank 6 987.
- **G5-3, the jetpack** (`src/equip.asm`, bank 0; three entries, each called only with the item):
  - `eq_jump` (87, from ps_jump): kJumped (set when the jump is let go in the air, or on walking off an
    edge; cleared on the ground, climbing and hanging), then the thrust while the jump is held with
    kJumped and fuel: yVel -1, yAcc -2, jumping, grav 0. A press in a web is the web's jump.
  - `eq_alarm` (90, from en_alarms, before every other alarm: the player's is the first): alarm 10
    (`JPALM` $7EF4), a spark every third step and the sound; then the fuel, 50 on the ground (the
    original's line 488, before the engine). The spark's seven random numbers are drawn from the level's
    stream in the original's order, so what follows (a blast's rubble) stays the same.
  - `eq_draw` (93, from build_spr): sJetpackLeft or Right behind the player, 4 pixels to the back and
    1 up; sJetpackBack over the player on a ladder and at the exit, unless whipping; none in the blink's
    frames.
  - The spark (oFlareSpark) is a particle, `DZ_SPARK` 8 (bank 4, `dz_spark`): it falls 1-3 a step, gone
    in a solid or after its five frames. The flare crate's and flares' sparks still aren't drawn.
  - Art: the left and back looks in window $80 (4 columns), the spark's five frames in window $A0
    (5 columns; 3 free there now). Right is the item's own art.
  - The sound (`sndJetpack`, 15 frames) is on TIA 0 just over the steps, so a whip or a hurt cuts it.
  - Not drawn: the jetpack on oPDummy in the transition room (with the held item: a leftover).
- **Jumps to the pixel** (`move_y`, `RISEV` $7EF5): FINDINGS "G5-3: the jetpack, and x.4 going up".
- **Tests:** g5_jet, jet_fuel, jet_dir, jet_off (walking off), jet_refill, jet_rope, jet_web, jet_tap,
  jet_hang2, jet_boom, jet_blast; jt_10 to jt_15 (plain jumps at six moments).
- **Room after it** (free): fixed 346, bank 0 3,946, bank 1 725, bank 2 308, bank 3 1,401, bank 4 752,
  bank 6 987; columns: window $80 188, window $A0 3, fixed $E0 17.
- **G5-4, the cape** (the jetpack's three entries, by the item had):
  - Opening: `eq_jump`, a jump press in the air with kJumped and not in a web turns `CAPEO` ($7EF2) over;
    on the ground, climbing and hanging it is shut.
  - Open: yFric 0.5 (at ps_limits, src/player.asm; the parachute's too, `PARAO`), and `eq_alarm` keeps the fall's
    count at 0, so no fall hurts.
  - `eq_draw`: behind the player, 4 pixels to the back: open (2 frames, 10 lines up), moving (5 frames,
    2 up) or still; its back over the player on a ladder and at the exit, unless whipping. Drawn in the
    blink's frames too, as the original does. `CAPEF` ($7EF6) counts its frames.
  - Art: 17 frames, 34 columns of window $80, in the terrain's palette 0 (its yellow; dark levels dim it
    with the bricks). FINDINGS "G5-4: the cape".
  - Not drawn: on oPDummy in the room between levels (as the jetpack).
- **Tests:** g5_cape, cape_off, cape_tog, cape_lad, cape_hang, cape_web, cape_boom, cape_whip.
- **Room after it** (free): fixed 327, bank 0 3,675, bank 1 725, bank 2 299, bank 3 1,401, bank 4 752,
  bank 6 1,011 (987 till now was out of date); columns: window $80 154, window $A0 3, fixed $E0 17.
- **G5-5, the parachute** (oPlayer1's lines 525-571 and 2013, oParachute, oParaUsed; src/equip.asm, b0_call 96-105):
  - Opening: `eq_para`, from `pl_active` (src/player.asm), the fall's count over 14, not stunned, nothing solid 32
    pixels below. Used once: EQF2's bit 0 goes then. `PARAO` ($7EF3) is its frame, 1-5 (6 in the step it opens).
  - Open: yFric 0.5 (ps_limits, as the cape's); `eq_alarm` keeps the fall's count at 0.
  - Off (`eq_pdrop`): in the first step without a fall (landed, climbing, hanging, bounced up), or stunned or
    dead (`pa_nohaz`); or a thing moving right or down touches it (`pr_items`, bank 1, in the animation phase).
  - The used one (`PARAU`, `PUXL`-`PUV`, $7EF7-$7EFD) falls from there, yVel + 0.2 a step in fifths, and lies on the floor.
    One at a time: a second parachute in the same level takes the first used one away (the original keeps both).
  - Drawn first (`eq_pdraw`, from build_spr): behind everything but the bricks. The original's is behind the bricks too.
  - Art: 5 pictures, 10 columns of window $80 (sParaOpen's frame 0 is never shown, 4 is sParachute's picture); palette 5.
- **Tests:** pr_fall, pr_land, pr_jump, pr_late (too near the floor), pr_rockup (a rock on it), pr_arrow, pr_bomb, pr_dam (shot
  off by his own shotgun's kick), pr_lad, pr_web, pr_rope, pr_cape. The `y` field: P x, y, frame open; U x, y used.
- **Room after it** (free): fixed 259, bank 0 3,334, bank 1 460, bank 2 723, bank 3 1,398, bank 4 752,
  bank 6 1,011; columns: window $80 93, window $A0 3, fixed $E0 17. RAM: $7EFE.
- **G5-6, the compass** (scrDrawHUD's hasCompass; src/shopkeeper.asm, bank 3: `cp_find`, `cp_draw`):
  - The exit's cell: `XITC` ($7EFE), `XITR` ($7EC7, $FF none), found once at a level's start (kz_art). The thief's
    shopkeeper (`sk_exitman`) is put there too, without his own search.
  - The arrow (dm_call 126, build_spr's last, so over everything; EQF bit 7): the exit below the view: at the view's foot in the
    exit's column, or in the lower left or right corner; else at the left or right edge at the exit's height. None when
    the exit is in view or above it, or the player is dead. While a message shows (`MSGS`), the small ones.
  - By our view, 176 lines (the original's 240). One change: an exit exactly at the view's foot counts as below it. The
    original asks for a pixel more, so its arrow is out of sight there; its view passes that place, ours stops on it.
  - A dark level: over the dark, as the original, but in the dimmed palette (all eight are dimmed below the HUD).
  - A zone whose list is full drops it, as any sprite; it is the last in.
  - Art: 15 columns of window $80, palette 5: red, the ridge white. The small ones are cut to a byte each, their
    black outline red too (clear, it left three or four pixels).
- **Tests:** cp_l1, cp_ll2, cp_left2, cp_right, cp_dark, cp_dead: build/harness/compass.lua works the arrow out from the
  original's rules at every build and compares the lists' header with it (CMSG=1: as if a message showed). The `y`
  field: E x, y, the exit, against the original's.
- **Room after it** (free): fixed 250, bank 0 3,334, bank 1 460, bank 2 723, bank 3 1,204, bank 4 752,
  bank 6 1,011; columns: window $80 78, window $A0 3, fixed $E0 17. RAM: none left of $7EF0-$7EFE.
- **G5-7, paste** (oItem 168 and 272-309, oBomb's end step; src/mines.asm, bank 1):
  - A bomb the player makes with it (EQF2 bit 1) is sticky: EHP bit 7 of its slot, set in bank 0's `pbm_go`. A chest's isn't.
  - Meeting any wall, ceiling or floor it stops dead (`bm_side0`), a pixel into the floor. A bomb thrown in a corridor one
    cell high sticks to its ceiling in the second step, as the original's.
  - Meeting an enemy or the damsel over speed 2 it hurts nobody: it goes onto the nearest enemy, else her (`bh_att`): EHP bits
    0-4 that slot, EFACE its type (0: on nothing), ERNL and ERNH the bomb's x, y less its. No other use of these four in a bomb.
  - The end step (`bm_stick`, from `bomb_anim`): with it, unless that slot has another type now or isn't active: then it falls on.
    Its own step still runs, so its speed grows to 8 and is what it leaves with. Held by the player it stays on, as the original's.
  - An explosion that meets the bomb takes it off (oExplosion's `enemyID = 0`).
- **G5-7, a giant spider's paste** (`gs_drops`, src/mines2.asm, bank 4): dead, either kind, an oPaste at x + 16, y + 24, cost 0,
  after its gems. Picked up: YOU GOT STICKY BOMBS!
- **Tests:** g5_paste and pa_snake, pa_whip, pa_two, pa_cave, pa_cvst, pa_bat, pa_shop, pa_gsp, pa_dam, pa_held, pa_ceil, and pa_pick
  (a spider bombed, its paste picked up, a bomb thrown). build/harness/stuck.py says what each bomb moved with, in both logs.
- **Left:** a sticky bomb is drawn by its slot, not in front of everything (depth 1): one that takes a slot below its
  enemy's is behind it. Its HUD icon is G5-11's.
- **Room after it** (free): fixed 250, bank 0 3,322, bank 1 253, bank 2 723, bank 3 1,204, bank 4 713,
  bank 6 1,011; columns as before.
- **G5-8, the spectacles** (oItem 43 and 60, oTreasure 86): what is inside a brick is hidden behind it (depth 101 behind its 100) until
  the player has them; the Udjat eye shows the treasure only.
  - The builder (`lbt_spr`, bank 6) marks each still thing whose own cell is an oBrick: its x's high byte (OXH) bit 5, a treasure's
    bit 4. That puts it far to the right, so the drawing skips it with no test of its own.
  - `br_look` (src/bank0.asm, b0_call 108) takes the marks off: all with spectacles, the treasure's with the eye, and any whose
    cell isn't solid any more. Called at a level's start (`en_einit`), after a blast or the boulder that changed the terrain, and by
    `sk_got` as an item is had. `obj_hide` compares x without the two bits.
  - Only an oBrick hides: smooth bricks, blocks and altars are at 110, behind the things. Nothing was ever inside one in 144 levels.
  - The dark levels' code moved from $9C90 to $9CF0 for the builder's 55 bytes.
- **Tests:** build/harness/brickvis.sh: fifteen scenes, the cells that hide something and those that show it, original against cart, each
  step (the marks aren't in the usual log). In fullreg.sh sp_buy and sp_gem.
- **Room after it** (free): fixed 250, bank 0 3,209, bank 1 248, bank 2 723, bank 3 1,199, bank 4 703,
  bank 6 915; columns as before.
- **G5-9, the machete** (scrUseItem 121, oPlayer1 688-770, oSlash, oMachetePre): used, not ducking or whipping: the attack's 11 frames
  at 1 a step (the whip starts at 0.6), the machete not seen in the hand (`WHIP` 2, tested in `en_draw`).
  - **Its back swing** 3 steps from the second step on; **its slash** from image 5: each lives 3 steps and the next follows it at
    once, two in a swing. Frame 0 is never drawn; 1 and 2 are, then one step of nothing (the Animation End comes before the draw).
  - **The whips' step and draw moved to bank 0** (`wh_step` 111, `wh_draw` 114, src/equip.asm; they were in the fixed bank), called only
    while there is something to do. WFRONT holds the slash's kind + 1 (5 right, 6 left) and its steps left in the high nibble; WPK's kinds
    are 6 and 7. EWK 4 up means the machete to everything that is struck.
  - **What it does:** 2 damage; a caveman however stunned or dead, every step it meets him; the damsel only loses hp (no hop, no
    shopkeeper's anger); the shopkeeper 2 with a drop of blood; the giant spider 1, like the whip; jars broken; **webs cut** by the slash
    (`jr_whip`). A body's hp stops near -100.
  - **Drawn last,** over the blocks and enemies (depth 1), and the whip with it: before, a block hid them.
  - **Art:** 16 columns of window $80 (52 as drawn), cut in tools/area.py's SLASH_CUT.
- **Tests:** g5_mach and ma_* (a web, a snake, a caveman, a bat, the damsel, a giant spider, a jar, the shopkeeper, no machete);
  `SPL_WLOG=1` logs the whips, the slash's frame and the webs left on both sides (build/harness/stepshot.lua: a picture a step).
- **Room after it** (free): fixed 348, bank 0 2,893, bank 1 202, bank 2 669, bank 3 1,111, bank 4 703, bank 6 915; window $80
  62 columns.
- **G5-10, the mattock** (scrUseItem 168, oPlayer1 688-780, oMattockHit, oMattockPre, oMattockHead): used only on the ground, not ducking
  or whipping. The attack's frames start at 0.2 a step (from the next step the state's own rate: 1 standing, about 0.28 running) and
  there is no jump for 20 steps (CANTJ, $5FE7; bank 0's `mt_nojump`, entry 120).
  - **Its back swing** is made anew at every step while the image is under 2 (the original looks for the machete's, never there), each
    living 3 steps: up to three at once, each striking. WPRE holds them as bits (4, 2, 1, gone). **Its hit** comes over image 4: three
    frames at 0.5, 6 steps, a new one after it while the swing lasts.
  - **The dig** at the hit's Animation End (`mt_end`, bank 0's 117; `mt_dig`, bank 4's 90): a solid at the player's x + 16 or - 16, or 9
    lower; the first made of those its box meets there goes as in a blast (gold, items, a trap's arrow, a lamp under it, an altar's
    defiling, a shop's anger), unless invincible. A push block too, if no other solid is met.
  - **It breaks** one dig in 20 (the level's random stream): gone from the hand, its head (kind 38, type 63, `ET_MTHEAD`) thrown up at 2;
    the head is an item to carry and throw, without a use. A swing it breaks in goes on as the plain whip.
  - **What it does:** 2 damage; a caveman only if not stunned; the giant spider 1; the damsel and the shopkeeper as the whip; jars
    broken; webs not cut. Kinds: hit 8 right, 9 left, back swing 10, 11 (`AND #4` is the machete's test now).
  - **Art:** 18 columns of window $80 (MATTOCK_CUT, the head with them). **Its colours are palette 5's** now (red-brown handle, grey and
    white blade; SPL_MTPAL), the shop's and the held one's too: in palette 6, as fitted, the blade was salmon.
  - **Sounds:** sndMattockBreak (49 bytes) and sndCrunch.
- **Wide things thrown beside a push block** (all items, not only this): `im_solid` tests push blocks now.
- **Tests:** mt_* (SPL_LRSEED=1803: the first dig breaks it; SPL_WLOG logs h, n: its hit, its back swing).
- **Small differences left:** turning in mid-swing turns the back swings already made; a dig that meets a push block and another solid
  takes the other one first; spikes on a push block dug away are not looked for.
- **Room after it** (free): fixed 266, bank 0 2,638, bank 1 187, bank 2 526, bank 3 1,111, bank 4 373, bank 6 947; window $80
  44 columns; the RAM tables 31 bytes.
- **G5-11, the HUD's equipment** (scrDrawHUD; the layout the user's choice of four, 2026-12-23: build/harness/hudmock.py). One row: the
  counts closed up (x 2, 48, 94, 140 of 320) and up to ten small icons in two lines from x 250, in the original's order: the Udjat eye,
  the Kapala, spectacles, gloves, mitt, spring shoes, spike shoes, cape or jetpack, compass, parachute. A six-digit money still fits.
  - **Drawn by hand** (tools/area.py's HUD_SMALL): 6 wide pixels by 7 lines, each with its palette (0, 2, 4-7).
  - **Their art is in page $90** of the window, the same in every bank: columns 0-21 for the first line, 22-43 the second, 212 left. Every
    zone of play has it as a hole, so the HUD's zone isn't holey any more ($8F; no sprite is ever put in it).
  - **Their headers** are in zone 0's list after the groups' (65 bytes at most), written by bank 0's `hud_eq` when EQF or EQF2 changed
    (HUEQ, $5FE5), at most 4 steps later; the list ends after the last. The messages' lists moved after them ($1948, $1954).
  - **The sticky bomb's icon** (character 15, palette 5) takes the bomb's place with paste; the bombs' number then has a header of its own.
  - **Not as the original:** the held item isn't shown (it is in the player's hand), and the Kapala's blood wasn't until 2026-12-24.
- **Tests:** pictures, build/harness/hudrow.sh (everything, three things, the jetpack with six digits, nothing, a dark level, bought in a shop).
- **Room after it** (free): fixed 266, bank 0 2,436, bank 1 187, bank 2 521, bank 3 1,111, bank 4 373, bank 6 947; window $80
  44 columns, page $90 212; the RAM tables 29 bytes.

## G6: the Mines, priority 2 (started 2026-12-23)

- **G6-1, four small things** (W7, W14, W10, W8; patches build/harness/patch_g6_1*.py):
  - **The player leaving by the exit** (sPExit, 16 frames at 0.5): bank 0's `xt_draw`, on b0 entry 114 with the whips. The frame is
    (32 - PEXIT) / 2. 12 pictures are kept: frames 2, 6, 10 and 14 are 0, 4, 8 and 12 again. Facing right the original mirrors it, and
    mirrored the frames are each other's (1 and 3, 5 and 7 ..), so there is no art for that side. He is drawn after the enemies: over
    the damsel leaving with him (her depth 1000, his 999). The jetpack or the cape goes over him by eq_draw, as in play.
    His neck and legs, black in the original, are the darkest brown: black is see-through here, and she showed beside his neck.
  - **The climbing sound** (characterStepEvent 203, 211; oPlayer1's alarm 2): climbing up or down sets the alarm to 8 unless it runs;
    at its end climb2, then climb1, by turns; it runs on after the climb stops. CLSN ($1F8E): the count, bit 7 climbSndToggle. Set in
    `ps_csnd` (fixed bank), counted at gh_game's start (bank 0). climb2 is effect 2; the ids after it went up by one.
  - **A push block moved** is looked at for what it held or stood beside: `tr_blocks` (bank 2), when ENVG changed, puts the cells about
    each falling block and the one just pushed (BPSH, $1F8F) into the loose check's rectangle (a column left to two right, a row up and down). The
    treasure's check now asks the push blocks near it too (en_near).
  - **Bloodied spikes** are a sprite over the level's own characters (a row's background has palettes 0 and 1 only, no red): palette 5,
    its dark tips red too, for the level's grey ones showed above them. A list of three (SBN $1F77, SBROW $7E38, SBCOL $7E3B): `sb_add`, b0 entry 123, from banks 1 and 3 with the cell in SPHR, SPHC; `sb_draw` first of all sprites, on entry 105 with the
    parachute. A fourth puts the first out and that one looks clean again. One blasted away has lost its bit in the logic map
    and isn't drawn. On a dark level it goes by the light as every sprite.
- **Not as the original:** treasure in a block that moves off it is collected a step late (the pick-up comes before the loose check).
  The block's own sounds: built 2026-12-24 ("The push block's sounds").
- **Tests:** wp_* (eight pushes), sb_boom, sb_dark, cl_lad and cl_tap in fullreg.sh; build/harness/exitshot.lua (a picture at each
  value of PEXIT), climbtwin.py and climbcart.lua (the sounds by step), spikefind.py, variants.sh (ten kinds of cart and the loop test).
- **Room after it** (free): fixed 233, bank 0 2,153, bank 1 205, bank 2 376, bank 3 1,100, bank 4 373, bank 6 947; window $80
  18 columns, page $90 212; the RAM tables 29 bytes.
- **G6-2, push blocks that can't move, and being crushed** (patch build/harness/patch_g6_2.py):
  - **He stops at one.** On the ground the original lifts the player 5 pixels before each move (maxSlope 4, for slopes) and lets him down again
    in moveTo. If the move took him into the block he can't come down, so he has gone further than his step k, and moveTo is done once more
    from where he was, with round(0.9 k k / sqrt(k k + 25)): 0, 1, 1, then k - 2 pixels. The cart doesn't lift him: `mx_stuck` (after each blk_push)
    and bank 0's `mx_back` (b0 entry 126) come to the same place.
  - **With a ceiling right over his head** he isn't lifted, and in the air there is no lift: then he does go on into the block.
  - **Crushed** (oPlayer1 line 1765): `pl_crush` looks not only while there is a boulder but when a block moved or he walked into one (PCRCK, $7E3E):
    in a tunnel his middle reaching the block kills him, and so does a block falling on his head.
  - **Tests:** st_* (six stuck blocks) and dr_* (a block put over his head: blktwin.py, blkcart.lua) in fullreg.sh; stuckfind.py and stuckscan.sh
    (all such blocks of the first 80 levels).
- **Room after it** (free): fixed 177, bank 0 2,058, bank 1 205, bank 2 376, bank 3 1,100, bank 4 373, bank 6 947; the rest as before.
- **Checked:** every scene of the regression as before (the light too), every kind of cart builds, the loop
  test on three seeds. Late steps 16,342 -> 16,375 of 26,907 over the same 211 runs; the median
  step about 60 cycles longer.
- **G6-3, web balls and the webs they leave** (W9; src/webball.asm, bank 0; patches build/harness/patch_g6_3*.py):
  - **Who makes one:** a giant spider's squirt, at frame 5 with squirtTimer out (`wf_spit`), and the web cannon (`wf_gun`, with the shotgun's blast).
    The spider's flies; the cannon's meets the cannon in his hands at once, so it opens on the spot (the original does the same).
  - **The ball** (oWebBall): opens after its time, or on a solid, a web, an item or an enemy (not a giant spider). Five frames (sWebCreate), then a web.
  - **The web it leaves** (oWeb with `dying`): off the grid, 551 steps. A jump out of it costs it 50 of them. It fades in thirds: palettes 5, 1, 3.
    The machete and an explosion clear it. It holds the player, items and enemies as the level's webs do; a shopkeeper in it turns angry.
  - **Slots:** type `ET_FWEB` ($FE) with EACT 0, so every other pass skips them; WBLS lists them, oldest first. Eight at most: a ninth puts the oldest out
    (the original has no limit).
  - **RAM:** NWB, NWBW, PINW (the web he is in, + 1) and WBLS, $5FDA-$5FE4. The RAM tables may now go to $5FD9: 18 bytes left.
  - **In the main loop:** `wf_first` and `wf_cont` step and collide the balls, with bank 1's `wf_pass` between them for the items; webs are drawn with
    the furthest sprites, balls over the enemies.
- **Not as the original:** its webs lie behind the bricks, ours over them. A ghost doesn't stop a ball. When the squirt's frame is a rounding below 5 the
  original's ball is a step later than ours.
- **A jump on the landing step** does nothing, as in the original (characterStepEvent line 338: fallTimer 0). The cart jumped.
- **Tests:** wf_* and land* in fullreg.sh (sqtwin.py and sqcart.lua hold squirtTimer to 15, for many squirts); wbruns.sh, wbinter.sh (things meeting the
  webs), listshot.lua (pictures at listed steps). SPL_BLOG=1 logs the balls and webs (field V).
- **Room after it** (free): fixed 163, bank 0 496, bank 1 70, bank 2 367, bank 3 1,036, bank 4 356, bank 6 947; window $80 8 columns.

### W6: the game over and the high scores (2026-12-23)

Source: src/scores.asm (bank 0).

**The text** (`go_step`, each step while dead) is in the HUD's row, as messages M_GO1-M_GO3: the original draws it in the
playfield and hides its HUD at the death. The steps after the death are the original's:

| Steps after | Line 1 | Line 2 |
|---|---|---|
| 1 | GAME OVER | |
| 51 | GAME OVER, FINAL SCORE: | |
| 100 | ... and the money, counting up (1000 a step, then 100, then the rest) | PRESS THE BUTTON FOR HIGH SCORES. |

- Either button hurries it to the last line with all the money; pressed again it goes to the high scores. (The
  original takes attack or start; here the jump button too.)
- Line 1 is always 32 characters, filled with blanks ($FA), so nothing moves as it grows. $FB is the money counted.
- Any other message is written over: the text is drawn again in the step one came.

**The records** (`rc_die`, from `pl_died`: scrUpdateHighscores(0)): the best money, kills and damsels saved, the plays and
deaths; the wins stay 0 until the game can be won. BCD, at $5FC9-$5FD5 (RMON0 on; $5FCC-$5FD8 before the tunnel man), RNEW ($5FD9) the new ones. **They last
until the power goes off:** saving comes next.
- global.kills and global.damsels are counted from the level-complete room's counters: `kl_add` adds the kinds 13-20 and
  the saved damsels at a level's end, before the room uses them up, and at the death (TKILL, TSAV: $215D-$215F). Play has nothing to do.

**The table** (`sc_run`, b0_call 159): the user's choice (2026-12-23) over the original's room to walk in. 320A text, a list a
row, made in the game's list RAM from SCORE_LINES (tools/stbuild.py). TOP DEFILERS (MONEY, KILLS, SAVES, each with NEW if it
was just made) and STATISTICS (PLAYS, DEATHS, WINS), the original's words. A button: the title. **SELECT on the title** shows it too, in place of
the title room's door. As in the original: silent, and the title makes the new records old.
- **Not there:** the trophies, the mini-games' records and doors, the time (the original shows it only after a win).
- **SELECT here** goes on to the extended stats' two pages (2026-12-24, "The extended stats").

**Room:** bank 0 836 bytes (the plan said 550), bank 2 15, bank 3 167, the fixed bank 1. Free after it: fixed 162, bank 0 1,999, bank 1 743, bank 2 303,
bank 3 869, bank 4 356, bank 5 280, bank 6 391. The RAM tables have 4 bytes to grow into.

## G7: the Mines, priority 3 (started 2026-12-23)

### The tunnel man (2026-12-24)

Source: src/tunnelman.asm (bank 0), hooks in src/transition.asm; his picture and words in tools/roomart.py. Patches: build/harness/patch_tm.py, fix_tm.py, patch_tm2.py.

- **Where:** the level-complete room after levels 4, 8 and 12 (oTunnelMan). The first visit of each kind he isn't there; it is only counted.
  From the second on he stops the player and asks for money for a shortcut: 100,000 dollars after level 4, 200,000 after 8, 300,000 after 12, over as many games as it takes.
- **The talk** is the original's, its words and steps: up and down set the gift (100 a press; held, 100 a step after 20 steps, 1,000 after 100), never more than he still
  needs or the player has; the attack button gives it. The damsel's kiss and the walk to the door come after, from the frame the walk had.
- **What it does here:** the shortcuts lead to the Jungle, the Ice Caves and the Temple, which this cart doesn't have. The total is kept with the high scores (HSC or SaveKey) for a cart that has.
- **One number for all of it:** the original keeps two (tunnel1, tunnel2: what is still needed). RTUN ($5FD6-$5FD8, BCD) counts how much of 600,003 is done: a first visit 1, a gift
  its dollars; the phases end at 100,001, 300,002 and 600,003. It only ever rises, so the save's "higher of the two" rule holds for it too.
- **The picture:** he has the room's palette 1; its blue is the dungarees' in his lines (136-199) and brown again from line 200, by the room's DLIs. The words stand in the
  floor's place on a black band (8-line zones), three rows at 200, 208, 216: floor and words together are too much for MARIA's line. With three rows they are 8 lines higher than the original's, whose third is under the picture.
- **Checked:** eight rooms against the original's (none, first visit, a gift, all of it with the damsel, no gift, after 8, after 12, the wrong room for the phase): 0 steps differ (tm_* in fullreg.sh).
  The full regression (fullreg_tm.txt): 401 results, none changed; late steps 31,059 -> 31,041 of 56,543. Ten kinds of cart; the loop test on three seeds, no warnings.
- **Room after it** (free): fixed 291, bank 0 163, bank 1 791, bank 2 560, bank 3 1,150, bank 4 497, bank 5 421, bank 6 395. RAM: $4E74-$4E77 and $5FC8.

### The teleporter, the bow, the pitcher's mitt (2026-12-24)

Source: src/shopkeeper.asm (bank 3: `im_tele`, `bow_use`, `bow_step`, `bow_fire`, `bow_look`), src/items.asm (bank 2: letting go, the mitt's throw), src/mines.asm (bank 1: arrows
picked up, the lighter fall). Patches: build/harness/patch_g7t.py, patch_bow.py, patch_bow2.py, patch_bowart.py, patch_bowart2.py.

- **The teleporter:** button 2 with it held moves the player 64-128 pixels the way he faces, with up held that far up, inside the room; up to three rows higher when that is in a wall, and
  still in one he is crushed. The first enemy he lands on is gone. Three sparks are left where he was.
- **The bow:** button 2 held draws it (61 steps to the full 12.2), let go it shoots; hurt, dead or with the bow put down it shoots too. A new bow brings six arrows; with a bow in hand,
  arrows at rest are picked up. No arrows: "I'M OUT OF ARROWS!". Its three pictures by strength, its pull's sound at half speed. ARROWS $5FC8, BOWN $4E74 (the steps drawn).
- **The mitt:** a thrown thing flies 6 faster, flatter (6 down with down held), and falls lighter: for its first step, a jar, a skull or a die for good.
- **The bow's picture** has the arrow's palette (red-brown limbs, grey grip, white string). The nearest colours of its first palette were dark grey and orange; brown and tan were lost against the player.
- **Bomb arrows** were built 2026-12-31 (below, "Bomb arrows"). **Not built:** a rock caught with the mitt (nothing in the Mines throws one).
- **Checked:** 23 bow scenes, 7 mitt scenes and 17 teleporter scenes. What is left is a pixel or a step's rounding: an arrow's rest 1 pixel off in two scenes, a dead player's clock and thing a step on.
  Full regression: 401 results before, 439 now, 3 changed: two scenes take a big gem on the original's step now, and one compares a step less (91 to 90, cause not looked into; no frame differs either time). Late steps 31,041 -> 31,112 of 56,543.
- **Room after it** (free): fixed 274, bank 0 156, bank 1 637, bank 2 225, bank 3 168, bank 4 497, bank 5 421, bank 6 395; MARIA's $E0 5 columns. RAM: $4E75-$4E77.

### The Kapala, wanted posters, a rope in a blast (2026-12-24)

Patches: build/harness/patch_kapala.py, patch_wanted.py, patch_wanted2.py, patch_wanted3.py, patch_w12.py.

- **The Kapala** (src/mines2.asm `dz_kapala`, bank 4): with it had, a drop of blood five steps old that touches the player is taken; the ninth gives a life, a heart and the kiss's sound.
  BLOODL $4E75 counts, kept across levels. The drops are the cart's own particles (8 at most, their own random numbers), so how many reach him isn't the original's step for step.
  Left out: the spark where a drop was, the player's red glow.
- **Wanted posters:** a shop's "W" for a murderer or a thief (src/gen.asm `t_W`: bits 5-7 of the cell's flags; src/levelbuild.asm template T_WANT, four cells of bgWanted in the stone's greys).
  The word WANTED can't be read at 14 pixels. The generator's own unused symbol list (TSYM) is gone; tools/gencmp.py's `tsym` is the list.
- **The dark levels' code** moved up a page, $9CF0 -> $9DF0 (A2W's high byte $9D), for the poster's 171 bytes in the builder.
- **A rope thrown up is thrown aside by a blast** until it comes down (src/mines.asm `ex_guns`).
- **Checked:** the levels against the original's: 120 for a thief and 120 for an honest player in the model, 42 and 24 on the cart, all the same; at most 59 characters of 83. The rope's flight in eight timings: 0 steps differ.
  The Kapala: two scenes with the rest as the original, and the ninth drop's life and heart with the count set to 7 and 8. Ten kinds of cart, the loop test on three seeds: no warnings.
  Full regression: 439 results before, none changed, 4 new. Late steps 32,098 -> 32,140 of 60,578.
- **Room after it** (free): fixed 274, bank 0 153, bank 1 624, bank 2 225, bank 3 168, bank 4 334, bank 5 437, bank 6 139. RAM: $4E76, $4E77.

### The arrows and the Kapala's blood in the status row (2026-12-24)

src/bank0.asm `hud_eq`, tools/area.py `hud_small_art`; patches build/harness/patch_hudlv.py, patch_hudlv2.py, patch_hudlv3.py.

- **The Kapala's cup** fills in four steps, as the original's five pictures: blood 0, 1-2, 3-4, 5-6, 7-8.
- **With a bow in hand:** an arrow and the number of arrows after the other icons, 0-19 (more shows 19). The original draws one arrow icon 4 pixels on for each.
- **Ten icons at most:** with ten kinds of equipment and a bow, the arrows aren't shown.
- **When it is written:** HUKEY ($4E76: the blood's picture in bits 5-7, the arrows in 0-4, 31 without a bow) is made at each `hud` call and compared, as the equipment's two bytes are.
- **Art:** page $90 has 36 pictures a line now, columns 0-143 (it was 0-43); 112 left.
- **Checked:** pictures (build/harness/hudlv.sh: five levels of blood, 6, 5 after a shot, dropped, 30 arrows, six digits of money).
  Ten kinds of cart and the loop test: no warnings. Full regression: 443 results, 1 changed (a scene compares a step less, 161 to 160; no frame differs). Late steps 32,205 -> 32,219 of 61,170.
- **Room after it** (free): bank 0 55, the others as before. RAM: $4E77.

### The push block's sounds (2026-12-24)

src/blocks.asm (`blk_push`, `blk_gravity`), src/mines.asm `pl_blif`; patches build/harness/patch_push.py to patch_push4.py.

- **sndPush:** a pixel pushed asks for it unless it plays (moveTo). TIA 0, over the steps; 38 frames, a pair for two frames as the bow's pull.
- **sndThud:** a block that fell lands (yVel over 0.6; TIA 1), and the player's long drop.
- **Its repeat:** every 18 steps or so while he pushes, the original's 19. The sound has 10 silent frames after it for that: asked for again when its last
  frame is queued, it would cut the frames still waiting (it came every 14 steps).
- **Checked** (build/harness/pushsnd.sh: the twin's playSound calls and the cart's requests, by step): the blocks' thuds on the same steps in
  eight scenes, the first push and the long drop's thud (three scenes) one number later in all of them: the cart's log numbers the player's own part of
  a step so (the scenes' states match step for step). By ear: not yet (build/sound/cmp_push.wav, cmp_thud.wav: the original's, then the TIA's).
  Ten kinds of cart and the loop test: no warnings. Full regression: 443 results, 1 changed (a scene compares a step less, 111 to 110; no frame differs). Late steps 32,219 -> 32,307 of 61,170.
- **Room after it** (free): fixed 249, bank 1 619, bank 2 153, the others as before.

## G4: the shop, priority 2 (started 2026-12-22)

The step plan: build/team/g4/plan.md. Patches: build/harness/patch_g4_*.py.

- **G4-1, the log's `j` field** (tools/playertwin.py, playerlog.lua, playercmp.py): the thief
  level and murderer, then each awake shopkeeper's picture, facing, gun and anger. Printed only
  when they differ. `SPL_CARRY`'s item now moves with `--start`, so a dropped thing can be tested.
- **G4-2, the wall hurt** (`WALLH` $7EA8, set by the throw; `pl_wallh`, src/mines.asm, called from
  pl_hurtspr): stunned or dead after his throw, the first wall or floor touched costs a life, three
  drops of blood and the hurt sound. A fall over 16 steps clears it.
- **G4-3, what the player holds flies off** (`skl_ts`, src/shopkeeper.asm): the throw's xVel (+-6)
  and yVel -6; the idol 8 higher first. An enemy's body takes the speeds in exact units (sk_yset,
  sk_xv), the items and the damsel plain 8.8.
- **G4-4, the throw's length** (`sk_anim`): at a sprite's end one length is taken off the frame
  count, once, as in GM8; the cart took it down to 0. A one-frame sprite (standing) leaves the
  count over it, so the throw may start part way in.
- **His bullets stop at a push block** (`skc_sol` calls en_near first).
- **G4-5, each shopkeeper angered on his own** (`SKANGK` = EN0VXH + slot; SKANG stays "any of
  them", for the goods). `sk_anger` (src/shopkeeper.asm) angers the awake one nearest to the
  caller's slot (Y); `sk_angers`, every awake one: a bomb in the shop (`sk_bomb`: any awake one
  within 96) and a broken shop wall. An angered or dead one adds no crime. The shop's room comes
  from a shopkeeper that has one (`sk_shoproom` skips the exit's). thiefLevel stops at 127: bit
  7 of SKCRIME is the murderer's.
- **G4-6, the sparkle** over what is for sale (oItem's and oDamsel's draw: sSmallCollect at y - 12,
  a frame a step of 10): the original's three pictures halved (the user's choice: A), palette 7.
  - `spk_init` (src/items.asm, bank 2, SH_SPARK, from kz_art at a level's start) lists the goods on
    the shelf (GOFF kinds 14-33, var 1 or 2). The pictures: three strips of 7 columns, wide enough
    for four goods, in window block $80 (`SPC0`; till 2026-12-23 in RAM block $40: FINDINGS "The dice's
    scraps").
  - `spk_draw` (src/shopkeeper.asm, bank 3, dm_call 123, from en_draw while SPKN isn't 0): an
    unbroken run of goods is one sprite. SPKM, the mask of goods still on the shelf, is made again
    only after a pick-up (`im_conv` sets SPKQ). What was picked up, and isn't paid for, is found
    by its slot's EFACE bits 6-7; in a parlour, the damsel by KZF_SALE.
  - It stops when the shop no longer deals (SKANG or SKCRIME).
  - kz_art copies the parlour's frames in a parlour only.
- **Tests** (fullreg.sh): g4d_* (a bomb in the shop, two shopkeepers on the level); g4a_wall, g4a_wall2, g4b_rock, g4b_gun, g4b_idol, g4b_dam, and with a
  caveman's body in hand (sactwin.py, saccart.lua: SAC_OBJ, SAC_ET, SAC_HOLD) g4c_b4, b5, b6.
  The sparkle is a look, not in the logs: snapshots (SNAPEVERY=1), seeds 17, 8, 2 and 12, L2.
- **Room after G4** (free): fixed 550, bank 1 785, bank 2 2,425, bank 3 433, bank 4 405.

## G3: the Mines, priority 1 (started 2026-12-20)

PLAN's G3 rows: the idol, the boulder trap, Kali's sacrifice, the skeleton, the ghost, the transition room. The step plan: build/team/g3/plan.md (idol and boulder first: the boulder is the first moving solid, built and measured first). Patch scripts: build/harness/patch_g3_*.py.

| Step | What | Test |
|---|---|---|
| G3-1 | **tools**: the boulders and the armed or holed tiki heads in a new `z` field (the twin: oBoulder x, y; oGiantTikiHead `a` with alarm 0 running, `h` with sGTHHole; the cart's log: none yet), reported only in runs with any; the idol in the `o` field (letter I: g1kinds' LATER list, kind 33, slot type 57; the cart's still idols by thing code 3). game.a78 unchanged | the twin on seed 3 L2 --start 104,376 '10:-;8:d;1:dj;5:d;3:-;200:-': the idol picked up at step 18 (the tiki armed), the boulder at 96,300 at step 118, the player crushed at 130, the boulder at 576 by step 224; the full regression: only idols added to the item lists, matching |
| G3-2 | **the idol as an item** (oGoldIdol; patch build/harness/patch_g3_2.py): kind 33, slot type 57 (ET_IDOL), heavy, held at y (ducking slow: y + 2), not re-made at the exit; picked up, carried, thrown, put down as the other items; oItem's flight, then its own step (bank 3's id_step, dm_call 120: in view +-8, not held: the sale on a smooth brick at (x, y + 4) with the first shopkeeper IDLE within 80 and no crime: collect + 5000, collectCounter + 20, the coin, "PLEASURE DOING BUSINESS!" (100), gone; then not on the ground: its trigger spent, EFACE bit 5). Picked up with its trigger (im_idgrab): the trigger spent, the level's tiki head armed (TIKIT $7FE8 = 100, its entry TIKIE $7FE9; one a level), scrShake(100); the alarm counted down before every step (en_alarms; its boulder: G3-3). Standing on the exit holding it (im_dmdoor): collect + 5000, collectCounter + 20, the coin, gone; up at the exit (im_exit): the money + 5000 at once. Not done: the ledge-flip's y - 8 (the cart drops nothing at the ledge-flip yet), the big collect sparkle, idolsGrabbed (the stats) | seed 3 L2 --start 104,376 (the pick-up at step 18, the tiki armed and the shake: every step to the boulder at 118, G3-3). The sale and the exit run 2026-12-31 (pu_sale, pu_exit: FINDINGS "Pick-up signs"); not before: no level 2 seed in 1-160 has the idol near a shop's door or the exit |
| G3-3 | **the tiki's alarm and the boulder's own step** (patch build/harness/patch_g3_3.py; design: build/team/g3/plan.md "G3-3's design"): the alarm (en_alarms) makes the hole (TIKIH; sGTHHole drawn over the tiki's cells) and the boulder, slot type 58 (ET_BOULDER: its x, y less 16; bounds (2, 0, 30, 32); big, the slow tests, as the giant spider; always active), speeds signed 8.16 as the scarab's. Its two moves: gameStepEvent's before the player (bank 4's bl_ms: this step's pixels with TIMEL + 1, no solid test) and its step's moveTo by the same pixels against the map (bl_step), then gravity under 8 (+ $9999), the room's edges, a ceiling * -0.8, on the ground * -0.3 over 3 else 0, xVel * 0.99 (64881), the first roll 4.5 toward the player, under 0.5 to 0, the side nudges, its look (RotateR/L, image_speed |xVel| / 5). Its collision with solids (bl_col after the collisions: ex_gsol's walk with BLCOL, bl_one each: bounce * -0.5, low: y - 1, or destroyed through ex_solid, xVel 0.1 nearer 0). Art in window block $80 (40 columns: 4 frames and the hole, two parts each). Not yet (G3-4): the player pushed and carried, the boulder as a solid in everyone's tests, the crush, the explosion's and the arrow trap's collisions, the region kept active, push blocks among its solids | seed 3 L2 --start 104,376 '10:-;8:d;1:dj;5:d;3:-;40:r;200:-' (the player away): the boulder every step to 144 (made at 118, the fall, sinking 4 into the floor and lifted, the bounce, the first roll, the double moves); at 145 it reaches the player (G3-4). On screen: build/shots/g33/boulder4.png |
| G3-4 | **the boulder as a solid** (patches build/harness/patch_g3_4a.py to patch_g3_4g.py; code in bank 0's src/boulder.asm, its collision with solids in bank 4): in box_solid's and blk_query's tests (its slot .. + 31, BKHIT $FF; the enemies' fast tests fall through to the slow ones while BLS is set; the player's sideways moves stop at it); the crush (pl_crush: life - 99, yVel -3, gibs); the second move (bl_ms) pixel by pixel when the player is near: pushed right, left or down, carried down, lifted (jumpTime under 10: yVel -2); approximatelyZero before it; speeds' multiplies 24-bit with rounding (bl_mul: 0.99, 0.8, 0.3, 0.2); things at rest step again when it moves; oLevel's region about it (x - 32, y - 32, 64, 64) keeps slots (lva_bl) and arrow traps (lv_traps, every step while there is a boulder) active; oArrowTrapTest meets it; its own step after the level's treasure (en_step holds it back: EAL1 of its slot); the explosion destroys it (ex_boulder, bank 0's bl_blast entry 45: rubble's numbers, a rock on rand(1,3) == 1). push blocks among its solids (bl_pblk, after the grid's: bounce, lift or destroyed with the spikes on them; the box as the pass began); the caches reset after it breaks something; the side nudge's boxes in two halves; spikes on bricks it breaks through ex_solid (ex_spk). Not yet: oSolid's destroy extras | seed 3 L2 --start 104,376, in fullreg (g3_btrap, g3_baway, g3_bblast1, g3_bblast3): the trap '10:-;8:d;1:dj;5:d;3:-;200:-', the walk away '...;40:r;200:-' (shop wall, gem pushed twice, arrow trap at 576,464 fired at 257), the blasts '...;1:-;1:da;210:-' and '...;3:-;1:da;210:-' (a rock): every field, every step. Push blocks (g3_bpb21, g3_bpb28, g3_bpb10: seed 21 L2 --start 408,248 '...;60:r;200:-', seed 28 L3 248,248 '...;60:r;200:-', seed 10 L4 88,248 '...;25:r;200:-'): the boulder, blocks and solids every step; the rest's few differences in FINDINGS G3-4 |
| G3-5 | **Kali's sacrifice** (patch build/harness/patch_g3_5.py; src/kali.asm, bank 0 entries 48 ks_dm and 51 ks_en): a damsel thrown or dead, or a caveman's or the shopkeeper's body stunned or dead, not held and still, its point on the sacrificial altar (the damsel's (x, y + 8), a body's (x + 8, y + 16)) for 20 steps (sacCount: EN0VXL, from 0): a flame and blood, sndSmallExplode, "KALI ACCEPTS YOUR (THE) SACRIFICE!" or, at favour -8 or less, "DEVOURS" (unchanged), the favour + 8 (a body: 2 or 12, halved dead), scrGetFavorMsg's line 2 ($F9) and gifts (the first: rand(1,8) through eight equipment kinds not had, then the jetpack or a bomb box; the Kapala; the full satchel; invigorated: plife + rand(4,8)), shake 10, gone. global.favor/kaliGift $5FFA-$5FFC (kept, cleared at a new game; SPL_FAVOR), the log's f field. sndCrunch for the boulder. Not yet: the defile | seed 54 L2 --dmat 420,472 --start 408,472 '10:-;8:d;1:dj;5:d;3:-;8:d;1:dj;80:-' (the compass) and with SPL_FAVOR -4,0 / 0,1 / 8,1 / 24,2 / 24,3 / 40,3 / -8,0 and SPL_EQUIP 02BF, 02FF, 0001: every field, every step; seed 1 L2 the shopkeeper's body (build/harness/sactwin.py, saccart.lua; SPL_FAVOR=2,0: a mitt). In fullreg: g3_ksac, g3_kkap, g3_kinv, g3_kdev, g3_kjet, g3_ksk |
| G3-6 | **the altar defiled** (patch build/harness/patch_g3_6.py): ex_solid's altar hook (ex_altar, bank 4; a blast or the boulder): "YOU DARE DEFILE MY ALTAR?" / "I WILL PUNISH YOU!", scrShake(10), favour - 16, kaliPunish 0: the Kali head's alarm in 1 step (KALIT, its entry KALIE; en_alarms): its hole (KALIH, drawn as the tiki's), 6 spiders at its x, y (xVel = rand(0,3) - rand(0,3), yVel = -rand(1,3), the level stream), sndThump; kaliPunish + 1 (KPUN $5FFD, kept); the other half destroyed with defile off (36 rubble numbers in all, as the twin's runtime runs the defiled half's destroy event twice). The logs' n field (every live enemy, sorted). Fixed on the way: spd_hop's x offset (en_rand clobbered it). kaliPunish 1 and on: built 2026-12-31 ("Kali's punishments"). The altar's own step (no floor under it): built 2027-01-01 | seed 54 L2 --start 408,472 '10:-;6:d;1:da;5:-;40:l;150:-' (fullreg g3_kdef): every field, every step; with --dmat 420,472 the damsel's THROWN a step apart once (double noise) |
| G3-7 | **the skeleton** (patch build/harness/patch_g3_7.py; src/skeleton.asm bank 0, skel_step bank 1): the fake bones (GO_FAKEBONES, a still sprite) in view with the player within 8 of y + 8 and 64 of x + 8 rise (sk_step after the player's step; the rise's frame swapped on the still sprite; sk_anim in the animation phase: 6 frames), then an oSkeleton (ET_SKEL 10; its stream the level stream's state then; facing the player): IDLE 20 steps, WALK at +-1 turning at walls, in a solid hp 0, y - 2 in a solid; dead: a skull (rand from its stream), gone. Its frames (every frame: the user's choice; patch_g3_7b) in window block $80, 36 columns. Fixed on the way: jar_step's first step for a made skull, it_gone's stray store ($803A) for an item with no level entry, a thrown thing's hit now moves the skeleton (xVel * 0.3). Not yet: the bones' fall, two rising at once | seed 56 L1 --start 300,232 (fullreg g3_skel '20:-;30:r;200:-', g3_skwhip '20:-;1:r;20:-;1:a;150:-', g3_skarrow '60:-;6:d;1:da;5:-;30:l;150:-'): every field, every step |
| G3-8 | **the ghost** (patches build/harness/patch_g3_8a.py, patch_g3_8b.py; src/ghost.asm, bank 0 entries 69-81): oGame's step counts the level's living steps (GXT: global.xtime / 30; SPL_LTIME); from level 2, at 4001 "A CHILL RUNS UP YOUR SPINE..." / "LET'S GET OUT OF HERE!", at 5001 the ghost (once a level), off the view's edge on the far side, at its middle; its step (the newest instance; not in its first step) toward the player by a unit vector from tables (the user's choice: a table and 8.8); its collision with the player (not invincible): hidden, life -99, invincible 9999, the skull (the level stream), the held item dropped, its disappear then gone; sndGhost. Its art: 19 frames, two parts, window block $80 (the disappear every other frame: the user's choice). The logs' h field. Not yet: the music's fade, the ghost from defiling or darkness | seed 79191 L2, SPL_LTIME=4990, '300:-' (fullreg g3_ghost): every field, every step but its y a pixel off on 5 (the 8.8 drift) |
| G3-9a | **the loot and kill counters** (patch build/harness/patch_g3_9a.py, then the two hooks moved: the idol's sale, the shopkeeper's sk_dead): the original's 20 globals (treasure by kind, xdamsels, scarabs, idols; bats, snakes, spiders, skeletons, cavemen, giantspiders, shopkeepers) at CNT $5FE4-$5FF7, kept across levels, cleared at a game's start; countsAsKill per slot in EN0T (the spikes set it, the whip clears it); kc_kill and kc_inc in the fixed bank; the crushed caveman not counted (the original's quirk). The logs' c field. The build refuses RAM tables reaching $5FE4 | the full regression (build/harness/fullreg_g3_9a2.txt): the counters match wherever the runs match; dmexa (the test cart's level restart) and arrthrow (a snake dying a step late) follow older differences |
| G3-9b | **the transition room: its screen and clock** (patch build/harness/patch_g3_9b.py; src/transition.asm, bank 0 entry 84; build/team/g3/w4plan.md step 1): between levels, its own screen (320A text, the original's room y 32-224 as the 192 lines); oTransition's alarms, the counters taken down in its order, LEVEL n COMPLETED!, TIME (the level's and the game's), LOOT/KILLS NONE, MONEY counting to xmoney, a button hurrying then continuing; damselsKilled the 21st counter; xmoney as oPlayer1 counts it; the level's minutes and the game's clock; the counters and clocks at the stack page's bottom ($2140-$215B). Not yet: the icons, the room's bricks and frame, the walking player, the kiss; the exit's length from the carried image_index | tools/transcmp.py (the cart's room against tools/transtwin.py's rTransition1): dmexa's exit 233 room steps equal; 20 counters, xmoney, money preset (SPL_COUNT, SPL_XMONEY) 159 equal; looptest2: level 2's XS $45D318CD |
| G3-9b2 | **the player's image_index in every state, and the exit's length from it**: image_speed kept from step to step (IMS, the old DTH bytes) and set as the original does (running and looking 0.1 + |xVel| * 0.1, climbing, |xVel| >= 4 and whipping 1, the ledge-flip 0.8 from frame 0, ducking 0.8, teetering 0.6, the stun 0.4, the attack 0.6, a new level's 1); GM8's single wrap by the step's last sprite (PNFR); the rope's climb its own sprite (SP_CLIMBR: 12 frames, its box 2 higher); the exit 31 - floor(2i) steps from the carried frame (pe_len), not 32; the attack refused while dead or stunned (line 1223). The logs' a field | dmexa, g3_room, g3_roomx: the exit 23 steps on both, the rooms equal; the full regression (build/harness/fullreg_g3_9b2b.txt) as before, the frame equal every step in 157 of 177 runs, the rest 8.8 drift at a frame's edge |
| G3-9c | **the transition room's icons** (src/transition.asm tn_icon, tn_bmclr; tools/icons320.py; the look chosen by the user: 320C, touched up by hand): each icon drawn once into a 48-byte by 40-line bitmap (y 72-111), the CPU's copy at $6000, MARIA's at $4000 (written through $C000), shown by two 24-byte headers a zone beside the 320A labels; the loot's lines palettes 4-7, the kills' (from y 91) 0-3, the title's yellow the loot's gold; the bitmap cleared at the room's start and end. Bank 0 +2,080 | build/harness/iconcmp.py: every room step's picture against the approved preview's renderer, 49 icons of all kinds and 188 with both rows wrapped, no pixel differs; transcmp 253 and 342 steps equal; looptest2: XS $45D318CD, MARIA's RAM at level 2 unchanged |
| G3-9d | **the transition room itself** (tools/roomart.py; src/transition.asm tn_act, tn_heart, tn_rest; src/game.asm nmi_tn; the look chosen by the user: 320C, full width): the bricks, the framed box, the tunnel's wall, doors and floor, the player's walk and exit, the damsel's kiss with its heart and sound, MY HERO!; the art in MARIA's hole pages ($B000, $F000), the palettes changed by five DLIs, each store in a line's blank; the text no longer cleared each step | transcmp 'a' (people) and all text equal on 253, 342 and 223 steps; every pixel of every frame equal to the approved picture (roomrun.sh) |

## G2: the shop, priority 1 (started 2026-12-20)

PLAN 2.2's G2 rows: the player's shotgun and pistol, the dice house, its prize. Patch
scripts: build/harness/patch_g2_*.py (they rebuild src/ from KEEP_calltest's exactly).
Tools first: the bullets are compared now (below).

| Step | What | Test |
|---|---|---|
| tools | **Bullets in the comparison** (`u` field): the twin logs every oBullet's floor(x), floor(y), sorted; the cart's log every slot of type 36 (x = the slot's + 4, y = the slot's); playercmp reports "bullets ..." only in runs that have any. SPL_UDBG=1: the twin's bullets' exact x, y, speeds and the solids next to each (`U` field) | - |
| G2-1 | **the player fires** (scrUseItem's Shotgun and Pistol branches, lines 216-275, 529-596): bank 3's pl_fire from bank 2's imu_use (the weapons' use, G1-3's hook), dm_call 108. Firing (PFIRE, $7EA1) 0 and not ducking (sDuckLeft, sCrawlLeft): the flash (x - 9 or x + 8, y + 1); the bullets from (x - 9 or x + 8, y - 2), xVel ±rand(6,8) + xVel (8.8: the player's fraction kept, so the bullets keep an x fraction, EANH, xVel's in EVXL; 0 for his), at least as fast as 6; the shotgun's six with yVel random(1) - random(1), rounded to 8.8 (his are cut), the pistol's one with yVel 0, all from the level stream; not safe (EFACE 1). Not hanging or climbing: yVel - 1, xVel ±3 (the pistol: 1). The sound; firing 40 (20). Firing counts down every step in pl_pad (line 448; im_keys is skipped there since the tests in the caller) and is 0 at a level's start (sh_start). The bullet's box + 1 across with an x fraction, as down with a y one | g2_pis1 (seed 8 L2: the pistol bought, one shot: every step, the bullet too); g2_sg1 (seed 10 L2: the shotgun bought, a shot each way); g2_sgrun (the same, firing while running: the original shoots the player, the bullet made at x + 8 before he moves 3 into it, gone the same step; the cart too) |
| G2-2 | **the bullets hit enemies** (oBullet's collision with oEnemy, not safe): bank 3's skc_en in sk_bcol after the damsel, before the player: the first active enemy by slot (instance order) whose box meets the bullet's; queued (BHQ $7E70, in the generator's stage marks, free in play; BHQN) for bank 1's bul_hits after sk_bcol returns, the same phase: hp - 4 (stops at -128); a caveman or the shopkeeper also the bullet's xVel, yVel -4, not dead: stunned, counter 20. Its blood (1) and the hit sound in bank 3; the bullet gone. The others (hp 1) die in their next step | g2_pis1 (the bat shot dead at step 94), g2_sg1 (the shopkeeper stunned by the second shot, his gun dropped: every step) |
| G2-3 | **bullets break jars and skulls** (oJar's, oSkull's collision with oBullet: instance_destroy, the destroy event only: jar_break, as an explosion's break), every bullet, his too, still or moved, in the things' order; bank 1's jr_bul in ex_all before sk_bcol (the jars are older than the bullets); the bullet flies on | g2_skull (level 1, SPL_CARRY=oShotgun, --start 524,168: the skull broken, every step). A jar and a moved jar: not found in a run yet (the same code as the skull's and the explosion's) |
| G2-4 | **tools for the dice house** (build/team/g2/plan.md): the twin's pay key with nothing held also bets in a dice house (dice_pay, from build/team/gap-shop/twindice.py: not dead or stunned, no crime, in the shop, the first shopkeeper Craps; the user's decision: empty hands only); the dice in the `o` field as D<value><rolled><rolling>x,y (the cart's log: a still die's value from its GOFF byte, a slot of type 56 from EFACE bits 0-2, 3, 4); the bet in a new `r` field (oPlayer1.bet; the cart's PBET $7EA4-$7EA5, four BCD digits, reserved in game.asm), reported only in runs with one; tools/g1kinds.py's LATER list holds the dice (kind 32, slot type 56) so the logs know them while stbuild.py doesn't yet. The preloaded level (levelbuild.from_twin) writes each die's value into its GOFF byte, as the cart's generator does (t_d's OVAR). game.a78 unchanged byte for byte | g24_still (seed 2 L2, --start 120,504: the two still dice, value and place, every step); the twin alone on the plan's script A (bet at step 20, "YOU ROLLED A 11!" at step 99, money 3000 -> 7000) |
| G2-5 | **the dice as items** (oDice: build/team/g2/plan.md; patch build/harness/patch_g2_5.py): kind 32, slot type 56 (ET_DICE; tools/g1kinds.py), heavy, held at y - 2 (ducking and slower than 2: y), not re-made at the exit (scrHoldItem's list lacks it); picked up, carried, thrown and put down as the other items (IGO: thing code 9). Its look: the six faces side by side (area.DICE_KEYS) in window block $80 (till 2026-12-23 in RAM block $40's parlour room: FINDINGS "The dice's scraps"); a still die's face sDice1's look + 2 (value - 1) in the builder (bank 6, its model too), a slot's the same in im_conv (its var the value, EFACE bits 0-2, not the goods' mark). Its flight (oDice's own step, against oItem's): no "inside a solid" branch, gravity only while yVel is under 6, no cap at 8 (bm_body); its hits on enemies and the damsel at speed over 3 (bomb_hits, bh_fast3); the damsel's test not invincible, not THROWN, not dead, no hit timer, no anger (dm_struck); held, its speeds not zeroed (im_hold) and its hits still tested (hv_step). Type tables: a 41st row in ITB*/ITO* (bank 1), a 57th in ETB* (fixed) and ETA* (bank 4) (g1_typetabs' rules). The roll, the bet and the arrow: G2-6, G2-7 | g25_throw (seed 2 L2, --start 120,504: a die picked up, carried, thrown, landing: its place every step, build/harness/dicepos.py; its value differs from the throw on, the twin's roll); lbcmp levels 2 and 3, 40 seeds each (6 dice houses, faces 1-6): the builder the same as its model; the faces on screen (build/shots/g25) |
| G2-6 | **the roll** (oDice's step's own parts; patch build/harness/patch_g2_6.py): bank 3's dc_anger (dm_call 111) in view, before the flight (bank 1's hv_go): the die out of the shop (isInShop: the shop's room, as sk_goods) angers the shopkeeper (a thief); bank 3's dc_roll (114) after hv_step every step, in view or not, held too (not in the step its slot was made): |xVel| or |yVel| over 2: the roll's look (sDiceRoll, a frame a step: ERNL), value rand(1,6) from the level stream, rolling if a bet (PBET); else on the ground: rolling and yVel 0: rolled (rolled already: the anger, NO CHEATING), not rolling; the face. EFACE bits 0-2 value, 3 rolled, 4 rolling, 5 the roll's look; the look DCC0 + 2 (value - 1), the roll DCC0 + 2 (6 + frame) | g2_dthrow (the throw: the dice, values too, every step), g2_dout (a die carried out of the shop: "COME BACK HERE, THIEF!" at step 74, his shots, the die dropped: every step); rolled and the cheat need a bet (G2-7) |
| G2-7 | **the bet** (oPlayer1 lines 1664-1692; patch build/harness/patch_g2_7.py): up + button 2 with nothing held in the dice house (the user's decision: empty hands only) is the pay key: kz_near (bank 3) passes for SKSTY 5 (the shop's type, cached by kz_art at a level's start) with the player in the shop's room, no crime, not dead or stunned; kz_pay's dc_bet: no bet and money >= 1000 + 500 * level (dc_bval, BCD): taken (PBET, BCD), "YOU BET $n!" / "NOW ROLL THE DICE!", and every die still in the list made a slot (dc_slots, SH_IMCVP: its marker is drawn with the slots); a bet on: "ONE BET AT A TIME!" / "PLEASE ROLL THE DICE!"; else "YOU NEED $n TO BET!" (all 200). PBET 0 at a level's start (sh_start). The welcome's line 2 "PRESS UP + BUTTON 2 TO BET $n." (M_DICEWEL; $F6 the bet in msg_show). No FOLLOW in a dice house (sk_idle). The marker over each unrolled die while a bet is on (bank 3's dc_draw from en_draw, dm_call 117): hand-drawn at 8 pixels, "RO" over "LL" and a red arrowhead (area.ROLL_MARK; the original's 16-pixel "ROLL" can't fit; the user's choice). en_draw's first branches now go to the explosion's JMP (out of range past the added test) | g2_bpoor ("YOU NEED $2000 TO BET!": every step), g2_bone (two presses: the bet, then "ONE BET AT A TIME!": every step, the bet too); the seven script (the bet, both throws, rolled flags: every step to the result at 88, G2-8); script A and C: in step until 8.8 noise (a bounce's arc exactly on a pixel boundary in the twin, step 67) and double noise (-3.4 + 0.6 * 9 a hair over 2 in doubles: the twin rolls at step 64, the cart at 65), after which the dice's random draws differ; the marker on screen (build/shots/g27) |
| G2-8 | **the result** (oShopkeeper lines 211-280; patch build/harness/patch_g2_8.py): bank 3's dc_result from sk_idle (IDLE, after the welcome, every step; a dice house never FOLLOWs): exactly two dice (slots: the bet made them all slots), a bet, both rolled: the sum (DCI) decides: 7 "YOU ROLLED A SEVEN!" / "YOU WIN A PRIZE!" (the prize: G2-9); over 7 "YOU ROLLED A n!" / "CONGRATULATIONS! YOU WIN!", collect + 2 bet (BCD), collectCounter + 20 (100 at most; the counting pays it in, 100 a step); under 7 "YOU ROLLED A n!" / "I'M SORRY, BUT YOU LOSE!"; then no bet and neither die rolled. $F7 in msg_show: the sum (dc_sval). Not done: the original also checks in the one step the shopkeeper turns to PATROL (the cart returns there first); it needs a bet with both dice rolled at that very step | g2_dwin (11, money 3000 -> 7000: every step but 2 dice steps of 8.8 noise), g2_dlose (5: every step), g2_dseven (to the prize at step 88/89, G2-9), g2_dcheat (the cheat's "COME BACK HERE, THIEF!" at step 105, the dice, the bet: every step; his chase after it drifts on double noise at step 120); scripts found with build/harness/dicescan.py |
| G2-9 | **the prize** (oShopkeeper lines 236-256; patch build/harness/patch_g2_9.py): the prize marked (the original's inDiceHouse): its thing byte 2 (the generator's t_q; levelbuild.from_twin for the test carts), EFACE bit 6 as a slot (im_conv; cost > 0, not for sale, so not taken by touch: im_bags). A seven (bank 3's dc_result, th_call SH_PRIZE): bank 2's im_prize makes the still prize a slot (the first thing with byte 2 that is an item: the Kali head's byte 2 is its look), then for the first marked slot: two poofs (smoke puffs: the cart has no oPoof), a new high-end item at its place (scrGenerateItem's set 1: HIL/HIH/HIK, rand(1,N) == 1 in turn from the level stream, else a bomb box; marked), the won one 32 toward the player, two poofs, no longer marked (cost 0: free, taken by touch if a bag, box or pile). Also fixed, found by its test: a thing past the level's right edge (seed 75 L2: a jar at cell 42, 680,522, as the original makes it) stays still; the level-start check dropped it off the grid and broke it (13 level-stream draws) | g2_dseven (seed 2: the bomb box 40 -> 72, a paste in the cage, the box touched at once: "YOU GOT 12 MORE BOMBS!", bombs 4 -> 16: every step); the shotgun prize (seed 75 L2 --start 280,248) not clean: every first throw from there meets the double noise (an up-throw off the wall reaches yVel 2.0, the twin a hair over) or the round(2.5) pixel; seed 75's jar at 168,442 settles a pixel in the twin at step 2 (the older jar pixel, as skull1's) |

**Room after G2-9:** bank 2 13,027 (+330; 3,357 free), bank 3 14,364 (+342 since G2-7: the result 337, the prize call 5; 2,020 free), bank 5 the generator 15,233 (+22), the rest as after G2-7 (fixed to $F837). Checked: the full regression (build/harness/fullreg_g2_9.txt): every older run as before, g2_dseven now matching every step. Headroom (build/harness/hrset.sh; the same 139 runs as after the tests in the caller, build/o1/headroom_ct.txt): median spare 6,197 -> 6,158 cycles a step, late steps 8,266 -> 8,315 of 25,544 (32.4% -> 32.6%), the cost of all of G2 (the 151-run set: build/o1/headroom_g2.txt).

**Room after G2-6:** bank 1 14,686 (+38; 1,698 free), bank 3 13,599 (+233; 2,785 free), the rest as after G2-5.
- **The faces hand-drawn** (the user, 2026-12-20: "They need to be readable"): halved to 160A's 8 pixels, faces 3-6 lost their pips (build/shots/g26/faces_halved.png); now drawn at 8 pixels by the original's 10 rows (tools/area.py dice_face, DICE_PIPS): a white front of 7 with the pips' columns 1, 3, 5, a grey side of 1, a pip 1 by 2 (square on screen) in the palette's dark red ($34), face 1 a red diamond; the pips where the original has them (build/shots/g26r). First drawn with transparent pips, which took the colour of whatever was behind the die (the player's brown or skin when he crouched behind it or held it: build/shots/g26h/held.png); the palette has no black, so dark red (the user's choice over grey: build/shots/g26r/pip_options.png). sDice1's halved pixels stay in the palette grouping, so no palette changed; only the dice art in bank 3 did.

**Room after G2-5:** bank 1 14,648 (+106; 1,736 free), bank 2 12,691 (+48; 3,693 free), bank 3 13,366 (+510, of it the dice art 416; 3,018 free), bank 4 14,199 (+4), fixed to $F827 (+4; 1,880 free below $FF80), bank 6 the builder to $9C8B (3,700 free); MARIA block $E0 237 columns used (2 freed: sDice1 moved to block $40). Checked: the full regression the same as after G2-4 (build/harness/fullreg_g2_5.txt).

**Room after G2-3** (since the tests in the caller): bank 1 14,542 (+380: bul_hits,
jr_bul, bul_meet; 1,842 free), bank 2 12,643 (+7; 3,741 free), bank 3 12,856 (+598:
pl_fire, skc_en; 3,528 free), fixed to $F824 (+8; 1,884 free below $FF80).
- **Checked:** the full regression (build/harness/fullreg_g2_3.txt against
  fullreg_ct.txt): every older run as before, with "bullets match every step" wherever the
  shopkeeper fires, and dmsteal2 now matching every step (FINDINGS "G2-1 to G2-3"). The new
  runs g2_pis1, g2_sg1, g2_sgrun, g2_skull: everything matches but 3 and 1 bullet steps of
  8.8 noise and skull1's old 2-step jar pixel.

### The extended stats (2026-12-24)

Source: src/scores.asm (`kl_add`, `sc_run`), src/save.asm, `st_inc` and `pl_off` in src/enemies.asm (fixed bank); the words and pages in tools/stbuild.py (SCORE_WORDS, SCORE_PAGES).

- **What is counted:** the original's scrWriteStats (stats.txt beside the game; it never shows them). Crates, chests, idols, damsels, kisses, things bought and stolen,
  dice games; deaths by enemy, by hazard and by level; kills by enemy. Only what the Mines have: no zombies, spear traps or monkeys.
- **Shown** on two pages after the high scores: SELECT goes round the three, a button leaves. A death or kill never had is ???, as in stats.txt. RESET clears from the first page only, and clears the stats with the records.
- **Where:** STB, 48 counters of two bytes (BCD, low byte first; 7 to spare) at $46A0-$46FF, the end of the overlays' page. The builder stops at 160 bytes of overlays now;
  742 generated levels needed 122 at most (an over-count). SX_* in src/game.asm are their places.
- **When:** as it happens, but for the kills, the saves and the damsels killed: those come from the level's counters at its end (`kl_add`), or as the game over is left (`sv_over`), with
  the death by its level, where the original counts that one. A kill after the player's death counts here and not in the records, as in the original.
- **The original's oddities kept:** death by an explosion counts only if he outlives the blast's first step; deaths by a bat, or by a spider still hanging, are never counted (those have no type), nor by the
  boulder (it crushes); an open chest pressed again counts again; an idol sold in a shop isn't "converted"; the damsel bought is an item bought too.
- **Different here:** a counter goes round after 9,999. RESET in a level loses that level's kills. LEVEL 5 ON is one line.
- **Things stolen follow another rule:** each thing carried out of a shop counts once. The original counts what stops being for sale while in view, which depends on the order its objects were made in: a bomb box carried
  out of one shop counts 3 (the three other goods, not the box), a bag out of another 2, and a wanted player who starts beside a shop has 4 at once. A damsel carried out is a damsel bought in both. playercmp.py prints "things stolen (counted differently)" where they differ.
- **The words** are in MARIA's half of the fixed bank, $D900 on, 32 bytes each: 54 of 56 places taken. Bank 5 was tried first: the text packed was 200 bytes too much.
- **Checked:** tools/playercmp.py compares every counter in every step of every run with the original's (`stats()`). The save: 46 checks in the model (build/harness/save_sim5.py), and in MAME on a SaveKey, an HSC and
  over an old cart's save (savemame5.sh). A SaveKey with 250 or more records of other games keeps the screen dark 1.8 s at the boot and 3.5 s at a save; an empty one 0.05 and 0.11 s.
- **Also:** the DMA goes on at the vertical blank's start on this screen and in the room (`tn_vb`). It came on 50 lines into the picture, and MARIA walked a stale list once ($DE21, MAME's warning).
- **The full regression** (fullreg_stats.txt, the next baseline): 443 results, none of the old comparisons changed; late steps 32,307 -> 32,312 of 61,170. Then the theft rule, checked on the shop and crime scenes alone (shopreg.sh). Ten kinds of cart; the loop test on three seeds, no warnings.
- **Room after it** (free): fixed 181, bank 0 111, bank 1 619, bank 2 133, bank 3 106, bank 4 331, bank 5 437, bank 6 139. The ghost's step tables (KTC, KTS) give bank 0 384 bytes back: every eighth value and a bit a step.

### The bones and the ghost's music (2026-12-29)

Source: `dz_*` in src/mines2.asm (bank 4) with hooks in src/mines.asm (`skl_dead`, `jb_skull`) and src/ghost.asm (`gh_kill`); `fd_tick` in src/sound.asm (bank 2) and `fd_scale` in src/mines2.asm (bank 4).
Patches: build/harness/patch_bones.py, patch_fade.py, patch_fade2.py.

- **The bones** (oBone) are a kind of particle (`DZ_BONE`), so nothing in play sees them. They fly as blood does (the same speeds, weight and bounces) and turn as they go.
  The first floor makes one a smoke puff, starting from the frame its turning had reached: the original changes the sprite and not the frame.
  - **Three** at a skeleton's death and at the ghost's kill. **One or two** when a skull breaks, at the speeds of the numbers the cart already drew for them and threw away.
  - **Four frames of the original's eight**, a quarter turn apart, each for two of its frames: columns 251-254 of block $E0. The window block $A0 has 3 free, and $80's 8 are left for the item pop-ups.
  - **As the other particles:** a pool of 8 (a full one drops the oldest), no push blocks, not taken away when off the screen. The smoke puff rises, where the original's stays.
- **The music's fade** (oLevel.musicFade): at "A CHILL RUNS UP YOUR SPINE...", the cave's song slides to 0.773 of its pitch (4.5 semitones down) and its tempo over 100 steps, and stays there until the next level.
  - `MUFD` ($4E77) counts it, 2 to 100. The tempo goes down 21 a step from 9,102, to 7,044 (0.774). Each divider becomes AUDF + (AUDF + 1) * m / 256, m = MUFD * 3 / 4.
  - **A divider past 255** goes an octave up: two low notes of the melody ($CC, $E6).
  - **The bass** is distortion 6, whose timbre hangs on AUDF + 1 modulo 15, so it takes the nearest divider prime to 15 (one away at most).
  - **Different here:** the drums and effects keep their pitch (the original slows the whole recording, drums included). On the way down the pitch follows a straight line, up to 74 cents off the original's curve.
  - **Cost:** nothing before the chill. In the slide's 100 steps about 4,800 cycles a step more (measured, DMA included, on 81,000: a level at three frames a step, so three music frames); after it 700-1,000, since each voice's last note and its result are kept (`FDC`, $7E69-$7E6E, the generator's bytes).
- **Checked:** FINDINGS "The bones and the ghost's music". The full regression (fullreg_bones2.txt, the next baseline): 443 results, none of the comparisons changed; late steps 32,312 -> 32,347 of 61,170. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it** (free): fixed 181, bank 0 82, bank 1 473, bank 2 92, bank 3 106, bank 4 168, bank 5 437, bank 6 139; block $E0 1 column.

### The rubble (2026-12-30)

Source: `rub_*` and `jb_*` in src/mines.asm (bank 1), `dz_rub`, `ex_rub` in src/mines2.asm (bank 4), `bl_blast` in src/boulder.asm (bank 0), `b1_call` in src/game.asm.
Patch: build/harness/patch_rubble.py (then edited by hand: the sources are the reference).

- **What it is:** oRubble and oRubbleSmall, a kind of particle (`DZ_RUBBLE`). A piece falls, 0.6 a step faster each step, and is gone when its point is in a solid. No bounce.
- **Where the pieces come from,** each at the place (or speed) the original's random numbers give, which the cart already drew and threw away:
  - **A solid or a push block:** one big piece and two small, within 8 pixels of its middle. Broken by the mattock or the boulder: all three. By a blast: the big one only, since a blast can break some 20 solids at once and there are 8 particles.
  - **The boulder in a blast:** three big and six small, as many as fit. The other particles make room, except the blast's flames.
  - **A jar:** three small ones at the drawn speeds. Whipped: three more that only drift sideways, as the original's whip event makes its own.
- **A full pool:** a solid's rubble takes only free places. A jar's replaces the oldest, as the bones do.
- **The smoke puff** of a broken jar or skull now comes at every break. Before, only a thrown one that landed had it, not one broken by a whip, a bullet or a blast.
- **Pictures:** two, drawn by hand (`RUBBLE_ART` in tools/area.py), 2 columns of window block $A0. Drawn in the terrain's own palettes: brown for bricks and jars, grey for blocks, traps, altars and the boulder. The original has three tints.
- **The boulder takes pieces too:** it is a solid, so the rubble of what it rolls through is mostly gone at once, as in the original.
- **Different here:** a piece off the screen falls on until it lands (the original's goes 32 pixels outside the view); webs don't catch pieces, nor do push blocks; the pieces of the blocks changed while a level is made aren't there.
- **Checked:** FINDINGS "The rubble". The full regression (fullreg_rub.txt, the next baseline): 443 results, none of the comparisons changed; late steps 32,347 -> 32,409 of 61,170. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it** (free): fixed 170, bank 0 86, bank 1 73, bank 2 92, bank 3 106, bank 4 53, bank 5 437, bank 6 139; block $A0 1 column, $E0 1, $80 8 of its safe 214.

### More room (2026-12-31): R9

Repeated code in banks 1, 3, 4 and the fixed bank made subroutines (`sb_`, `s3_`, `s4_`, `sf_`; build/harness/patch_r9.py), as R6 and R7 did. New in the patch: a run can call a routine that is
there already, and a routine that would end in JSR, RTS ends in JMP. Freed: bank 1 357 bytes, bank 4 115, bank 3 82, the fixed bank a few. The first version cost time (late steps 32,409 -> 32,838), so the busiest calls went back in line (patch_r9b.py, patch_barrow4.py; counted by subsites2.py and subcount2.lua): about 8 calls a step are left. The collisions' cell loops were never touched.

### Bomb arrows (2026-12-31)

Source: `bow_step`, `ba_press`, `bow_fire`, `ba_hand` in src/shopkeeper.asm (bank 3); `arrow_step`, `eal_ba`, `ba_draw` in src/mines.asm (bank 1); hooks in src/player.asm and src/enemies.asm.
Patches: build/harness/patch_barrow.py, patch_barrow2.py, patch_barrow3.py, patch_barrow4.py (the sources are the reference).

- **The controls:** hold button 2 till the bow is fully drawn (about 2 seconds), tap down: the arrow has a bomb on it. Let go to shoot. In the original it is the bomb key; here the bomb is down + button 2, and button 2 is held already, so down alone does it.
- **Only fully drawn:** while the bow is still being drawn the original makes the arrow a plain one again every step (oPlayer1 line 1746), so a tap then does nothing. The one exception, a tap in the very step button 2 is let go, works here too.
- **It needs a bomb but uses none up,** the original's quirk (line 1405 never takes one off). An arrow is used as always.
- **The fuse:** 80 steps (about 2.7 seconds) from the tap, in the bow and in flight together. It goes off in the hand if held too long, the player in it. A flying one goes off at its fuse's end, or on an enemy; one that hits the damsel is just gone.
- **Held in a shop** it angers the shopkeeper, as a bomb there does.
- **The picture:** the bomb's own two frames in turn over the arrow's tip, at any angle and in the bow. No art of its own.
- **State:** no new RAM. BOWN is 64 + the fuse with a bomb arrow in the bow (62 is fully drawn); in flight EAL1 is the fuse and ESPR 1 + the arrow's eighth (0: a plain arrow).
- **Different here:** the drawn bow can be put down (down + button 1 with button 2 still held), which the original's one attack key can't do. It shoots then, as a bow let go and put down does.
- **Also fixed:** stunned or dead with the bow drawn, it now shoots before the body moves (line 606); it shot after, 3 pixels on in the shop scene.
- **Checked:** FINDINGS "Bomb arrows". The full regression (fullreg_ba2.txt, the next baseline): 443 results as before (one run a step shorter) and 15 new ones; late steps 32,409 -> 32,817 of 61,170 (the same 432 runs; the time is R9's calls). Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it** (free): fixed 157 (the --prof cart has 9), bank 0 86, bank 1 214, bank 2 92, bank 3 25, bank 4 168, bank 5 437, bank 6 139; MARIA's columns as before.

### Pick-up signs (2026-12-31)

Source: `dz_got`, `dz_get`, `dzr_gt` in src/mines2.asm (bank 4: particles, kinds 11-14); called from `sk_got` and `id_sale` (src/shopkeeper.asm), `imb_sign` and `im_idcol` (src/items.asm). Art: `GET_ART` in tools/area.py. Patch: build/harness/patch_popups.py.

- **What shows:** BOMB, ROPE or ITEM over what was just picked up or bought, gold and white in turn, for 40 steps (the original's oItemsGet: sBombsGet, sRopeGet, sItemGet). Bombs for a bag or a box, ropes for a pile, ITEM for everything worn. A weapon has none, as in the original.
- **The idol's coin** (oBigCollect): a gold $ that rises a pixel a step for 30 steps when the idol is sold or carried onto the exit.
- **The look** is hand-drawn: halved to 160A's width the originals can't be read. The user chose the words stacked in two rows, and ITEM square (its I with serifs, every sign on a full box). The original's + is left out.
- **Eight columns, the last safe ones of window block $80** (206-213): one picture a sign, drawn in palette 0 (gold) and palette 5 (white). The dice did not have to be loaded by level after all.
- **Different here:** a sign is over his head (its foot 10 pixels above the thing's middle, give or take 2: the things' origins differ); the original's lies lower, across his hat. The flash is 13/16 of a frame a step for 0.8.
- **Room made in bank 4:** one maker for a single particle (`dz_one`) and for a slot's place (`dz_at`), used by the burning flames and the bomb's too.
- **Checked:** FINDINGS "Pick-up signs". The full regression (fullreg_pu.txt, the next baseline): 458 results as before and 6 new ones; late steps 33,693 -> 33,960 of 64,326 on the same 447 runs, nearly all of it in the scenes that pick something up (about 20 of the 40 steps a sign shows, in a scene near the limit: what any particle costs). Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it** (free): fixed 157 (the --prof cart has 9), bank 0 86, bank 1 214, bank 2 62, bank 3 10, bank 4 58, bank 5 437, bank 6 139; block $A0 1 column, $E0 1, $80 none of its safe 214.

### Falling push blocks fire arrow traps (W11, 2026-12-31)

- **The rule** (oArrowTrapTest's collision with oMoveableSolid): a block with a speed in the trap's line fires it, once. Pushing never gives a block a speed (moveTo sets its x), so only a falling one does.
- **Here:** `traps_coll` (src/mines.asm, bank 1) looks at each block's falling speed (BKV) before the enemies and things; a block asleep off the screen (bit 7) is left out. Patch: build/harness/patch_w11.py.
- **Checked:** FINDINGS "Blocks and arrow traps". The full regression (fullreg_w11.txt, the next baseline): 464 results as before (two runs end a step sooner, nothing in them differs) and 6 new ones; late steps 34,202 -> 34,496 of 64,766 on the same 453 runs, the look at the blocks in every level with a trap. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it:** bank 1 144 free (70 used); the rest as after the pick-up signs.

### Saving at the death (2026-12-31)

Source: `sv_tick`, `sk_win` in src/save.asm (bank 0), started by `rc_die` (src/scores.asm), called after the flip (src/game.asm). Patch: build/harness/patch_svd.py.

- **What:** the records (part 0: money, kills, saves, plays, deaths, the tunnel man's) go to the HSC or the SaveKey as soon as the player dies. Switched off at GAME OVER, they are kept.
  The extended stats are still saved when GAME OVER is left: the original writes those only when the game is closed.
- **How:** the SaveKey hangs on the RIOT's port, which should be used only while MARIA is idle, and a save takes some 20 ms of it. So it is a second program with a stack of its own ($01BA down):
  after each flip it goes on for 5 bytes on the wire (`SKWN`), then stops till the next one. Nothing shows: the picture, the sound and the falling body go on. An HSC is plain memory, done in one go.
- **How long:** 12 steps (0.4 s) on an empty SaveKey, 18 (0.6 s) with our records there, about 30 (1 s) if an older build made them (the statistics' four records first; now the first death puts this one first); about 3 more for each record of another game before ours. Left sooner, GAME OVER's end finishes it first, the screen off.
- **Switched off while it runs,** the SaveKey keeps its old records: it writes the whole record at the end, or nothing.
- **A step that ends inside the blank** gives it no turn (too little of the blank may be left).
- **RAM:** the save's bytes are at $47A0-$47D1 now, past the overlays' 160 at most (they were in the lists' RAM, which needs the screen off).
- **Cost:** 7 cycles a step in play. Only the real game saves, as before.
- **Checked:** FINDINGS "Saving at the death". The full regression (fullreg_svd.txt, the next baseline): 470 results, none changed; late steps 34,812 -> 34,826 of 65,432. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room after it** (free): fixed 151 (the --prof cart has 3), bank 0 18, the others as after W11.

### Kali's punishments (2026-12-31)

Source: src/ball.asm (bank 5, called with `b5_call`), `kdd_p` in src/kali.asm, `kb_hook` in src/player.asm.

- **What:** each altar destroyed is punished by how many were before (kaliPunish, KPUN, kept for the game): the first time the Kali head's six spiders (G3-6), the second the ball and chain, from the third the level goes dark and the ghost comes. Dark with the ghost there already: the spiders again.
- **The ball** (oBall) is a heavy thing (kind IK_BALL, slot type ET_BALL): it can be picked up, put down and thrown, hurts what it hits, and can't be carried out. From the second punishment on, every level starts with it at his feet.
  Within 24 pixels of him (between the two boxes) nothing holds. Further, it takes his speed if he moves away, swings back or slows; and he can't move away from it, or fall past it: he hangs and swings under it.
- **The chain:** four links, a quarter of the way apart, worked out as they are drawn: no slots, no state. The teleporter brings the ball along.
- **The dark** is the dark levels' own (src/dark.asm), switched on in the level; arrow traps don't glow in it (DKLV 2), as their lights are made with a dark level.
- **The level-complete room** (oBall2, oChain2; `kb_rst`, `kb_rs`): the ball stays till he is 36 pixels from it running, 34 standing, then is 24 behind him. The ball and its links are one picture for each distance, 18 of them (tools/roomart.py `ball_images`), put in MARIA's $5000 at the room's first step, so one header does.
  Light grey is palette 1's colour there, the tunnel man's blue (TNBC picks): with him in the room the ball and chain are in the wall's darker grey.
  The zone is the room's busiest: 416 of MARIA's 430 cycles a line, with 4-byte headers and the wall in three runs, not four.
- **RAM:** $47D2-$47D7 (BALLS, KDX, KDY, KDJ, KDN), $1D15 in the room (TNBC).
- **The altar's own step** is built since: "The altar that loses its floor" below.
- **Checked:** FINDINGS "Kali's punishments". The full regression (fullreg_ball.txt, the next baseline): the 470 results as before and 15 new ones (kb_, kr_); late steps 34,826 -> 34,887 of 65,432 on the same 459 runs. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room** (free): fixed 158, bank 0 7, bank 1 112, bank 2 51, bank 3 5, bank 4 54, bank 6 132, **bank 5 2,579**: the generator's room templates are packed by runs (5,440 bytes to 1,389), which paid for it all.
- **Tests:** SPL_KPUN=n sets kaliPunish at the start, SPL_BALLLOG=1 logs the ball; build/harness/kprun.py (the level), krrun.sh (the room).

### The altar that loses its floor (2027-01-01)

Source: `ka_find` and `ka_step` in src/ball.asm (bank 5), the hook in `lv_step` and `exal_f` in src/mines2.asm (bank 4).

- **What:** an altar with no floor is destroyed and defiled, with the next punishment (oSacAltarLeft's step event). Each half looks at the one point (x, y + 16) under its own left edge, and only while it is in view: its x past the view's x - 20 and short of its x + 324, its y past the view's y - 20 and short of its y + 244. One half going takes the other.
- **When:** on the step after the floor went, or, out of view, on the step it comes into view.
- **How:** `ka_find` notes the altar's cell at the level's start from Kali's head (KALTC, KALTR; 0 none). `lv_step` calls `ka_step` only while there is one, so other levels pay 7 cycles a step. It looks at the two floor cells in the logic map, and goes no further while both are there.
  A push block or the boulder there counts as a floor: about one altar in fifty is made on a push block. All the level's push blocks are looked through, not only those near the player (`pts_abs`). The destroying is the blast's own (`ex_solid`, `ex_altar`), then the same caches are cleared as after a blast.
- **What it makes waits a step:** after a blast the ball or the ghost moves from the next step because that step's moves are over. This is before them, so both are marked as just made (the ball's state bit 7, GHE bit 7).
- **RAM:** $47D8, $47D9 (KALTC, KALTR).
- **Tests:** build/harness/alrun.sh (the floor dug out, one scene a punishment), almv.sh (the player moved away as the brick goes: mvtwin.py, mvcart.lua). alpb.sh (altars made on a push block). Fourteen of them are in the full regression (al_, mv_, pb_).
- **Checked:** FINDINGS "The altar that loses its floor". The full regression (fullreg_altar2.txt, the next baseline): the 485 results as before and 14 new ones; late steps 37,990 -> 38,098 of 69,455 on the same 474 runs. Ten kinds of cart; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **The test carts** pack the characters' map too now (MAPSRC, MAPPG): three of the regression's 71 levels had gone over in bank 5; the tightest measured has 472 bytes free.
- **Room** (free): bank 2 46, bank 4 40, bank 5 2,205; the others as after the punishments.

### The speed run (2027-01-01)

No change in behaviour: the same steps in fewer cycles, in the room the banks had. Files: every src/*.asm of the play loop (game, blocks, enemies, player, mines, mines2, skeleton, items, things, sound).

- **Result:** on 160 generated levels (1 to 4, 150 steps each, the same random keys; bench cart against bench cart) a step takes 8,755 cycles less: mean 49,244 -> 40,720, median 45,090 -> 35,457. Late steps 14.8% -> 5.9% (level 3, the worst, 21.2% -> 9.7%). With many bombs and ropes thrown, 37.7% -> 25.0% on 64 levels. A very crowded level stays slow (FINDINGS).
- **Loops over the slots, blocks and treasures:** the count comes first (`INX / CPX / BCS`), the cheapest and likeliest rejects branch straight back to it, and the slot's number is stored only for those that pass.
- **The cell of a 16-bit place** (`cell_of`, `col_h`, `tr_check` ..): the two nibbles are swapped in with `LDA lo / EOR hi / AND #$F0 / EOR hi`, then four rotates (`ASL / ADC #$80 / ROL`, twice).
- **Drawing** (`spr_emit`, `en_draw`, `blk_draw`): y is tested before x and before the picture is chosen. (R - 1) * 16 is worked out once a step (CYML, CYMH) and not for each sprite. `spr_x` is a second entry for a caller that has D already.
- **The view and reach tests** are in place of calls: `blk_near`, `blk_gravity`, `en_nearv`, `im_check` (`im_next`'s step in place too), `tr_check`.
- **`nb_fill`** (the nine cells about a thing) sets one row pointer and steps on by 42. The row above the level has a base of its own (NBTL), since the row table has none before row 0.
- **The player** (`pl_cells`, `pl_flags`): the cells come from the nibbles, and the flags are read row by row. `mul88` shifts right.
- **The explosions' tests** run only when there may be one: EXPF is set where a slot becomes an explosion and by `lv_step`'s loop, which also clears it.
- **Boxes:** the enemies' box tests are unsigned, so EBX0..EBY1 must be 0 to 127; the build asserts it.
- **`snd_fill`'s** two copies are unrolled.
- **RAM:** $47DA, $47DB (CYML, CYMH), $47DC (EXPF). NEN's scratch ERX0..ERY1 ($1FCC-$1FCF) is used by `blk_near` and `blk_gravity` too.
- **Checked:** no level of the 160 differs in state or picture at any step; FINDINGS "The speed run" has the edge tests. The full regression (fullreg_opt3.txt, the next baseline): 499 results, 415 the same and 84 that only run a step longer (the cart is faster); late steps 39,550 -> 23,750 of 71,826 on the same 488 runs. Ten kinds of cart, four tight fixed levels; the loop test on three seeds, no warnings. Not yet tried on the Pocket.
- **Room** (free): the fixed bank 236 (158 before), bank 0 7, bank 1 65 (112), bank 2 19 (46), bank 3 5, bank 4 41 (40), bank 5 2,205.
- **Measuring again:** FINDINGS "The speed run".
