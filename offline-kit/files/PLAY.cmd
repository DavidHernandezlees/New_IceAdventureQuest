@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0" || exit /b 1
rem PLAY.cmd                 Open the installed game, or install the ready build.
rem PLAY.cmd build           Build and install your current game source offline.
rem PLAY.cmd check           Create the AVD configuration and confirm discovery only.
rem PLAY.cmd software        Very slow CPU and graphics fallback. Close IAQ29 first.
rem PLAY.cmd build software  Rebuild and use the software fallback.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0emulator.ps1" %*
set "result=%errorlevel%"
if /i "%~1"=="check" exit /b %result%
if not "%result%"=="0" pause
exit /b %result%
