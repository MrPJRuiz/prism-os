# Install in the per-user PrismOS signing directory with the two approved
# Release files, public key and DPAPI-protected unlock.xml. Run as that user.
param([switch]$TestSigning, [switch]$Legacy)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$server = (Get-Content -LiteralPath .\server.txt -Raw).Trim()
$linuxUser = (Get-Content -LiteralPath .\wsl-user.txt -Raw).Trim()
if ($linuxUser -notmatch "^[a-z_][a-z0-9_-]*$") { throw "Invalid WSL account" }
$keyHome = "/home/$linuxUser/.local/share/prism-archive"
$fingerprint = 'ECF364105A172B4B9725D1257855FB3910C4CA75'
$approved = @{
    stable = 'EB6CBE59DCC5126F4D52593DA84888B9B79C59CDF7C877C87E0354173FF5F867'
    beta = '72A099F8076A9D7B86E884D354765B811F611E2BC2426074E11F3BAE303A19DF'
}
$prefix = ''
if (!$Legacy) {
    # Keep RC5.1 clients on their original package set.
    $server = Join-Path (Split-Path $server) 'prismos/dists'
    $prefix = 'prismos-'
    $approved = @{
        stable = '973DC11E7987994E9EE4DD748CDBE84A97A27E8133280C18FCD268EB94D46893'
        beta = 'C5E38E9E43594EE1A89BD8F507272AF8897DD1D703F759302EA40CB75EB6D3CD'
    }
}
function Write-PrismLog($message) {
    "$(Get-Date -Format o) $message" | Add-Content -LiteralPath .\renew.log
}
function Get-PrismBody($path) {
    return (Get-Content -LiteralPath $path | Where-Object { $_ -notmatch '^(Date|Valid-Until):' }) -join "`n"
}
function Test-PrismPool($suite) {
    $baseline = ".\$prefix$suite.approved"
    if ((Get-FileHash $baseline).Hash -ne $approved[$suite]) { throw 'Approval changed' }
    if ((Get-PrismBody $baseline) -cne (Get-PrismBody "$server\$suite\Release")) { throw 'Published release changed' }
    $checked = 0
    foreach ($line in Get-Content $baseline) {
        if ($line -match '^ ([a-f0-9]{64})\s+\d+ (main/binary-amd64/Packages(?:\.gz)?)$') {
            $expected = $Matches[1]
            $name = $Matches[2]
            if ((Get-FileHash "$server\$suite\$name").Hash -ne $expected) { throw "Changed $name" }
            $checked++
        }
    }
    if ($checked -ne 2) { throw 'Missing package indexes' }
}
try {
    if ((Get-FileHash .\prism-archive.asc).Hash -ne '7A837BC4443A313222CE1961517EB3F9CDB87F332F87E020225E4D2C987613F8') { throw 'Unexpected public key' }
    foreach ($suite in 'beta','stable') {
        Test-PrismPool $suite
        $dest = "$server\$suite"
        $until = (Get-Content "$dest\Release" | Where-Object { $_ -like 'Valid-Until:*' }) -replace '^Valid-Until: ',''
        $now = [DateTime]::UtcNow
        if (!$TestSigning -and [DateTimeOffset]::Parse($until).UtcDateTime -gt $now.AddDays(14)) {
            Write-PrismLog "$suite checked, valid through $until"
            continue
        }
        # Rebuild only from local approved bytes. Never sign NAS input.
        $release = (Get-Content ".\$prefix$suite.approved" -Raw) -replace '(?m)^Date: .*',("Date: "+$now.ToString('r')) -replace '(?m)^Valid-Until: .*',("Valid-Until: "+$now.AddDays(30).ToString('r'))
        [IO.File]::WriteAllText("$PSScriptRoot\Release",$release,[Text.Encoding]::ASCII)
        $pw = [Net.NetworkCredential]::new('',(Import-Clixml .\unlock.xml)).Password
        foreach ($pair in @('Release.gpg --detach-sign','InRelease --clearsign')) {
            $file,$mode = $pair.Split(' ')
            $pw | wsl.exe -d Debian -u $linuxUser -e bash -o pipefail -c "tr -d '[:space:]' | gpg --homedir $keyHome --batch --yes --pinentry-mode loopback --passphrase-fd 0 --local-user $fingerprint --digest-algo SHA256 --armor -o $file $mode Release"
            if ($LASTEXITCODE) { throw "Signing failed for $suite" }
        }
        $pw = $null
        wsl.exe -d Debian -u $linuxUser -e sqv --keyring prism-archive.asc Release.gpg Release
        if ($LASTEXITCODE) { throw 'Detached signature verification failed' }
        $check = "checked-$([guid]::NewGuid()).txt"
        wsl.exe -d Debian -u $linuxUser -e sqv --keyring prism-archive.asc --cleartext --output $check InRelease
        if ($LASTEXITCODE) { throw 'Inline signature verification failed' }
        if ((Get-Content $check -Raw).TrimEnd() -cne $release.TrimEnd()) { throw "Signed body mismatch" }
        Remove-Item -LiteralPath $check
        if ($TestSigning) { Write-PrismLog "$suite signing test passed"; continue }
        Test-PrismPool $suite
        foreach ($file in 'Release.gpg','Release','InRelease') {
            $temp = "$dest\.$([guid]::NewGuid()).tmp"
            Copy-Item -LiteralPath ".\$file" -Destination $temp
            if ((Get-FileHash $temp).Hash -ne (Get-FileHash ".\$file").Hash) { throw 'Copy failed' }
            Move-Item -LiteralPath $temp -Destination "$dest\$file" -Force
        }
        Write-PrismLog "$suite renewed"
    }
} catch {
    Write-PrismLog $_.Exception.Message
    throw
} finally {
    if ($pw -or $file) {
        wsl.exe -d Debian -u $linuxUser -e gpgconf --homedir $keyHome --kill gpg-agent
    }
    if (!$Legacy) { & $PSCommandPath -Legacy -TestSigning:$TestSigning }
}
