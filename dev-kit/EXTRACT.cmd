@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
if not exist "IAQDev.7z" goto incomplete
if not exist "extractor\7z.exe" goto incomplete
if not exist "extractor\7z.dll" goto incomplete
echo Extract the offline kit to a short writable location, e.g. C:\IAQDev.
echo The password is in your chat. Typed characters will be hidden.
set "DEST=%SystemDrive%\"
set /p "DEST=Parent folder (press Enter for %SystemDrive%\): "
if exist "%DEST%\IAQDev" (
    echo An IAQDev folder already exists there. Choose another parent folder.
    pause
    exit /b 1
)
"extractor\7z.exe" x "IAQDev.7z" "-o%DEST%\." -aos
if errorlevel 1 (
    echo Extraction failed. Check your password and free disk space.
    pause
    exit /b 1
)
echo Success. Open the IAQDev folder and run VERIFY.cmd, then EDIT.cmd.
start "" explorer.exe "%DEST%\IAQDev"
pause
exit /b 0
:incomplete
echo Extract the entire download ZIP first, then run this command from the extracted folder.
pause
exit /b 1
