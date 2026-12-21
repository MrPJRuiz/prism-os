# Builds the Prism OS ISO into .\out using the builder container.
# Requires Docker Desktop with the WSL 2 backend.
# .\build-iso.ps1 --incremental reuses the last build (see build\incremental.sh).
# --release prepares the numbered notes before the build. Only --publish-notes
# also sends the reviewed history to the website after a successful build.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$publishNotes = $args -contains '--publish-notes'
$release = $args -contains '--release'
if ($publishNotes -and !$release) { throw '--publish-notes requires --release' }
$buildArgs = @($args | Where-Object { $_ -notin '--release','--publish-notes' })
if ($release) {
    $last = git log -1 --format=%H -- packages/prismos-base/files/notes.json
    if (!$last) { throw 'Release builds require Git history.' }
    if ($last -ne (git rev-parse HEAD)) {
        if ($publishNotes) { throw 'Prepare and review the new notes before publishing.' }
        & "$PSScriptRoot/tools/prism-release.ps1" -Prepare
    } else {
        & "$PSScriptRoot/tools/prism-release.ps1"
    }
}

docker build -t prismos-builder build
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# out may be a junction to another drive (ISOs are 2-3 GB each). Docker cannot
# follow junctions in bind mounts, so mount the real folder.
$out = Join-Path $PSScriptRoot 'out'
if (-not (Test-Path $out)) { New-Item -ItemType Directory $out | Out-Null }
$outItem = Get-Item $out
if ($outItem.LinkType -eq 'Junction') { $out = $outItem.Target | Select-Object -First 1 }

docker run --rm --privileged `
    -v "${PSScriptRoot}:/src:ro" `
    -v "${out}:/out" `
    -v prismos-work:/work `
    -v prismos-cache:/cache `
    prismos-builder bash /src/build/build.sh @buildArgs
$result = $LASTEXITCODE
if ($result -eq 0 -and $publishNotes) {
    & "$PSScriptRoot/tools/prism-release.ps1" -Publish
}
exit $result
