# Runs as the signed-in builder account. Never publishes new package versions.
$ErrorActionPreference = 'Stop'
$distribution = $env:SYSVOID_WSL_DISTRO
$repo = $env:SYSVOID_REPO
$control = $env:SYSVOID_RELEASE_HOME
$server = $env:SYSVOID_DIST_TARGET
if (!$distribution -or !$repo -or !$control -or !$server) {
    throw 'Configure the four sysVoid maintenance paths before running this task.'
}
$log = "$env:LOCALAPPDATA\sysVoid\maintenance.log"
"$(Get-Date -Format o) Checking approved metadata" | Set-Content -LiteralPath $log
try {
    wsl.exe -d $distribution --cd $repo -- bash tools/sysvoid/renew.sh 2>&1 | Add-Content -LiteralPath $log
    if ($LASTEXITCODE) { throw 'Signature renewal failed' }
    foreach ($channel in 'stable','beta') {
        $target = "$server\$channel"
        $signed = "$control\dists\$channel"
        if ((Get-FileHash "$target\InRelease").Hash -eq (Get-FileHash "$signed\InRelease").Hash) { continue }
        $expected = Get-Content -LiteralPath "$control\approved\$channel\Release" | Where-Object { $_ -notmatch '^(Date|Valid-Until):' }
        $existing = Get-Content -LiteralPath "$target\Release" | Where-Object { $_ -notmatch '^(Date|Valid-Until):' }
        if (Compare-Object $expected $existing -CaseSensitive -SyncWindow 0) { throw "Changed release on server for $channel. Review before renewing." }
        foreach ($file in 'Release.gpg','Release','InRelease') {
            Copy-Item -LiteralPath "$signed\$file" -Destination "$target\$file.next"
            if ((Get-FileHash "$target\$file.next").Hash -ne (Get-FileHash "$signed\$file").Hash) { throw "Transfer failed for $channel/$file" }
            [IO.File]::Move("$target\$file.next", "$target\$file", $true)
        }
        "Renewed $channel" | Add-Content -LiteralPath $log
    }
} catch {
    $_.Exception.Message | Add-Content -LiteralPath $log
    $renewalFailed = $true
}
wsl.exe -d $distribution --cd $repo -- bash tools/sysvoid/check.sh
if ($LASTEXITCODE) { throw 'Upstream staging needs review. See out/candidates/latest.log.' }
if ($renewalFailed) { throw "See $log" }
"$(Get-Date -Format o) OK" | Add-Content -LiteralPath $log
