$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false
$pin = '0368d8de4f7ab19e02120169e5f7a3e0b13d1853'
function Copy-PortableTree($source, $dest) {
    if (!(Test-Path -LiteralPath $source -PathType Container)) { throw "Missing $source" }
    robocopy $source $dest /E /XJ /R:2 /W:1 /NFL /NDL /NP /NJH /NJS /XF *.lock *.lck gc.properties | Out-Null
    if ($LASTEXITCODE -gt 7) { throw "Could not copy $source" }
}
function New-PortableProject($folder) {
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    tar.exe -xf "$base\source.tar" -C $folder
    if ($LASTEXITCODE) { throw "Source extraction failed" }
    $run = "$folder\run-android.cmd"
    $s = [IO.File]::ReadAllText($run).Replace('call gradlew.bat "', 'call gradlew.bat --offline --no-daemon --max-workers=2 "')
    if (!$s.Contains('gradlew.bat --offline')) { throw 'Unrecognized launcher' }
    [IO.File]::WriteAllText($run,$s, [Text.Encoding]::ASCII)
}
function Copy-PortableCache($dest) {
    foreach($name in @('caches\modules-2','wrapper\dists\gradle-6.7.1-bin')) {
        Copy-PortableTree "$base\cache\$name" "$dest\$name"
    }
    if (!(Get-ChildItem -LiteralPath "$dest\caches\modules-2\files-2.1\com.android.tools.build\aapt2" -Recurse -Filter '*windows*.jar')) {
        throw "The Windows AAPT2 module is absent"
    }
}
function Clear-EnvironmentOverrides {
    foreach ($name in 'ANDROID_NDK_HOME','ANDROID_NDK_ROOT','NDK_HOME','ANDROID_NDK','GRADLE_HOME','GRADLE_OPTS','JAVA_OPTS','_JAVA_OPTIONS','JAVA_TOOL_OPTIONS') {
        [Environment]::SetEnvironmentVariable($name,$null,'Process')
    }
}
