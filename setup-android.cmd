@echo off
setlocal DisableDelayedExpansion
if not defined ANDROID_HOME if defined ANDROID_SDK_ROOT set "ANDROID_HOME=%ANDROID_SDK_ROOT%"
if not defined ANDROID_HOME set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"

rem Pin the Gradle launcher and its daemon to the same Java 8 JDK.
set "BUILD_JDK=%JAVA8_HOME%"
if not defined BUILD_JDK set "BUILD_JDK=%JAVA_HOME%"
if not defined BUILD_JDK for %%J in (javac.exe) do if not "%%~$PATH:J"=="" for %%D in ("%%~dp$PATH:J..") do set "BUILD_JDK=%%~fD"
if not defined BUILD_JDK goto bad_jdk
if not exist "%BUILD_JDK%\bin\java.exe" goto bad_jdk
if not exist "%BUILD_JDK%\bin\javac.exe" goto bad_jdk
"%BUILD_JDK%\bin\javac.exe" -version 2>&1 | findstr /L /B /C:"javac 1.8." >nul
if errorlevel 1 goto bad_jdk
echo Gradle JDK: "%BUILD_JDK%"
echo Android SDK: "%ANDROID_HOME%"

rem A complete SDK works offline, even without an installed sdkmanager.
call :check_components
if not errorlevel 1 goto ready
if /i "%~1"=="--check" goto missing

rem Modern Android SDK tools use a separate JVM during installation only.
if not defined SDKMANAGER_JAVA_HOME if exist "%ProgramFiles%\Android\Android Studio\jbr\bin\java.exe" set "SDKMANAGER_JAVA_HOME=%ProgramFiles%\Android\Android Studio\jbr"
if defined SDKMANAGER_JAVA_HOME set "JAVA_HOME=%SDKMANAGER_JAVA_HOME%"
if defined JAVA_HOME set "PATH=%JAVA_HOME%\bin;%PATH%"
if defined JAVA_HOME if not exist "%JAVA_HOME%\bin\java.exe" goto sdk_java_error
where java.exe >nul 2>nul || goto sdk_java_error
java.exe -version 2>&1 | findstr /L /C:"1.8.0_" >nul
if not errorlevel 1 goto sdk_java_error
set "SDKMANAGER=%ANDROID_HOME%\cmdline-tools\latest\bin\sdkmanager.bat"
if exist "%SDKMANAGER%" goto install
for /d %%D in ("%ANDROID_HOME%\cmdline-tools\*") do if exist "%%~fD\bin\sdkmanager.bat" set "SDKMANAGER=%%~fD\bin\sdkmanager.bat"
if exist "%SDKMANAGER%" goto install
echo Installing Google's Android command-line tools in "%ANDROID_HOME%\cmdline-tools\12.0"...
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()); $null = New-Item -Path $tmp -ItemType Directory; try { $archive = Join-Path $tmp 'tools.zip'; (New-Object Net.WebClient).DownloadFile('https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip', $archive); if ((Get-FileHash -Algorithm SHA1 -Path $archive).Hash -ne '3d2917302740f476999a091bc5558837c7a863c5') { throw 'Android command-line tools checksum mismatch.' }; Expand-Archive -LiteralPath $archive -DestinationPath $tmp; $parent = Join-Path $env:ANDROID_HOME 'cmdline-tools'; $null = New-Item -Path $parent -ItemType Directory -Force; $dest = Join-Path $parent '12.0'; if (Test-Path $dest) { throw ('An incomplete install already exists at ' + $dest + '. Repair it in SDK Manager or choose a different ANDROID_HOME.') }; Move-Item -LiteralPath (Join-Path $tmp 'cmdline-tools') -Destination $dest } finally { Remove-Item -LiteralPath $tmp -Recurse -Force }"
if errorlevel 1 exit /b 1
set "SDKMANAGER=%ANDROID_HOME%\cmdline-tools\12.0\bin\sdkmanager.bat"
:install
call "%SDKMANAGER%" "--sdk_root=%ANDROID_HOME%" --include_obsolete "platform-tools" "platforms;android-29" "build-tools;30.0.3" "cmake;3.10.2.4988404" "ndk;19.0.5232133"
if errorlevel 1 exit /b 1
call :check_components
if errorlevel 1 goto missing

:ready
if /i "%~1"=="--check" (
    endlocal & set "JAVA_HOME=%BUILD_JDK%" & set "ANDROID_HOME=%ANDROID_HOME%" & set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
    exit /b 0
)
echo Android SDK setup complete. Enable USB debugging on your phone and run run-android.cmd.
exit /b 0

:check_components
for %%F in ("platform-tools\adb.exe" "platforms\android-29\android.jar" "build-tools\30.0.3\aapt2.exe" "cmake\3.10.2.4988404\bin\cmake.exe" "cmake\3.10.2.4988404\bin\ninja.exe" "ndk\19.0.5232133\source.properties") do (
    if not exist "%ANDROID_HOME%\%%~F" (
        set "MISSING=%%~F"
        exit /b 1
    )
)
exit /b 0

:missing
echo Missing SDK component: %MISSING%. Run setup-android.cmd and accept the SDK licenses.
exit /b 1

:bad_jdk
echo Set JAVA8_HOME or JAVA_HOME to a 64-bit JDK 8 folder containing bin\javac.exe.
exit /b 1

:sdk_java_error
echo Use Android Studio's SDK Manager or set SDKMANAGER_JAVA_HOME to a JDK 17+ folder to install missing SDK packages.
echo Keep JAVA8_HOME set to the JDK 8 folder for Gradle.
exit /b 1
