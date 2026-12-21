. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQ"
$dest = "$base\deliver"
New-Item -ItemType Directory -Path "$dest\extractor" | Out-Null
# Start the transfer from a pristine checkout and the unmodified portable cache.
# Never include build outputs, runner credentials, AVD state or signing keys.
$clean = "$base\transfer\IAQ"
New-PortableProject "$clean\project"
Copy-PortableCache "$clean\gradle-home"
Copy-Item "$PSScriptRoot\files\*" -Destination $clean -Recurse
Copy-Item -LiteralPath "$kit\ready" -Destination "$clean\ready" -Recurse
if ((Resolve-Path -LiteralPath $base).Path -notmatch '^[A-Za-z]:\\iq[0-9a-f]{6}$') { throw 'Unexpected staging root' }
foreach ($name in 'sdk','jdk8') {
    $from = (Resolve-Path -LiteralPath "$kit\$name").Path
    if ($from -ne "$base\IAQ\$name" -or (Resolve-Path -LiteralPath $clean).Path -ne "$base\transfer\IAQ") { throw 'Unexpected staging directory' }
    Move-Item -LiteralPath $from -Destination "$clean\$name"
}
$files = Get-ChildItem $clean -File -Force -Recurse
if ($files | Where-Object { $_.Name -match '\.(keystore|jks)$|^(local\.properties|credentials|adbkey|adbkey\.pub)$' }) {
    throw 'Unexpected private state in package'
}
$bytes = ($files | Measure-Object -Property Length -Sum).Sum
"UNPACKED_SIZE=$bytes FILES=$($files.Count)"
$tool = "$env:ProgramFiles\7-Zip"
foreach($name in '7z.exe','7z.dll','License.txt') {
    Copy-Item -LiteralPath "$tool\$name" -Destination "$dest\extractor"
}
Copy-Item -LiteralPath "$PSScriptRoot\EXTRACT.cmd","$PSScriptRoot\OPEN-FIRST.txt" -Destination $dest
$archive = "$dest\IAQ.7z"
$pass = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(12)).ToLowerInvariant()
Write-Output "::add-mask::$pass"
$rsa = [Security.Cryptography.RSA]::Create()
try {
    $read = 0
    $rsa.ImportSubjectPublicKeyInfo([Convert]::FromBase64String('MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEA0LE9VykY39gkgr0n0dClZE+sBSeFwQkzGVj7gUM9ciRyTuKt7+xVCeTq7Cw9qib4xG4ZaNotqxDjTG+W7ckR3lZL9LehAJ7IOI5XyepbbrO95gTn68IjdvpsNMcfKSmjfFe5vLra6OR9X1SNFICthZgnebFYdea70w5bWmqaQ0H/dNdcYSh8GlF//TcSODNkVsnUcovW0qN9fNrdP/GW3x6aJrL/Eyt4CgWymjUuybdBwSgyDwetsYnl3wTnSJMRBOT2h7H8xJNcaBpsPYseg4quXUIPAldC2JNIuUF2TjQ+cSquBVQLTQZnqlEqZYgOyJEJSiWbXZZiO7gZj2VuVF0KauhlclfaJf/JOqZqkgajeY2oOoGlWGBvAA3wVhhZRiioodhvxAERYN3YlkdvqN1ldkQVNc6hc1aJGo3Mi3kZRAuQS+zz548+hRBvK7jjWxfhnxRJeTjXt9KzA7cwUvgTRl7AXeAD71BHpWSjSyMx4/Bn75+idH6ju0lF/flRAgMBAAE='),[ref]$read)
    $wrapped = $rsa.Encrypt([Text.Encoding]::UTF8.GetBytes($pass),[Security.Cryptography.RSAEncryptionPadding]::OaepSHA256)
    Write-Output ("TRANSFER_ENVELOPE=" + [Convert]::ToBase64String($wrapped))
} finally { $rsa.Dispose() }
Push-Location "$base\transfer"
& "$dest\extractor\7z.exe" a -t7z -mx=1 -ms=128m -mmt=4 -mhe=on "-p$pass" $archive IAQ
if ($LASTEXITCODE) { throw 'Archive creation failed' }
& "$dest\extractor\7z.exe" t "-p$pass" $archive
if ($LASTEXITCODE) { throw 'Archive verification failed' }
Pop-Location
"IAQ.7z SHA256=" + (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
exit 0
