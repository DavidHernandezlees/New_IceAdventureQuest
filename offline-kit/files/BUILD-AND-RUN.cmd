@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" run "%~1"
exit /b %ERRORLEVEL%
