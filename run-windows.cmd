@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0" || exit /b 1

rem Prefer the standalone VS 2015 installation. Keep VS 2022 builds separate.
set "VS=%~1"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not defined VS if defined VS140COMNTOOLS set "VS=2015"
if not defined VS if exist "%ProgramFiles(x86)%\Microsoft Visual Studio 14.0\VC\bin\cl.exe" set "VS=2015"
if not defined VS if exist "%VSWHERE%" set "VS=2022"
if not defined VS set "VS=2015"
set "CMAKE=cmake.exe"
if defined IAQ_CMAKE set "CMAKE=%IAQ_CMAKE%"
if "%VS%"=="2015" goto vs2015
if "%VS%"=="2022" goto vs2022
echo Usage: run-windows.cmd [2015^|2022] [--build-only]
exit /b 1

:vs2015
set "GENERATOR=Visual Studio 14 2015"
set "BUILD=build-vs2015"
if defined IAQ_CMAKE goto configure
if not defined ANDROID_HOME set "ANDROID_HOME=%ANDROID_SDK_ROOT%"
if not defined ANDROID_HOME set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "SDK_CMAKE=%ANDROID_HOME%\cmake\3.10.2.4988404\bin\cmake.exe"
if exist "%SDK_CMAKE%" set "CMAKE=%SDK_CMAKE%"
goto configure

:vs2022
set "GENERATOR=Visual Studio 17 2022"
set "BUILD=build-win32"
if defined IAQ_CMAKE goto configure
if exist "%VSWHERE%" for /f "usebackq delims=" %%D in (`"%VSWHERE%" -latest -products * -version "[17.0,18.0)" -requires Microsoft.VisualStudio.Component.VC.CMake.Project -property installationPath`) do set "CMAKE=%%D\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe"

:configure
"%CMAKE%" --help 2>nul | findstr /C:"%GENERATOR%" >nul
if errorlevel 1 (
    echo Could not find CMake with the %GENERATOR% generator.
    echo Set IAQ_CMAKE to the full path of a compatible desktop cmake.exe.
    exit /b 1
)
rem CMake 3.10.2 predates -S/-B and --parallel.
if not exist "%BUILD%\" mkdir "%BUILD%"
pushd "%BUILD%" || exit /b 1
"%CMAKE%" -G "%GENERATOR%" -A Win32 ..
if errorlevel 1 goto failed
"%CMAKE%" --build . --config Release
if errorlevel 1 goto failed
popd
if /i "%~2"=="--build-only" exit /b 0
start "" "%CD%\%BUILD%\bin\IceAdventureQuest\Release\IceAdventureQuest.exe"
exit /b %errorlevel%

:failed
popd
exit /b 1
