@echo off
setlocal DisableDelayedExpansion
call "%~dp0offline.cmd" arm64-v8a "%~1"
exit /b %ERRORLEVEL%
