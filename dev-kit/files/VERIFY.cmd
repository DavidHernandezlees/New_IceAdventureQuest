@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" verify "%~1"
exit /b %ERRORLEVEL%
