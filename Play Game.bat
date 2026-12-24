@echo off
setlocal
title Spelunky 7800
rem ---------------------------------------------------------------------------
rem  Build the game (docs/GAME.md) and play it in MAME's Atari fork, in a window.
rem  Press a button at the title: the cart makes a new level (about 2 seconds of
rem  black screen). The stick runs and climbs; button 1 jumps (hold it for a higher
rem  jump), button 2 whips (held: run). Down + button 2: a bomb; up + button 2: a rope,
rem  or open a chest. Ducking + button 1 picks up and puts down; button 2 throws.
rem  Up at the exit: the next level. Dead: a button, the high scores; again, the title.
rem  SELECT at the title: the high scores.
rem  Esc quits. For the Pocket, copy build\game-signed.a78 to its 7800 folder.
rem ---------------------------------------------------------------------------
cd /d "%~dp0"
if not defined MAME set "MAME=%USERPROFILE%\Documents\mame-fork\a78.exe"
python -I tools\stbuild.py --game
if errorlevel 1 goto :failed
"%MAME%" a7800 -cart "build\game.a78" -bios skip -skip_gameinfo -window
exit /b 0
:failed
echo The build failed: see the message above.
pause
exit /b 1
