# Spelunky 7800

An unofficial, cut-down port of **Spelunky Classic** (v1.1, 2009) to the **Atari 7800**,
for a BankSet cartridge (2 x 128K, bank RAM, POKEY). This is a fan **mod**, not an
official version of Spelunky, and is not affiliated with or endorsed by Derek Yu or
Mossmouth.

> **Spelunky** Copyright (c) 2008, 2009 Derek Yu and Mossmouth, LLC.
> Used under the Spelunky User License v1.1b (`COPYING.txt`).

It is a work in progress. No playable release exists yet, and no built cartridge is
kept in this repository.

## What's here

| folder | what |
|---|---|
| `src/` | the cartridge's 6502 code: the frame builder and scrolling (`game.asm`), the player (`player.asm`), push blocks (`blocks.asm`), the enemies' shared code (`enemies.asm`), the Mines' enemies (`mines.asm`, `mines2.asm`), the title and a level's start (`shell.asm`), things, items and treasure (`things.asm`, `items.asm`, `treasure.asm`), sound (`sound.asm`, with the converted `music.asm`, `drums.asm`, `sfx.asm`), the level generator (`gen.asm`) and the level builder (`levelbuild.asm`), with their test carts (`gentest.asm`, `lbtest.asm`) |
| `tools/` | Python tools: the original's project read and run (`gmk_dump.py`, `gml.py`, `gmrun.py`, `levelgen.py`), the cartridge's builder (`stbuild.py`), the level builder's model (`levelbuild.py`), an area's fixed art (`area.py`), the sound's converters (`sfxconv.py`, `drumconv.py`), and the checks against the original (`playertwin.py`/`playercmp.py`, `gentwin.py`/`gencmp.py`) |
| `docs/` | the design and the findings, as they were made: `FEASIBILITY.md`, `BUDGET.md`, `SCROLLTEST.md`, `GAME.md`, `AREAS.md`, `LEVELGEN.md`, `FINDINGS.md` |

How it is checked: the original's GML runs in a Python model of GameMaker 8
(`tools/gmrun.py`), and the cartridge, running in MAME, is compared with it step by step
(the player and the enemies) and call by call (the level generator, on a shared random
generator).

Where it stands (the Mines, levels 1-4):
- the scrolling cave and the player match the original step for step: running, jumping,
  ladders, the whip, bombs, ropes, carrying and throwing items;
- push blocks, the snake, the spiders, the giant spider, the bat, the caveman, the
  scarab, spikes, arrow traps and webs match, as do the stomp, the hurt, the stun and
  death;
- treasure, crates, chests, the locked chest and its key;
- the level generator builds whole Mines levels on the cartridge exactly as the
  original's generator does, in about 1.5 seconds, and the cartridge's level builder
  turns them into the game's level in about 0.45 seconds more: the game starts in a
  new level each time;
- sound: the Mines' music and the title theme on POKEY, drums and effects on the TIA.

- the damsel, the shops and their shopkeeper, the dice house and the kissing parlour, the
  idol and its boulder, Kali's altar, the ghost, dark levels, the equipment;
- the level-complete room, the tunnel man, the high scores (kept on a High Score Cart, a
  SaveKey or an AtariVox).

The game opens on a title with the notice above, and runs from level to level. Still to
come in the Mines: some details; then the other areas.

## Building

You need:
- **The original's source**, `spelunky_1_1_src.zip` (Derek Yu's 2009 release, under
  the Spelunky User License). Unpack it into `build/source/`, then dump it:
  `python -I tools/gmk_dump.py build/source/spelunky.gmk build/gmk`.
- **[a7800-toolkit](https://github.com/Miasmark/a7800-toolkit)**, checked out beside
  this folder (its assembler: `../a7800-toolkit/tools/asm.py`).
- **Python 3.10+**, with `numpy` and `Pillow`.
- **To run it:** [mame-Atari8bit7800](https://github.com/Miasmark/mame-Atari8bit7800),
  a MAME fork that runs BankSet carts. Set the `MAME` variable to its `a78.exe`, or put
  it at `~/Documents/mame-fork/a78.exe`.

Then:
- `python -I tools/stbuild.py --game` builds `build/game.a78` (`Play Game.bat` builds
  and runs it). It opens on a title with the notice above; press a button to start:
  the cart makes its level from that moment, in about 2 seconds of black screen. Button
  1 jumps, button 2 whips (`Play Game.bat` lists the rest). Take the exit (up at the
  door) for the next level; after dying, a button shows the high scores
  (SELECT does on the title), another goes back to the title. SELECT there shows two pages of statistics; RESET pressed twice clears it all. All of it is saved to a
  High Score Cart, or to a SaveKey or AtariVox in port 2, as the score screen comes up. `--measure` shows the spare CPU cycles in the HUD instead (hex);
- `python -I tools/gencmp.py --level 1 --seeds 20` checks the level generator against
  the original's, and `python -I tools/lbcmp.py --level 1 --seeds 10` the level builder
  against its model;
- `python -I tools/levelbuild.py` checks the level builder's model against the original's
  levels, and `tools/playercmp.py` the game against the original, step by step (on the
  original's levels: `stbuild.py --game --fixed`).

## Licence

- Everything here except `tools/` ports or describes Spelunky's game and source, so it
  is a covered work under the **Spelunky User License v1.1b** (`COPYING.txt`):
  - free to modify and share;
  - never to be sold;
  - the copyright notice above kept, and shown at the start of the game;
  - always presented as a mod, never as the official game.
- `tools/` holds no Spelunky source (it reads your own copy at build time). It is under
  the **MIT License**, `tools/LICENSE`.

Credits: `CREDITS.md`.
