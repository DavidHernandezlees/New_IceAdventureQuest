@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0"
set "KIT=%CD%"
set "JAVA_HOME=%KIT%\jdk8"
set "JAVA8_HOME=%JAVA_HOME%"
set "SDKMANAGER_JAVA_HOME=%KIT%\jdk17"
set "ANDROID_HOME=%KIT%\sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
set "GRADLE_USER_HOME=%KIT%\gradle-home"
set "ANDROID_SDK_HOME=%KIT%\state"
set "ANDROID_USER_HOME=%KIT%\state\.android"
set "PATH=%JAVA_HOME%\bin;%KIT%\python;%KIT%\git\cmd;%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\cmake\3.10.2.4988404\bin;%ANDROID_HOME%\build-tools\30.0.3;%PATH%"
set "PYTHONHOME="
set "PYTHONPATH="
if /i "%~1"=="shell" (
    cd project
    "%COMSPEC%" /d /k
    exit /b
)
if /i "%~1"=="house" (
    "%KIT%\python\python.exe" -B "%KIT%\project\tools\house\editor.py" "%KIT%\project"
    if errorlevel 1 pause
    exit /b
)
start "" "%KIT%\editor\Code.exe" "%KIT%\project"
