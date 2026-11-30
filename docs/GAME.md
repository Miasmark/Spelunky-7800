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
  and is gone on landing.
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
| 2-6 | free (the other areas) | zeros |
| 7 (fixed) | code: the frame, the player, push blocks, the enemies' shared routines, and a few hand-written tables (13,133 bytes on 2026-11-30, about 3.1K free below $FF80) | the sprites ($C0, $E0 blocks) |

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
