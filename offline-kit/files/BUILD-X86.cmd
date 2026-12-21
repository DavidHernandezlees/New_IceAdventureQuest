@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" build "%~1"
exit /b %ERRORLEVEL%
