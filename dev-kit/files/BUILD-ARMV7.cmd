@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" armeabi-v7a "%~1"
exit /b %ERRORLEVEL%
