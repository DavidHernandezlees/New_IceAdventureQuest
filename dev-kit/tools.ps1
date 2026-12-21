. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQDev"
$seven = "$env:ProgramFiles\7-Zip\7z.exe"
function Get-Download([string]$url,[string]$path,[string]$sha='') {
    curl.exe --fail --silent --show-error --location --retry 4 --retry-delay 3 --output $path $url
    if ($LASTEXITCODE) { throw "Download failed: $url" }
    $hash=(Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash
    if ($sha -and $sha -ne $hash) { throw "Digest mismatch: $url" }
    "$([IO.Path]::GetFileName($path)) SHA256=$hash"
}
function Expand-Portable([string]$path, [string]$dest) {
    & $seven x -y -bsp0 -bso0 "-o$dest" $path
    if ($LASTEXITCODE) { throw "Extract failed: $path" }
}
New-Item -ItemType Directory -Path "$kit\extras","$kit\python" | Out-Null
Get-Download 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/MinGit-2.56.1.2-64-bit.zip' "$base\git.zip" 'e9a9cad9be796c049d2bf709aadb728d85615011675b8e0c67548bda66f30d28'
Expand-Portable "$base\git.zip" "$kit\git"
& "$kit\git\cmd\git.exe" --version
if ($LASTEXITCODE) { throw 'Git check failed' }

Get-Download 'https://update.code.visualstudio.com/latest/win32-x64-archive/stable' "$base\code.zip"
Expand-Portable "$base\code.zip" "$kit\editor"
$code = Get-Item -LiteralPath "$kit\editor\Code.exe"
$sign = Get-AuthenticodeSignature -LiteralPath $code.FullName
if ($sign.Status -ne 'Valid' -or $sign.SignerCertificate.Subject -notlike '*Microsoft Corporation*') { throw 'Editor signature failed' }
"VS Code " + $code.VersionInfo.ProductVersion
Get-Download 'https://github.com/microsoft/vscode-cpptools/releases/download/v1.35.6/cpptools-windows-x64.vsix' "$base\cpp.vsix" '5821e3d884792f02ba0da1ffb198770d241e82a441ccf364a043b6fbad8c80eb'
Expand-Portable "$base\cpp.vsix" "$base\cpptools"
$ext = Get-Content "$base\cpptools\extension\package.json" -Raw | ConvertFrom-Json
if ($ext.name -ne 'cpptools' -or $ext.publisher -ne 'ms-vscode') { throw 'C++ extension mismatch' }
Copy-PortableTree "$base\cpptools\extension" "$kit\editor\data\extensions\ms-vscode.cpptools-$($ext.version)"
"VS Code C++ " + $ext.version
$settings = "$kit\editor\data\user-data\User"
New-Item -ItemType Directory -Path $settings -Force | Out-Null
@{
  'update.mode'='none'
  'extensions.autoUpdate'=$false
  'extensions.autoCheckUpdates'=$false
  'telemetry.telemetryLevel'='off'
  'workbench.startupEditor'='none'
  'C_Cpp.default.compileCommands'='${workspaceFolder}/proj.android/app/.cxx/cmake/debug/arm64-v8a/compile_commands.json'
  'C_Cpp.default.compilerPath'='${workspaceFolder}/../sdk/ndk/19.0.5232133/toolchains/llvm/prebuilt/windows-x86_64/bin/clang++.exe'
  'C_Cpp.default.intelliSenseMode'='linux-clang-arm64'
  'C_Cpp.default.cppStandard'='c++11'
  'C_Cpp.default.includePath'=@('${workspaceFolder}/Classes','${workspaceFolder}/engine/cocos','${workspaceFolder}/engine','${workspaceFolder}/content','${workspaceFolder}/engine/external')
} | ConvertTo-Json | Set-Content -Encoding utf8NoBOM "$settings\settings.json"

# Use only the base CPython distribution. Do not take the machine's Python packages.
$py = $env:pythonLocation
if (!$py) { throw 'No Python installation found' }
foreach($folder in 'DLLs','Lib','tcl','include','libs') {
    robocopy "$py\$folder" "$kit\python\$folder" /E /XJ /R:2 /W:1 /NFL /NDL /NP /NJH /NJS /XD site-packages __pycache__ /XF *.pyc | Out-Null
    if ($LASTEXITCODE -gt 7) { throw "Copy failed for $folder" }
}
Get-ChildItem -LiteralPath $py -File | Where-Object { $_.Name -match '^(pythonw?\.exe|.+\.dll|LICENSE\.txt|NEWS\.txt)$' } | Copy-Item -Destination "$kit\python"
python.exe -m pip install --disable-pip-version-check --no-compile --no-cache-dir --only-binary=:all: --target "$kit\python\Lib\site-packages" Pillow
if ($LASTEXITCODE) { throw 'Pillow installation failed' }
& "$kit\python\python.exe" -IB -c "import tkinter, sys, PIL.Image; print(sys.version, tkinter.Tcl().eval('info patchlevel'), PIL.Image.__version__)"
if ($LASTEXITCODE) { throw 'Portable Python and Tk check failed' }
Get-Download 'https://aka.ms/vc14/vc_redist.x64.exe' "$kit\extras\VC_redist.x64.exe"
$sig = Get-AuthenticodeSignature -LiteralPath "$kit\extras\VC_redist.x64.exe"
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notlike '*Microsoft Corporation*') { throw 'Runtime signature failed' }
Get-PSDrive -PSProvider FileSystem
exit 0
