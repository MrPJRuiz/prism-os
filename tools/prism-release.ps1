#requires -Version 7.5
# Prepare a numbered release from Git, render it, or publish the reviewed feed.
param([switch]$Prepare, [switch]$Publish, [string]$WebRoot)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if ($Prepare -and $Publish) { throw 'Review the prepared build before publishing.' }
Set-Location (Split-Path $PSScriptRoot)
$file = 'packages/prismos-base/files/notes.json'
$changelog = 'packages/prismos-base/debian/changelog'
$history = Get-Content $file -Raw | ConvertFrom-Json -DateKind String
$log = Get-Content $changelog -Raw
$top = $history.builds[0].build
if ($log -notmatch '^prismos-base \(([^)]+)\+r([0-9]+)\)' -or [int]$Matches[2] -ne $top) {
    throw 'Build number does not match prismos-base.'
}
$baseVersion = $Matches[1]
$culture = [Globalization.CultureInfo]::InvariantCulture
if ($Prepare) {
    if (git status --porcelain -- $file $changelog) { throw 'Commit or review the pending release first.' }
    $last = git log -1 --format=%H -- $file
    if (!$last) { throw 'Cannot find previous release.' }
    $items = @(foreach ($id in git rev-list --reverse --no-merges "$last..HEAD") {
        $lines = @(git show -s '--format=%(trailers:key=Release-note,valueonly)' $id | Where-Object { $_.Trim() })
        if (!$lines.Count) {
            $subject = git show -s --format=%s $id
            $kind = switch -Regex ($subject) {
                '^(fix|prevent|repair|restore|correct)' { 'fixed'; break }
                '^(add|introduce|enable)' { 'new'; break }
                default { 'improved' }
            }
            $lines = @("$kind $subject")
        }
        foreach ($line in $lines) {
            if ($line -eq 'skip') { continue }
            if ($line -notmatch '^(new|improved|fixed)(?:\[([a-z0-9-]+)\])? (.+)$') {
                throw "Invalid Release-note in $id"
            }
            $item = [ordered]@{category=$Matches[1]; text=$Matches[3]}
            if ($Matches[2]) { $item.settings = $Matches[2] }
            $item
        }
    })
    if (!$items.Count) { throw 'No new release notes since the last build.' }
    $top++
    $now = [DateTime]::UtcNow
    $next = [ordered]@{build=$top; date=$now.ToString('yyyy-MM-ddTHH:mm:ssZ'); source=(git rev-parse HEAD); items=$items}
    $history.builds = @($next) + $history.builds
    $stamp = $now.ToString('ddd, dd MMM yyyy HH:mm:ss +0000', $culture)
    $log = "prismos-base ($baseVersion+r$top) trixie; urgency=medium`n`n  * Publish Prism OS build $top and its release notes.`n`n -- Prism OS <updates@sysvoid.com>  $stamp`n`n$log"
}
$pages = Get-Content packages/prismos-settings/qml/components/Pages.qml -Raw
$previous = [int]::MaxValue
$sections = foreach ($entry in $history.builds) {
    $n = $entry.build
    if ($n -isnot [long] -or $n -le 0 -or $n -ge $previous -or !$entry.items.Count) { throw "Invalid build $n" }
    $previous = $n
    $date = [datetime]::ParseExact($entry.date,'yyyy-MM-ddTHH:mm:ssZ',$culture,[Globalization.DateTimeStyles]::AdjustToUniversal)
    $open = if ($n -eq $top) {' open'} else {''}
    "<details$open><summary>Build $n <time datetime=""$($entry.date)"">$($date.ToString('MMM d, yyyy',$culture))</time></summary>"
    foreach ($item in $entry.items) {
        if ($item.category -cnotin 'new','improved','fixed' -or !([string]$item.text).Trim()) { throw "Invalid item in $n" }
        if ($item.settings -and ($item.settings -cnotmatch '^[a-z0-9-]{1,40}$' -or !$pages.Contains("""$($item.settings)"": {"))) {
            throw "Unknown Settings page $($item.settings)"
        }
    }
    foreach ($label in 'New','Improved','Fixed') {
        $group = @($entry.items | Where-Object category -eq $label)
        if (!$group.Count) { continue }
        "<h3>$label</h3><ul>"
        foreach ($item in $group) { '<li>' + [Net.WebUtility]::HtmlEncode($item.text) + '</li>' }
        '</ul>'
    }
    '</details>'
}
$template = Get-Content docs/updates/index.html -Raw
if ([regex]::Matches($template,'<!-- prism-builds -->').Count -ne 1) { throw 'Missing release history slot.' }
$html = $template.Replace('<!-- prism-builds -->', ($sections -join "`n"))
if ($Prepare) {
    ($history | ConvertTo-Json -Depth 10).Replace("`r`n","`n") + "`n" | Set-Content $file -NoNewline
    $log.Replace("`r`n","`n") | Set-Content $changelog -NoNewline
}
$out = 'out/release-notes'
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item $file "$out/notes.json"
Set-Content "$out/index.html" $html -NoNewline
Write-Host "Rendered Prism OS build $top in $out"
if (!$Publish) { return }
if (!$WebRoot) {
    $dists = (Get-Content "$env:LOCALAPPDATA/PrismOS/Signing/Archive/server.txt" -Raw).Trim()
    $WebRoot = Split-Path (Split-Path $dists)
}
$remote = Get-Content "$WebRoot/notes.json" -Raw | ConvertFrom-Json -DateKind String
if ($remote.builds[0].build -gt $top) { throw 'Refusing to roll the public feed back.' }
$backup = "$out/backup-$([guid]::NewGuid())"
New-Item -ItemType Directory $backup | Out-Null
foreach ($name in 'notes.json','index.html') {
    $dest = Join-Path $WebRoot $name
    Copy-Item $dest $backup
    $temp = "$dest.$([guid]::NewGuid()).tmp"
    Copy-Item "$out/$name" $temp
    if ((Get-FileHash $temp).Hash -ne (Get-FileHash "$out/$name").Hash) { throw "Transfer failed for $name" }
    [IO.File]::Move($temp, $dest, $true)
}
