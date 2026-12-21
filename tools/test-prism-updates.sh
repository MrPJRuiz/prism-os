#!/bin/bash
# Run in the Debian builder. Optionally pass an archive directory containing dists/.
set -euo pipefail
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
apt=/src/packages/prismos-base/files/apt
repo=$(awk '/^URIs: /{print $2}' "$apt/prismos.sources")
[[ $repo == https://updates.sysvoid.com/prism/prismos ]]
prefix=${repo#https://}
prefix=${prefix//\//_}
fetch() {
    if [[ -n $archive ]]; then
        cp "$archive/$1" "$2"
    else
        python3 -I -c 'import sys, urllib.request, shutil
request = urllib.request.Request(sys.argv[1], headers={"User-Agent": "PrismOS-UpdateTest/1.0"})
with urllib.request.urlopen(request, timeout=60) as stream, open(sys.argv[2], "wb") as out:
    shutil.copyfileobj(stream, out)' "$repo/$1" "$2"
    fi
}
archive=${1:-}
gpg --batch --dearmor < "$apt/prism-archive.asc" > "$dir/keyring.gpg"
mkdir -p "$dir/lists/partial" "$dir/empty"
for suite in stable beta; do
    index="$dir/$suite.InRelease"
    packages="$dir/$suite.Packages"
    fetch "dists/$suite/InRelease" "$index"
    fetch "dists/$suite/main/binary-amd64/Packages" "$packages"
    gpgv --status-fd 1 --keyring "$dir/keyring.gpg" "$index" >"$dir/verified"
    grep 'VALIDSIG ECF364105A172B4B9725D1257855FB3910C4CA75 ' "$dir/verified"
    grep -Fx "Origin: Prism OS" "$index"
    grep -Fx "Label: Prism OS" "$index"
    grep -Fx "Suite: $suite" "$index"
    test "$(date -d "$(sed -n 's/^Valid-Until: //p' "$index")" +%s)" -gt "$(date +%s)"
    awk 'length($1)==64 && $3=="main/binary-amd64/Packages" {print $1 "  " file}' file="$packages" "$index" | sha256sum -c -
    sed "s/Suites: stable/Suites: $suite/" "$apt/prismos.sources" > "$dir/test.sources"
    grep -Fx 'Package: prismos-base' "$packages"
    cp "$index" "$dir/lists/${prefix}_dists_${suite}_InRelease"
    list="$dir/lists/${prefix}_dists_${suite}_main_binary-amd64_Packages"
    cp "$packages" "$list"
    # A synthetic future version tests solver preferences only. Never install it.
    printf '\nPackage: prism-fixture\nVersion: 1+prism1\nArchitecture: amd64\nDescription: test\n\n' >>"$list"
    printf 'Package: prismos-legacy-fixture\nVersion: 9+sysvoid1\nArchitecture: amd64\nDescription: test\n\n' >>"$list"
    sed 's/updates.sysvoid.com/other.invalid/g' "$dir/test.sources" > "$dir/foreign"
    printf '\n' >> "$dir/test.sources"
    cat "$dir/foreign" >> "$dir/test.sources"
    printf 'Package: prism-fixture\nVersion: 99+prism1\nArchitecture: amd64\nDescription: test\n\n' > "$dir/lists/${prefix/updates.sysvoid.com/other.invalid}_dists_${suite}_main_binary-amd64_Packages"
    opts=(-o Dir::Etc::sourcelist="$dir/test.sources" -o Dir::Etc::sourceparts="$dir/empty" -o Dir::Etc::preferences="$apt/prismos.pref" -o Dir::Etc::preferencesparts="$dir/empty" -o Dir::State::lists="$dir/lists" -o Dir::State::status=/dev/null -o Dir::Cache::pkgcache="" -o Dir::Cache::srcpkgcache="")
    apt-cache "${opts[@]}" policy prismos-legacy-fixture prism-fixture prismos-base | tee "$dir/result"
    version=$(awk '/^Package: /{base=($2=="prismos-base")} base && /^Version: /{print $2; exit}' "$packages")
    test -n "$version"
    grep -F "500 $repo $suite/main" "$dir/result"
    grep -F "Candidate: $version" "$dir/result"
    grep -F "$version 990" "$dir/result"
    grep -F 'Candidate: (none)' "$dir/result"
    grep -F 'Candidate: 1+prism1' "$dir/result"
done
