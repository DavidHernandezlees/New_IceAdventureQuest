$ErrorActionPreference = 'Stop'
$base = Join-Path ([IO.Path]::GetPathRoot($env:RUNNER_TEMP)) ('iq' + [Guid]::NewGuid().ToString('N').Substring(0,6))
$sdk = "$base\IAQ\sdk"
New-Item -ItemType Directory -Path $sdk | Out-Null
"IAQ_TEMP=$base" >> $env:GITHUB_ENV
Copy-Item -LiteralPath "$env:ANDROID_HOME\licenses" -Recurse -Destination "$sdk\licenses"
$pkgs = @('platforms;android-29','build-tools;30.0.3','cmake;3.10.2.4988404','ndk;19.0.5232133','platform-tools','emulator','system-images;android-29;default;x86')
& sdkmanager.bat "--sdk_root=$sdk" --include_obsolete @pkgs
if ($LASTEXITCODE) { throw 'SDK installation failed' }
foreach ($item in $pkgs) {
    $dir = $item.Replace(';','\')
    if (!(Test-Path -LiteralPath "$sdk\$dir\source.properties")) { throw "SDK component missing $dir" }
    Get-Content -LiteralPath "$sdk\$dir\source.properties" | Select-String 'Pkg.Revision|AndroidVersion.ApiLevel'
}
Get-PSDrive -PSProvider FileSystem
