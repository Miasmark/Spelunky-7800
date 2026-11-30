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
| `src/` | the cartridge's 6502 code: the frame builder and scrolling (`game.asm`), the player (`player.asm`), push blocks (`blocks.asm`), the enemies' shared code (`enemies.asm`), the Mines' enemies (`mines.asm`, bank 1), the level generator (`gen.asm`, bank 5) and its test cart (`gentest.asm`) |
| `tools/` | Python tools: the original's project read and run (`gmk_dump.py`, `gml.py`, `gmrun.py`, `levelgen.py`), the cartridge's builder (`stbuild.py`), and the checks against the original (`playertwin.py`/`playercmp.py`, `gentwin.py`/`gencmp.py`) |
| `docs/` | the design and the findings, as they were made: `FEASIBILITY.md`, `BUDGET.md`, `SCROLLTEST.md`, `GAME.md`, `AREAS.md`, `LEVELGEN.md`, `FINDINGS.md` |

How it is checked: the original's GML runs in a Python model of GameMaker 8
(`tools/gmrun.py`), and the cartridge, running in MAME, is compared with it step by step
(the player and the enemies) and call by call (the level generator, on a shared random
generator).

Where it stands:
- the scrolling cave and the player match the original step for step;
- push blocks, the snake, the spiders and the bat match, as do the stomp, the hurt,
  the stun and death;
- the level generator builds whole Mines levels on the cartridge exactly as the
  original's generator does, in about 1.5 seconds.

The rest of the game, sound, and the title with the notice above are still to come.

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
  and runs it);
- `python -I tools/gencmp.py --level 1 --seeds 20` checks the level generator against
  the original's.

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
