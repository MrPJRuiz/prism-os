#requires -Version 7.5
[CmdletBinding()]
param([ValidateSet('Build','Stage','Publish','Promote')][string]$Action='Build',
      [string]$Builder='prism68-build', [string]$ApprovedRelease,
      [string]$Baseline, [string]$ReferenceStatus, [string]$NativePayload, [switch]$Flow3,
      [switch]$DeferFeed)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
Set-Location (Split-Path $PSScriptRoot)
$root=$PWD.Path
$notes=(Get-Content packages/prismos-base/files/notes.json -Raw | ConvertFrom-Json).builds[0]
$build=[int]$notes.build
$sign="$env:LOCALAPPDATA/PrismOS/Signing/Archive"
$work="$root/out/beta-$build"
$dist=if ($Action -eq 'Promote') {'stable'} else {'beta'}
$linux="/out/beta-$build"
if ($Builder -notmatch '^[a-zA-Z0-9_-]+$') {throw 'Invalid builder'}
if ($NativePayload) {
    if ($NativePayload -notmatch '^/work/[a-zA-Z0-9/_-]+$' -or $dist -ne 'beta' -or
        (git branch --show-current) -cne 'beta') {throw 'Native migration requires the Beta branch and a builder payload'}
}
function Invoke-Builder {
    wsl.exe -d Debian -u root -- docker exec $Builder @args
}
function Assert-Digest($file,$hash) {
    if ((Get-FileHash -LiteralPath $file).Hash -ne $hash) { throw "Hash mismatch for $file" }
}
function Copy-Verified($file,$dest) {
    $tmp="$dest.$([guid]::NewGuid()).tmp"
    $hash=(Get-FileHash $file).Hash
    Copy-Item -LiteralPath $file -Destination $tmp
    Assert-Digest $tmp $hash
    [IO.File]::Move($tmp,$dest,$true)
}
if ($Flow3) {
    if ($NativePayload -or $build -notin @(1701,1703,1704) -or $Action -eq 'Build') {throw 'Stage the reviewed Flow 3 package set for build 1701, 1703 or 1704'}
    $names=@('prismos-base','prismos-flow3-native','prismos-flow3-full','prismos-kernel-payload')
} elseif ($NativePayload) {
    $names=@('prismos-base','prismos-native-transition')
} else {
if (!$Baseline) {
    $rev=if (git status --porcelain -- packages/prismos-base/files/notes.json) {0} else {1}
    $Baseline=git log -1 --skip=$rev --format=%H -- packages/prismos-base/files/notes.json
}
if ($Baseline -notmatch '^[0-9a-f]{7,40}$') {throw 'Supply the previous release commit'}
if (!(git ls-tree --name-only $Baseline -- packages/prismos-base)) {
    throw 'Incremental updates require a prismos-base baseline. Build a fresh image for a package namespace change.'
}
$names=@(git diff --name-only $Baseline -- packages | ForEach-Object {
    if ($_ -match '^packages/((?:prismos|prism)-[a-z0-9.-]+)/') {$Matches[1]}
    elseif ($_ -match '^packages/') {throw "Review unsupported package path $_"}
} | Sort-Object -Unique)
if ('prismos-base' -notin $names) {throw 'Prepare numbered notes before building'}
Write-Host "Build $build since $Baseline includes $names"
}
if ($Action -eq 'Build') {
    if (Test-Path "$work/build/*.deb") {throw 'Use a clean output directory'}
    if ($NativePayload) {
        Invoke-Builder bash /src/build/prism-next/native/release/bundle.sh $NativePayload "$linux/build" $build
        return
    }
    Invoke-Builder bash /src/tools/prism-update-build.sh "$linux/build" @names
    $sdkPackages = @($names -match '^prismos-(settings|shell|welcome)$')
    if ($sdkPackages.Count) {
        wsl.exe -d Debian -u root -- bash -o pipefail -c "docker exec prism-sdk bash /src/tools/prism-sdk-update.sh $sdkPackages | docker exec -i $Builder bash /src/tools/prism-attach-runtime.sh $linux/build"
    }
    return
}
$legacy=Split-Path (Get-Content "$sign/server.txt" -Raw).Trim()
$archive=Join-Path $legacy 'prismos'
$dists=Join-Path $archive 'dists'
$web=Split-Path $legacy
# Publish the companion binaries installed on the desktop together.
# The optional Windows VM dependency metapackage is unchanged.
$sources = @{}
foreach ($name in $names) {
    $sources[$name] = $name
    if ($name -eq 'prismos-branding') { $sources['prismos-fonts'] = $name }
    if ($name -eq 'prismos-winmode') { $sources['prismos-run'] = $name }
}
$names = @($sources.Keys | Sort-Object)
function Read-Approved($suite) {
    $renew=Get-Content "$sign/prism-renew.ps1" -Raw
    $approved="$sign/prismos-$suite.approved"
    $pin=(Get-FileHash $approved).Hash
    if (!$renew.Contains("$suite = '$pin'")) {throw "Unapproved $suite"}
    $lines=Get-Content $approved
    $filter='^(Date|Valid-Until):'
    if (Compare-Object ($lines -notmatch $filter) ((Get-Content "$dists/$suite/Release") -notmatch $filter)) {throw 'Unexpected published Release'}
    $list="$dists/$suite/main/binary-amd64/Packages"
    $row=@($lines -cmatch '^ [a-f0-9]{64}\s+\d+ main/binary-amd64/Packages$')
    if ($row.Count -ne 1) {throw 'Invalid SHA256 index'}
    Assert-Digest $list $row[0].Trim().Split(' ')[0]
    foreach ($block in ((Get-Content $list -Raw).Trim() -split '\r?\n\r?\n')) {
        if ($block -notmatch '(?m)^Filename: (pool/main/([a-z0-9.-]+)_([a-zA-Z0-9.+~:-]+)_(?:amd64|all)\.deb)$') {throw 'Invalid pool path'}
        $path,$name,$version=$Matches[1],$Matches[2],$Matches[3]
        if ($block -notmatch '(?m)^SHA256: ([0-9a-f]{64})$') {throw 'Missing hash'}
        [pscustomobject]@{Path=$path;Name=$name;Version=$version;Hash=$Matches[1]}
    }
}
$current=@(Read-Approved $dist)
if ($dist -eq 'stable' -and 'prismos-native-transition' -in (Read-Approved beta).Name) {
    throw 'The offline migration is for Beta only. Prepare a separate Stable transaction before promotion.'
}
if ($current.Count -and 'prismos-base' -notin $current.Name) {
    throw "The $dist channel predates prismos-base. Keep its signed package set separate."
}
$stage="$work/$dist"
$release="$stage/dists/$dist"
$pool="$stage/pool/main"
if ($Action -in 'Stage','Promote' -and !$ApprovedRelease) {
    if (Test-Path $stage) {throw 'Stage already exists. Archive it before restaging.'}
    New-Item -ItemType Directory $pool -Force | Out-Null
    if ($dist -eq 'stable') {
        $source=@(Read-Approved beta)
        if (!($source | Where-Object { $_.Name -eq 'prismos-base' -and $_.Version.EndsWith("+r$build") })) {throw 'Beta build mismatch'}
        foreach ($old in $current) {
            $candidate=@($source | Where-Object Name -eq $old.Name)
            if ($candidate.Count -ne 1) {throw 'Would drop a stable package'}
            Invoke-Builder dpkg --compare-versions $candidate[0].Version ge $old.Version
        }
    } else {
        $source=$current | Where-Object Name -notin $names
        if ($Flow3) {
            # Retire the opt-in 1691 envelope from the index. Never copy it to Stable.
            $source=$source | Where-Object Name -ne 'prismos-native-transition'
        }
        $versions=[ordered]@{}
        if (@(Get-ChildItem "$work/build/*.deb").Count -ne $names.Count) {throw 'Unexpected build artifacts'}
        foreach ($name in $names) {
            $version=if ($name -eq 'prismos-kernel-payload') {"7.4.0-4"} elseif ($name -eq 'prismos-native-transition' -or $name -like 'prismos-flow3-*') {"1.0+r$build"} else {
                (Get-Content "packages/$($sources[$name])/debian/changelog" -First 1).Split([char[]]'()')[1]
            }
            $deb=@(Get-ChildItem "$work/build/$($name)_$($version)_*.deb")
            if ($deb.Count -ne 1) {throw "Expected one package for $name $version"}
            $file="$linux/build/$($deb[0].Name)"
            if ((Invoke-Builder dpkg-deb -f $file Package) -ne $name -or
                (Invoke-Builder dpkg-deb -f $file Version) -ne $version) {throw "Incorrect package metadata for $name"}
            if ($name -eq 'prismos-native-transition') {
                Invoke-Builder bash /src/build/prism-next/native/release/verify-envelope.sh $file
            }
            $required = switch ($name) {
                'prismos-settings' { 'bin/prismos-settings'; 'bin/prismos-auto-theme' }
                'prismos-welcome' { 'bin/prismos-welcome' }
                'prismos-shell' { 'share/plasma/wallpapers/org.kde.image/contents/ui/main.qml'; 'lib/qt6/plugins/plasma/applets/org.kde.plasma.weather.so' }
            }
            foreach ($entry in $required) {
                Invoke-Builder bash -o pipefail -ec "dpkg-deb --fsys-tarfile $file | tar -tf - | grep -Fx ./opt/prism68/$entry"
            }
            $versions[$name]=$version
            foreach ($old in $current | Where-Object Name -eq $name) {
                if ($Flow3 -and $name -eq 'prismos-kernel-payload' -and $version -eq $old.Version) {
                    Assert-Digest $deb[0].FullName $old.Hash
                } else {
                    Invoke-Builder dpkg --compare-versions $version gt $old.Version
                }
            }
            Copy-Item $deb[0].FullName $pool
        }
        if ($ReferenceStatus -notmatch '^/work/[a-zA-Z0-9/_-]+/var/lib/dpkg/status$') {throw 'Specify a staged RC package database with -ReferenceStatus'}
        Invoke-Builder test -s $ReferenceStatus
        $pattern=if ($Flow3) {'prismos-base_*.deb'} else {'*.deb'}
        Invoke-Builder bash -ec "apt-get -s --no-remove -o Dir::State::status=$ReferenceStatus -o Dir::State::lists=/tmp/prism-empty-lists install $linux/build/$pattern"
        if ($Flow3) {
            Invoke-Builder bash -o pipefail -ec "cd $linux/build; dpkg-deb --fsys-tarfile prismos-base_*.deb | tar -xOf - ./usr/share/prismos/flow3/hashes | sha256sum -c -"
        }
        @{build=$build;packages=$versions} | ConvertTo-Json | Set-Content "$work/installed.json"
    }
    foreach ($pkg in $source) {
        Copy-Item "$archive/$($pkg.Path)" $pool
        Assert-Digest "$stage/$($pkg.Path)" $pkg.Hash
    }
    Invoke-Builder bash /src/tools/prism-index.sh "$linux/$dist" $dist
    Get-FileHash "$release/Release" | Format-List
    return
}
if ($ApprovedRelease -notmatch '^[a-f0-9]{64}$') {throw 'Supply the reviewed SHA256 with -ApprovedRelease'}
Assert-Digest "$release/Release" $ApprovedRelease
$files='main/binary-amd64/Packages','main/binary-amd64/Packages.gz','Release.gpg','Release','InRelease'
foreach ($file in $files[0..1]) {
    $hash=(Get-FileHash "$release/$file").Hash.ToLower()
    if (!(Select-String -Path "$release/Release" -Pattern "^ $hash\s+\d+ $([regex]::Escape($file))$")) {throw "Invalid $file"}
}
$blocks=(Get-Content "$release/main/binary-amd64/Packages" -Raw).Trim() -split '\r?\n\r?\n'
if ($dist -eq 'stable') {
    $beta=@(Read-Approved beta)
    if ($blocks.Count -ne $beta.Count) {throw 'Beta changed since staging'}
    foreach ($pkg in $beta) {
        $matchesInStage=@($blocks | Where-Object {
            $_.Contains("Filename: $($pkg.Path)`n") -and $_.Contains("SHA256: $($pkg.Hash)")
        })
        if ($matchesInStage.Count -ne 1) {throw "Not the approved Beta artifact $($pkg.Name)"}
    }
} else {
    $base=@($blocks | Where-Object {$_ -match '(?m)^Package: prismos-base$'})
    if ($base.Count -ne 1 -or $base[0] -notmatch "(?m)^Version: .+\+r$build`$") {throw 'Build mismatch'}
    if ($NativePayload) {
        $envelope="prismos-native-transition_1.0+r${build}_amd64.deb"
        if (@($blocks | Where-Object {$_.Contains("Filename: pool/main/$envelope`n")}).Count -ne 1) {throw 'Missing migration package'}
        Invoke-Builder bash /src/build/prism-next/native/release/verify-envelope.sh "$linux/beta/pool/main/$envelope"
    }
    Invoke-Builder bash -o pipefail -ec "dpkg-deb --fsys-tarfile $linux/beta/pool/main/prismos-base_*.deb | tar -xOf - ./usr/share/prismos/notes.json | cmp - /src/packages/prismos-base/files/notes.json"
}
foreach ($block in $blocks) {
    if ($block -notmatch '(?m)^Filename: (pool/main/[a-z0-9.-]+_[a-zA-Z0-9.+~:-]+_(?:amd64|all)\.deb)$') {throw 'Unsafe filename'}
    $path=$Matches[1]
    if ($block -notmatch '(?m)^SHA256: ([0-9a-f]{64})$') {throw 'Missing digest'}
    $digest=$Matches[1]
    Assert-Digest "$stage/$path" $digest
    if (Test-Path "$archive/$path") {Assert-Digest "$archive/$path" $digest}
    elseif ($dist -eq 'stable') {throw 'Missing tested Beta file'}
    else {Copy-Verified "$stage/$path" "$archive/$path"}
}
$user=(Get-Content "$sign/wsl-user.txt" -Raw).Trim()
if ($user -notmatch '^[a-z_][a-z0-9_-]*$') {throw 'Invalid signing account'}
$keyHome="/home/$user/.local/share/prism-archive"
$key='ECF364105A172B4B9725D1257855FB3910C4CA75'
Copy-Item "$sign/prism-archive.asc" "$release/key.asc"
Assert-Digest "$release/key.asc" '7A837BC4443A313222CE1961517EB3F9CDB87F332F87E020225E4D2C987613F8'
Push-Location $release
try {
    $pw=[Net.NetworkCredential]::new('',(Import-Clixml "$sign/unlock.xml")).Password
    foreach ($pair in 'Release.gpg --detach-sign','InRelease --clearsign') {
        $file,$mode=$pair.Split(' ')
        $pw | wsl.exe -d Debian -u $user -e bash -o pipefail -c "tr -d '[:space:]' | gpg --homedir $keyHome --batch --yes --pinentry-mode loopback --passphrase-fd 0 --local-user $key --digest-algo SHA256 --armor -o $file $mode Release"
    }
    wsl.exe -d Debian -u $user -e sqv --keyring key.asc Release.gpg Release
    $check="checked-$([guid]::NewGuid())"
    wsl.exe -d Debian -u $user -e sqv --keyring key.asc --cleartext --output $check InRelease
    if ((Get-Content $check -Raw).TrimEnd() -cne (Get-Content Release -Raw).TrimEnd()) {throw 'Invalid signed content'}
    Assert-Digest Release $ApprovedRelease
} finally {
    $pw=$null
    Pop-Location
    wsl.exe -d Debian -u $user -e gpgconf --homedir $keyHome --kill gpg-agent
}
$backup="$work/previous-$dist-$([guid]::NewGuid())"
New-Item -ItemType Directory "$backup/main/binary-amd64" -Force | Out-Null
foreach ($file in $files) { Copy-Item "$dists/$dist/$file" "$backup/$file" }
Copy-Item "$sign/prismos-$dist.approved","$sign/prism-renew.ps1" $backup
$oldHash=(Get-FileHash "$backup/prismos-$dist.approved").Hash
$renew=Get-Content "$backup/prism-renew.ps1" -Raw
$renew.Replace("$dist = '$oldHash'","$dist = '$($ApprovedRelease.ToUpper())'") | Set-Content "$work/$dist-renew.ps1" -NoNewline
if ($dist -eq 'beta' -and !$DeferFeed) { & "$root/tools/prism-release.ps1" -Publish -WebRoot $web }
try {
    foreach ($file in $files) {Copy-Verified "$release/$file" "$dists/$dist/$file"}
    Copy-Verified "$release/Release" "$sign/prismos-$dist.approved"
    Copy-Verified "$work/$dist-renew.ps1" "$sign/prism-renew.ps1"
    # The scheduled renewal job traverses both suites. Keep this publish Beta-only.
    if ($dist -eq 'beta') {
        $null=Read-Approved beta
    } else {
        # The renewal script changes its working directory to the signing folder.
        Push-Location
        try { & "$sign/prism-renew.ps1" } finally { Pop-Location }
    }
} catch {
    foreach ($file in $files) {Copy-Verified "$backup/$file" "$dists/$dist/$file"}
    foreach ($file in "prismos-$dist.approved","prism-renew.ps1") {Copy-Verified "$backup/$file" "$sign/$file"}
    throw
}
Write-Host "Published $dist build $build. Backup in $backup"
