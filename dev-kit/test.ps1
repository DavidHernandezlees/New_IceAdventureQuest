. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQDev"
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
./BUILD-ARM64.cmd --no-pause
if ($LASTEXITCODE) { throw 'The relocated ARM64 offline build failed' }
$out = "$kit\project\proj.android\app\build\outputs"
Copy-Item -LiteralPath "$out\apk\debug\app-debug.apk" -Destination "$kit\ready"
Copy-Item -LiteralPath "$out\obb\debug\main.28.com.iceadventurequest.frosttrail.obb" -Destination "$kit\ready"
& "$kit\python\python.exe" -B project\tests\check_resource_apk.py ready\app-debug.apk
if ($LASTEXITCODE) { throw 'APK / expansion verification failed' }
& "$kit\sdk\build-tools\30.0.3\aapt.exe" dump badging "$kit\ready\app-debug.apk" | Select-String 'package: name=|native-code|launchable-activity'
if ($LASTEXITCODE) { throw 'APK inspection failed' }
./VERIFY.cmd --no-pause
if ($LASTEXITCODE) { throw 'Offline verification failed' }
$before = (Get-FileHash -LiteralPath "$kit\ready\app-debug.apk").Hash
function Edit-Example($relative, $find, $replace) {
    $file = Join-Path "$kit\project" $relative
    $content = [IO.File]::ReadAllText($file)
    if (!$content.Contains($find)) { throw "Example line absent in $relative" }
    [IO.File]::WriteAllText($file, $content.Replace($find,$replace),[Text.UTF8Encoding]::new($false))
}
Edit-Example 'Classes\AppDelegate.cpp' 'd->setDisplayStats(false);' 'd->setDisplayStats(true);'
Edit-Example 'engine\cocos\base\CCDirector.cpp' '_FPSLabel->setPosition(Vec2(0, height_spacing*0)+CC_DIRECTOR_STATS_POSITION);' '_FPSLabel->setPosition(Vec2(128.0f, 0.0f) + CC_DIRECTOR_STATS_POSITION);'
./BUILD-ARM64.cmd --no-pause
if ($LASTEXITCODE) { throw 'Engine customization failed to compile' }
$after = (Get-FileHash -LiteralPath "$out\apk\debug\app-debug.apk").Hash
if ($before -eq $after) { throw 'No APK changes after engine edit' }
Write-Output 'Rebuilt the customized engine and application. Archive will use the original source.'
Pop-Location
exit 0
