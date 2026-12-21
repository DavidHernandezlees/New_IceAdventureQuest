# Private, relocatable API 29 emulator. PLAY.cmd sets no machine-wide variables.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$state = Join-Path $root 'state'
$env:ANDROID_HOME = Join-Path $root 'sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:ANDROID_USER_HOME = Join-Path $state '.android'
$env:ANDROID_EMULATOR_HOME = $env:ANDROID_USER_HOME
$env:ANDROID_AVD_HOME = Join-Path $env:ANDROID_USER_HOME 'avd'
$env:ANDROID_SERIAL = 'emulator-5580'
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
$emulator = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
$avd = Join-Path $env:ANDROID_AVD_HOME 'IAQ29.avd'
$package = 'com.iceadventurequest.frosttrail'
$component = "$package/com.iceadventurequest.game.GameActivity"
$build = $args -contains 'build'
$software = $args -contains 'software'
$check = $args -contains 'check'
foreach ($arg in $args) {
    if ($arg -notin 'check','build','software') { throw 'Usage: PLAY.cmd [check | build] [software]' }
}
foreach ($file in $adb, $emulator, (Join-Path $env:ANDROID_HOME 'system-images\android-29\default\x86\system.img')) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing kit file: $file" }
}
[void][IO.Directory]::CreateDirectory($avd)
$utf8 = New-Object Text.UTF8Encoding($false)
# Only the small pointer contains an absolute path. Refresh it when the kit moves.
[IO.File]::WriteAllLines((Join-Path $env:ANDROID_AVD_HOME 'IAQ29.ini'), [string[]]@(
    'avd.ini.encoding=UTF-8', "path=$avd", 'target=android-29'
), $utf8)
$config = Join-Path $avd 'config.ini'
if (!(Test-Path -LiteralPath $config)) {
    [IO.File]::WriteAllLines($config, [string[]]@(
        'avd.ini.encoding=UTF-8', 'AvdId=IAQ29', 'avd.ini.displayname=IAQ29',
        'image.sysdir.1=system-images\android-29\default\x86\',
        'abi.type=x86', 'hw.cpu.arch=x86', 'tag.id=default', 'tag.display=Default',
        'hw.lcd.width=1280', 'hw.lcd.height=720', 'hw.lcd.density=240',
        'hw.initialOrientation=landscape', 'hw.keyboard=yes', 'hw.mainKeys=no',
        'hw.gpu.enabled=yes', 'hw.gpu.mode=auto', 'hw.cpu.ncore=2',
        'hw.ramSize=2048', 'vm.heapSize=256', 'disk.dataPartition.size=4096M',
        'skin.dynamic=yes', 'skin.name=1280x720', 'skin.path=1280x720',
        'showDeviceFrame=no', 'PlayStore.enabled=false', 'hw.sdCard=no'
    ), $utf8)
}
$names = & $emulator -list-avds
if ($LASTEXITCODE -ne 0 -or $names -notcontains 'IAQ29') { throw "Emulator cannot find IAQ29 in $env:ANDROID_AVD_HOME" }
if ($check) {
    Write-Host "IAQ29 found at $avd. Configuration only, no emulator started."
    exit 0
}

function Read-Device([string[]]$Command) {
    $ErrorActionPreference = 'Continue'
    $out = & $adb -s $env:ANDROID_SERIAL @Command 2>$null
    if ($LASTEXITCODE -eq 0) { return $out }
}
function Confirm-GameDevice {
    if ((Read-Device @('emu','avd','name')) -notcontains 'IAQ29') {
        throw 'Port 5580 does not belong to IAQ29. Close the conflicting emulator and retry.'
    }
}
& $adb start-server
if ($LASTEXITCODE -ne 0) { throw 'ADB could not start.' }
$ports = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port
if ($ports -contains 5580 -or $ports -contains 5581) {
    Confirm-GameDevice
    Write-Host 'Reusing IAQ29. Close the emulator before changing acceleration modes.'
} else {
    $options = @('-avd','IAQ29','-port','5580','-no-snapshot','-no-boot-anim')
    if ($software) {
        Write-Host 'Software mode is experimental and very slow. Boot may take several minutes.'
        $env:ANDROID_I_WANT_MY_TCG = 'yes'
        $options += @('-accel','off','-gpu','swiftshader')
    } else {
        $options += @('-accel','auto','-gpu','auto')
    }
    Write-Host 'Opening IAQ29. The first boot can take several minutes.'
    $process = Start-Process -FilePath $emulator -ArgumentList $options -PassThru
}
$limit = if ($software) { 1200 } else { 360 }
$watch = [Diagnostics.Stopwatch]::StartNew()
while ($true) {
    if ((Read-Device @('get-state')) -eq 'device') {
        Confirm-GameDevice
        if ((Read-Device @('shell','getprop','sys.boot_completed')) -eq '1') { break }
    }
    if ($watch.Elapsed.TotalSeconds -gt $limit -or ($process -and $process.HasExited -and $process.ExitCode -ne 0)) {
        throw 'IAQ29 did not finish booting. Check hardware virtualization and Windows Hypervisor Platform. Close IAQ29 before trying PLAY.cmd software.'
    }
    Start-Sleep -Seconds 3
}
Confirm-GameDevice
if ($build) {
    & (Join-Path $root 'BUILD-AND-RUN.cmd') --no-pause
} elseif (!(Read-Device @('shell','pm','path',$package) | Where-Object { $_ -like 'package:*' })) {
    & (Join-Path $root 'INSTALL-READY.cmd') --no-pause
} else {
    & $adb -s $env:ANDROID_SERIAL shell am start -W -n $component
}
exit $LASTEXITCODE
