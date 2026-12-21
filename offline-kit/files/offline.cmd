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
set "PATH=%JAVA_HOME%\bin;%CMAKE_BIN%;%ANDROID_HOME%\platform-tools;%PATH%"
call :dispatch "%~1"
set "RC=%ERRORLEVEL%"
popd
if not "%RC%"=="0" echo Stopped. Check the message above.
if /i not "%~2"=="--no-pause" if not defined CI pause
exit /b %RC%

:dispatch
if /i "%~1"=="sign" goto sign
if /i "%~1"=="install" goto install
cd project || exit /b 1
call setup-android.cmd --check || exit /b 1
set "CACHED="
for /d %%D in ("%GRADLE_USER_HOME%\wrapper\dists\gradle-6.7.1-bin\*") do (
    if exist "%%D\gradle-6.7.1-bin.zip.ok" if exist "%%D\gradle-6.7.1\bin\gradle.bat" set "CACHED=1"
)
if not defined CACHED goto missing
if not exist "%GRADLE_USER_HOME%\caches\modules-2\files-2.1\" goto missing
if /i "%~1"=="run" goto run
if /i "%~1"=="build" goto build

:verify
echo Checking JDK 8, Android SDK 29, CMake, Ninja, NDK and ADB...
"%JAVA_HOME%\bin\java.exe" -version || exit /b 1
"%CMAKE_BIN%\cmake.exe" --version || exit /b 1
"%CMAKE_BIN%\ninja.exe" --version || exit /b 1
findstr /L /C:"19.0.5232133" "%NDK%\source.properties" || goto missing
"%NDK%\toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe" --version || exit /b 1
"%ADB%" version || exit /b 1
call :check_pair || exit /b 1
echo Checking Gradle and Android libraries offline...
call gradlew.bat --offline --no-daemon --max-workers=2 "-Dorg.gradle.java.home=%JAVA_HOME%" -PgameAbi=x86 :app:checkDebugAarMetadata || exit /b 1
echo Checks passed. Use BUILD-X86.cmd for a full build or PLAY.cmd to start the game in the emulator.
exit /b 0

:build
call gradlew.bat --offline --no-daemon --max-workers=2 "-Dorg.gradle.java.home=%JAVA_HOME%" -PgameAbi=x86 :app:assembleDebug || exit /b 1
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
echo Checking the prepared APK and matching game data...
powershell.exe -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem;" ^
  "$zip=[IO.Compression.ZipFile]::OpenRead($env:APK); try {" ^
  "  if (!$zip.GetEntry('lib/x86/libiaqgame.so')) {throw 'This APK has no x86 game library.'};" ^
  "  $entry=$zip.GetEntry('assets/game-obb.properties'); if (!$entry) {throw 'Missing APK expansion manifest.'};" ^
  "  $r=[IO.StreamReader]::new($entry.Open()); try { $m=ConvertFrom-StringData $r.ReadToEnd() } finally { $r.Dispose() }" ^
  "} finally { $zip.Dispose() };" ^
  "$data=Get-Item -LiteralPath $env:OBB_FILE;" ^
  "$sha=[Security.Cryptography.SHA256]::Create(); $file=$data.OpenRead();" ^
  "try {$hash=[BitConverter]::ToString($sha.ComputeHash($file)).Replace('-','')} finally {$file.Dispose(); $sha.Dispose()};" ^
  "if ($m.name -cne $data.Name -or [long]$m.size -ne $data.Length -or $m.sha256 -ne $hash) {throw 'APK and OBB do not match. Extract both files again.'}"
exit /b %ERRORLEVEL%

:sign
rem Use this kit's local debug certificate for both ready and rebuilt APKs.
set "DEBUGKEY=%ANDROID_USER_HOME%\debug.keystore"
if not exist "%DEBUGKEY%" (
    "%JAVA_HOME%\bin\keytool.exe" -genkeypair -keystore "%DEBUGKEY%" -storetype JKS -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" || exit /b 1
)
"%JAVA_HOME%\bin\java.exe" -jar "%ANDROID_HOME%\build-tools\30.0.3\lib\apksigner.jar" sign --ks "%DEBUGKEY%" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out "%KIT%\state\test.apk" "%KIT%\ready\app-debug.apk" || exit /b 1
exit /b 0

:install
if not exist "%ADB%" goto missing
call :check_pair || exit /b 1
"%ADB%" get-state >nul || goto device
"%ADB%" shell getprop ro.product.cpu.abilist | findstr /R /C:"^x86$" /C:"^x86," /C:",x86," /C:",x86$" >nul || goto abi
set "REMOTE=/sdcard/Android/obb/%APP_ID%"
echo Installing the x86 debug game on the emulator...
call :sign || exit /b 1
"%ADB%" install -r "%KIT%\state\test.apk" || exit /b 1
"%ADB%" shell mkdir -p "%REMOTE%" || exit /b 1
"%ADB%" push "%OBB_FILE%" "%REMOTE%/%OBB%.tmp" || exit /b 1
"%ADB%" shell mv -f "%REMOTE%/%OBB%.tmp" "%REMOTE%/%OBB%" || exit /b 1
"%ADB%" shell am start -W -n %APP_ID%/com.iceadventurequest.game.GameActivity
exit /b %ERRORLEVEL%

:device
"%ADB%" devices -l
echo Start the Android 29 x86 emulator with PLAY.cmd and wait for the home screen.
echo Leave only the emulator connected or set ANDROID_SERIAL to its serial number.
exit /b 1

:abi
echo This APK requires 32-bit x86 support. Start the bundled Android 29 x86 emulator.
exit /b 1

:missing
echo Required offline files are missing or outdated. Extract the complete kit to a short local folder.
exit /b 1
