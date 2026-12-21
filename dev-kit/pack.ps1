. "$PSScriptRoot\common.ps1"
$base = $env:IAQ_TEMP
$kit = "$base\IAQDev"
$dest = "$base\deliver"
New-Item -ItemType Directory -Path "$dest\extractor" | Out-Null
# Start the transfer from a pristine checkout and the unmodified portable cache.
# Never include build outputs, runner credentials, AVD state or signing keys.
$clean = "$base\transfer\IAQDev"
New-PortableProject "$clean\project"
Copy-PortableCache "$clean\gradle-home"
Copy-Item "$PSScriptRoot\files\*" -Destination $clean -Recurse
Copy-Item -LiteralPath "$kit\ready" -Destination "$clean\ready" -Recurse
if ((Resolve-Path -LiteralPath $base).Path -notmatch '^[A-Za-z]:\\iq[0-9a-f]{6}$') { throw 'Unexpected staging root' }
foreach ($name in 'sdk','jdk8','jdk17','python','editor','git','extras') {
    $from = (Resolve-Path -LiteralPath "$kit\$name").Path
    if ($from -ne "$base\IAQDev\$name" -or (Resolve-Path -LiteralPath $clean).Path -ne "$base\transfer\IAQDev") { throw 'Unexpected staging directory' }
    Move-Item -LiteralPath $from -Destination "$clean\$name"
}
if ((Test-Path "$clean\sdk\emulator") -or (Test-Path "$clean\sdk\system-images")) { throw "Unexpected emulator files" }
if (!(Select-String -SimpleMatch 'd->setDisplayStats(false);' -Path "$clean\project\Classes\AppDelegate.cpp")) { throw 'Source was modified' }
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
$archive = "$dest\IAQDev.7z"
$pass = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(12)).ToLowerInvariant()
Write-Output "::add-mask::$pass"
$rsa = [Security.Cryptography.RSA]::Create()
try {
    $read = 0
    $rsa.ImportSubjectPublicKeyInfo([Convert]::FromBase64String('MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAzXcA8OvRY99m7uQv7hfTFheI2X5YHZLWP85ERw+d8Addcwk+TdzM4nyp/1JrDS5Qr+E+TU3L5veNCLMefeZuJE9WgiEho5U1p7XAKLTg8wXa+93e3nRgkeQe4vOMaN1Y0dXaWFRCxBrrvFcJPYqAPbfDV2A6g/1HmtjYzSiaaqzd85H6Mj6sQsWpYSuFk53CIKUYBd6CnI9VtJykJPBqycWgJUJLvqQjiJOXMyN3OttvyULetpLd2ZhAAGxdGgBEVF9AWg6Ifjsk4Ibs+icvDQW2esRB6YbT6ukpekvn6NOSFFTH/g/aFp/FTSfhvHvzPAMct3WxxcFMMRHysgKYQuy8RoqMoBYZl4cj5bLY8vOSS4GB/ENzfC4XBoWBNrYRPCcUmHhtjaKBMdXprUWeWJmrFxoj4OScxmlIwthOT3Ua3vNaS4zAU2lVa0GgT0VsRX4xIMSK8LO98vOCr2mK9Io5coMK95rfm1kwjdHDtgFE4sTcrw4ss1jzcKDBsMBhAgMBAAE='),[ref]$read)
    $wrapped = $rsa.Encrypt([Text.Encoding]::UTF8.GetBytes($pass),[Security.Cryptography.RSAEncryptionPadding]::OaepSHA256)
    Write-Output ("TRANSFER_ENVELOPE=" + [Convert]::ToBase64String($wrapped))
} finally { $rsa.Dispose() }
Push-Location "$base\transfer"
& "$dest\extractor\7z.exe" a -t7z -mx=1 -ms=128m -mmt=4 -mhe=on "-p$pass" $archive IAQDev
if ($LASTEXITCODE) { throw 'Archive creation failed' }
& "$dest\extractor\7z.exe" t "-p$pass" $archive
if ($LASTEXITCODE) { throw 'Archive verification failed' }
Pop-Location
"IAQDev.7z SHA256=" + (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
exit 0
