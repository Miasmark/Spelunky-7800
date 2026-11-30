@echo off
setlocal
title Spelunky 7800
rem ---------------------------------------------------------------------------
rem  Build the game (docs/GAME.md) and play it in MAME's Atari fork, in a window.
rem  The stick runs and looks up; the button jumps (hold it for a higher jump).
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
