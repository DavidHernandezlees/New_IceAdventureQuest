. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQ"
Clear-EnvironmentOverrides
# Make every SDK or Gradle network request fail locally. The offline build can
# use only the relocated wrapper and copied module cache.
$env:JAVA_TOOL_OPTIONS = '-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=1 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=1'
$env:ANDROID_USER_HOME = "$base\test-user"
$env:ANDROID_SDK_HOME = "$base\test-home"
$env:GRADLE_USER_HOME = "$base\empty"
$env:ANDROID_HOME = "$base\empty"
$env:ANDROID_SDK_ROOT = "$base\empty"
$env:JAVA_HOME = "$base\empty"
$env:JAVA8_HOME = "$base\empty"
New-Item -ItemType Directory -Path "$base\test-user","$base\test-home","$base\empty","$kit\ready" | Out-Null
Push-Location $kit
@('systemProp.http.proxyHost=127.0.0.1','systemProp.http.proxyPort=1','systemProp.https.proxyHost=127.0.0.1','systemProp.https.proxyPort=1') | Set-Content -Path "$kit\gradle-home\gradle.properties" -Encoding ascii
./BUILD-X86.cmd --no-pause
if ($LASTEXITCODE) { throw 'The relocated x86 offline build failed' }
$out = "$kit\project\proj.android\app\build\outputs"
Copy-Item -LiteralPath "$out\apk\debug\app-debug.apk" -Destination "$kit\ready"
Copy-Item -LiteralPath "$out\obb\debug\main.28.com.iceadventurequest.frosttrail.obb" -Destination "$kit\ready"
python.exe project\tests\check_resource_apk.py ready\app-debug.apk
if ($LASTEXITCODE) { throw 'APK / expansion verification failed' }
& "$kit\sdk\build-tools\30.0.3\aapt.exe" dump badging "$kit\ready\app-debug.apk" | Select-String 'package: name=|native-code|launchable-activity'
if ($LASTEXITCODE) { throw 'APK inspection failed' }
./VERIFY.cmd --no-pause
if ($LASTEXITCODE) { throw 'Offline verification failed' }
./offline.cmd sign --no-pause
if ($LASTEXITCODE) { throw 'Local test signing failed' }
& "$kit\jdk8\bin\java.exe" -jar "$kit\sdk\build-tools\30.0.3\lib\apksigner.jar" verify "$kit\state\test.apk"
if ($LASTEXITCODE) { throw 'APK signature check failed' }
./PLAY.cmd check
if ($LASTEXITCODE) { throw 'The emulator did not find the portable AVD' }
Pop-Location
exit 0
