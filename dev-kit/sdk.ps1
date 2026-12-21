$ErrorActionPreference = 'Stop'
$base = Join-Path ([IO.Path]::GetPathRoot($env:RUNNER_TEMP)) ('iq' + [Guid]::NewGuid().ToString('N').Substring(0,6))
$sdk = "$base\IAQDev\sdk"
New-Item -ItemType Directory -Path $sdk | Out-Null
"IAQ_TEMP=$base" >> $env:GITHUB_ENV
Copy-Item -LiteralPath "$env:ANDROID_HOME\licenses" -Recurse -Destination "$sdk\licenses"
$pkgs = @('platforms;android-29','build-tools;30.0.3','cmake;3.10.2.4988404','ndk;19.0.5232133','platform-tools','extras;google;usb_driver','sources;android-29','cmdline-tools;12.0')
& sdkmanager.bat "--sdk_root=$sdk" --include_obsolete @pkgs
if ($LASTEXITCODE) { throw 'SDK installation failed' }
foreach ($item in $pkgs) {
    $dir = $item.Replace(';','\')
    if (!(Test-Path -LiteralPath "$sdk\$dir\source.properties")) { throw "SDK component missing $dir" }
    Get-Content -LiteralPath "$sdk\$dir\source.properties" | Select-String 'Pkg.Revision|AndroidVersion.ApiLevel'
}
if ((Test-Path "$sdk\emulator") -or (Test-Path "$sdk\system-images")) { throw 'Unwanted component installed' }
. "$PSScriptRoot\common.ps1"
Copy-PortableTree $env:JAVA_HOME "$base\IAQDev\jdk17"
Get-PSDrive -PSProvider FileSystem
exit 0
