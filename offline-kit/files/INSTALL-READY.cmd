@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" install "%~1"
exit /b %ERRORLEVEL%
