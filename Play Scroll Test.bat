@echo off
setlocal
title Spelunky 7800 scroll test
rem ---------------------------------------------------------------------------
rem  Play the scroll test (docs/SCROLLTEST.md) in MAME's Atari fork, in a window.
rem  Builds it first if build\scrolltest.a78 is missing.
rem  The stick scrolls; hold the button to scroll faster. Esc quits.
rem  For the Pocket, copy build\scrolltest-signed.a78 to its 7800 folder.
rem ---------------------------------------------------------------------------
cd /d "%~dp0"
if not defined MAME set "MAME=%USERPROFILE%\Documents\mame-fork\a78.exe"
if not exist "build\scrolltest.a78" python -I tools\stbuild.py
if errorlevel 1 goto :failed
"%MAME%" a7800 -cart "build\scrolltest.a78" -bios skip -skip_gameinfo -window
exit /b 0
:failed
echo The build failed: see the message above.
pause
exit /b 1
