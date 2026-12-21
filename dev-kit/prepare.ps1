. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQDev"
Clear-EnvironmentOverrides
Copy-PortableTree $env:JAVA_HOME "$kit\jdk8"
$env:ANDROID_HOME = "$kit\sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = "$base\cache"
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\cmake\3.10.2.4988404\bin;$env:PATH"
git archive --format=tar --output="$base\source.tar" $pin
if ($LASTEXITCODE) { throw 'Pinned source missing' }
New-PortableProject "$base\warm"
Push-Location "$base\warm"
java -version
cmake --version
./gradlew.bat --no-daemon --max-workers=2 :app:assembleDebug -PgameAbi=arm64-v8a -x :app:externalNativeBuildDebug --stacktrace
if ($LASTEXITCODE) { throw 'Windows module resolution failed' }
Pop-Location
Copy-PortableCache "$kit\gradle-home"
New-PortableProject "$kit\project"
Copy-Item "$PSScriptRoot\files\*" -Destination $kit -Recurse
Get-PSDrive -PSProvider FileSystem
exit 0
