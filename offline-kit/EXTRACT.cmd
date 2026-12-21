@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
if not exist "IAQ.7z" goto incomplete
if not exist "extractor\7z.exe" goto incomplete
if not exist "extractor\7z.dll" goto incomplete
echo Extract the offline kit to a short writable location, e.g. C:\IAQ.
echo The password is in your chat. Typed characters will be hidden.
set "DEST=%SystemDrive%\"
set /p "DEST=Parent folder (press Enter for %SystemDrive%\): "
if exist "%DEST%\IAQ" (
    echo An IAQ folder already exists there. Choose another parent folder.
    pause
    exit /b 1
)
"extractor\7z.exe" x "IAQ.7z" "-o%DEST%\." -aos
if errorlevel 1 (
    echo Extraction failed. Check your password and free disk space.
    pause
    exit /b 1
)
echo Success. Open the IAQ folder and run PLAY.cmd.
start "" explorer.exe "%DEST%\IAQ"
pause
exit /b 0
:incomplete
echo Extract the entire download ZIP first, then run this command from the extracted folder.
pause
exit /b 1
