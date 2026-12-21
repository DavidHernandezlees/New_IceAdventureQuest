@echo off
setlocal DisableDelayedExpansion
pushd "%~dp0" || exit /b 1
set "KIT=%CD%"
set "JAVA_HOME=%KIT%\jdk8"
set "JAVA8_HOME=%JAVA_HOME%"
set "ANDROID_HOME=%KIT%\sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
set "GRADLE_USER_HOME=%KIT%\gradle-home"
set "ANDROID_SDK_HOME=%KIT%\state"
set "ANDROID_USER_HOME=%KIT%\state\.android"
if not exist "%ANDROID_USER_HOME%\" mkdir "%ANDROID_USER_HOME%" || exit /b 1
set "CMAKE_BIN=%ANDROID_HOME%\cmake\3.10.2.4988404\bin"
set "ADB=%ANDROID_HOME%\platform-tools\adb.exe"
set "NDK=%ANDROID_HOME%\ndk\19.0.5232133"
for %%V in (ANDROID_NDK_HOME ANDROID_NDK_ROOT NDK_HOME GRADLE_HOME GRADLE_OPTS JAVA_OPTS _JAVA_OPTIONS JAVA_TOOL_OPTIONS) do set "%%V="
set "PATH=%JAVA_HOME%\bin;%CMAKE_BIN%;%ANDROID_HOME%\platform-tools;%KIT%\python;%KIT%\git\cmd;%PATH%"
call :dispatch "%~1"
set "RC=%ERRORLEVEL%"
popd
if not "%RC%"=="0" echo Stopped. Check the message above.
if /i not "%~2"=="--no-pause" if not defined CI pause
exit /b %RC%

:dispatch
cd project || exit /b 1
call setup-android.cmd --check || exit /b 1
set "CACHED="
for /d %%D in ("%GRADLE_USER_HOME%\wrapper\dists\gradle-6.7.1-bin\*") do (
    if exist "%%D\gradle-6.7.1-bin.zip.ok" if exist "%%D\gradle-6.7.1\bin\gradle.bat" set "CACHED=1"
)
if not defined CACHED goto missing
if not exist "%GRADLE_USER_HOME%\caches\modules-2\files-2.1\" goto missing
if /i "%~1"=="run" goto run
if /i "%~1"=="arm64-v8a" goto build
if /i "%~1"=="armeabi-v7a" goto build

:verify
echo Checking JDK 8, Android SDK 29, CMake, Ninja, NDK and ADB...
"%JAVA_HOME%\bin\java.exe" -version || exit /b 1
"%CMAKE_BIN%\cmake.exe" --version || exit /b 1
"%CMAKE_BIN%\ninja.exe" --version || exit /b 1
findstr /L /C:"19.0.5232133" "%NDK%\source.properties" || goto missing
"%NDK%\toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe" --version || exit /b 1
"%ADB%" version || exit /b 1
if exist "%KIT%\ready\app-debug.apk" call :check_pair
if errorlevel 1 exit /b 1
echo Checking Gradle and Android libraries offline...
call gradlew.bat --offline --no-daemon --max-workers=2 "-Dorg.gradle.java.home=%JAVA_HOME%" -PgameAbi=arm64-v8a :app:checkDebugAarMetadata || exit /b 1
echo Checks passed. Use BUILD-ARM64.cmd or BUILD-ARMV7.cmd to build, or BUILD-AND-RUN.cmd for a connected phone.
exit /b 0

:build
call gradlew.bat --offline --no-daemon --max-workers=2 "-Dorg.gradle.java.home=%JAVA_HOME%" "-PgameAbi=%~1" :app:assembleDebug || exit /b 1
echo APK and game data are under "%CD%\proj.android\app\build\outputs".
exit /b 0

:run
findstr /L /C:"gradlew.bat --offline" run-android.cmd >nul || goto missing
call run-android.cmd
exit /b %ERRORLEVEL%

:check_pair
set "APP_ID=com.iceadventurequest.frosttrail"
set "OBB=main.28.%APP_ID%.obb"
set "APK=%KIT%\ready\app-debug.apk"
set "OBB_FILE=%KIT%\ready\%OBB%"
echo Checking the optional APK and matching game data...
powershell.exe -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem;" ^
  "$zip=[IO.Compression.ZipFile]::OpenRead($env:APK); try {" ^
  "  if (!$zip.GetEntry('lib/arm64-v8a/libiaqgame.so') -and !$zip.GetEntry('lib/armeabi-v7a/libiaqgame.so')) {throw 'This APK has no ARM game library.'};" ^
  "  $entry=$zip.GetEntry('assets/game-obb.properties'); if (!$entry) {throw 'Missing APK expansion manifest.'};" ^
  "  $r=[IO.StreamReader]::new($entry.Open()); try { $m=ConvertFrom-StringData $r.ReadToEnd() } finally { $r.Dispose() }" ^
  "} finally { $zip.Dispose() };" ^
  "$data=Get-Item -LiteralPath $env:OBB_FILE;" ^
  "$sha=[Security.Cryptography.SHA256]::Create(); $file=$data.OpenRead();" ^
  "try {$hash=[BitConverter]::ToString($sha.ComputeHash($file)).Replace('-','')} finally {$file.Dispose(); $sha.Dispose()};" ^
  "if ($m.name -cne $data.Name -or [long]$m.size -ne $data.Length -or $m.sha256 -ne $hash) {throw 'APK and OBB do not match. Extract both files again.'}"
exit /b %ERRORLEVEL%

:missing
echo Required offline files are missing or outdated. Extract the complete kit to a short local folder.
exit /b 1
