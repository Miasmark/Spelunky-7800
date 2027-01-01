# Credits

## Licensed

- **Spelunky** (v1.1 source, 2009), Copyright (c) 2008, 2009 Derek Yu and Mossmouth, LLC.
  Used under the Spelunky User License v1.1b (`COPYING.txt`): free to modify and share,
  not to be sold, notice shown at the start, marked as a mod. Game design, level templates
  and generator, the sprites this port's art is redrawn from, and the small font
  (`sFontSmall`) the title is written in.
  - The original credits the Basic Platform Engine (Martin Piecyk), Super Sound System
    (tsg1zzn) and View-Scaling Scripts (ChevyRay). Their scripts are in the source; none
    is ported yet.
- **Spelunky's music and sound effects**, from the game's own release (`spelunky_1_1.zip`,
  the same licence). Only POKEY conversions are in this repository; the OGG and WAV files
  are not.
  - The music is by George Buzinkai and Jonathan Perry. `src/music.asm` holds two songs,
    converted with the toolkit's `pokeymusic.py` (`sound/music.json`); neither MIDI is in
    the repository.
    - The Mines' "Cave" theme (three POKEY voices) is arranged from a MIDI transcription
      by opaopa (as its track names give it).
    - The title theme (four POKEY voices, drums on the TIA) is arranged from a MIDI score
      of it for concert orchestra ("spelunky-classic-title-theme-for-concert-orchestra";
      the file doesn't name its arranger): its melody, oboe, harp, horn and drum parts,
      without its lead-in and ending (`build/harness/titlearr4.py`).
    - Tim Day's "Spelunky Classic FM" remix was listened to while arranging the title
      theme; nothing of it is in the port.
  - The drums (`src/drums.asm`, TIA) are timed from the two MIDIs' drum parts by
    `tools/drumconv.py`; their sounds are made for the port.
  - The sound effects were made in Dr. Petter's SFXR (the original's readme).
    `src/sfx.asm` is measured from them, a POKEY frame per video frame, by
    `tools/sfxconv.py`.

## Made for the port

- The level-complete screen's icons redrawn by hand for the 7800's 320C mode after the
  original's sprites (`tools/icons320.py`: the gems, the gold chunk and nugget, the damsel,
  the shopkeeper, the giant spider). The designs are the original's, under its licence.
- The transition room's people touched up by hand for the same mode (`tools/icons320.py`: the
  player's colours, the damsel and the heart redrawn), after the original's sprites; its
  bricks, wall and doors are converted from the original's by `tools/roomart.py`. The tunnel man
  there is redrawn after `sTunnelManLeft` (`tools/roomart.py`, `TUNNELMAN`); his words are the original's.
- The rubble's two pieces drawn by hand (`tools/area.py`, `RUBBLE_ART`), after the original's
  `sRubble` and `sRubbleSmall`.
- Kali's ball and the chain's links drawn by hand in the levels (`tools/area.py`, `BALL_ART`), after
  the original's `sBall` and `sChain`; converted from them in the transition room (`tools/roomart.py`).
- The status row's small equipment icons drawn by hand (`tools/area.py`, `HUD_SMALL`), after the
  original's sprites.
- The drum sounds (hat, open hat, snare, kick, kick and snare together; the
  `DRUMS` tables in `tools/sfxconv.py`).
