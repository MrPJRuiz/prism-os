#!/bin/bash
# Run in the builder with the signed channel indexes in /out.
set -eu
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
apt=/src/packages/prismos-base/files/apt
gpg --batch --dearmor < "$apt/prism-archive.asc" > "$dir/keyring.gpg"
mkdir -p "$dir/lists/partial" "$dir/empty"
for suite in stable beta; do
    if [[ $suite == stable ]]; then index=/out/InRelease; packages=/out/sysvoid-packages; else index=/out/BetaRelease; packages=/out/beta-packages; fi
    gpgv --status-fd 1 --keyring "$dir/keyring.gpg" "$index" >"$dir/verified"
    grep 'VALIDSIG ECF364105A172B4B9725D1257855FB3910C4CA75 ' "$dir/verified"
    grep -Fx "Origin: Prism OS" "$index"
    grep -Fx "Label: Prism OS" "$index"
    grep -Fx "Suite: $suite" "$index"
    test "$(date -d "$(sed -n 's/^Valid-Until: //p' "$index")" +%s)" -gt "$(date +%s)"
    awk 'length($1)==64 && $3=="main/binary-amd64/Packages" {print $1 "  " file}' file="$packages" "$index" | sha256sum -c -
    sed "s/Suites: stable/Suites: $suite/" "$apt/prismos.sources" > "$dir/test.sources"
    cp "$index" "$dir/lists/updates.sysvoid.com_prism_dists_${suite}_InRelease"
    list="$dir/lists/updates.sysvoid.com_prism_dists_${suite}_main_binary-amd64_Packages"
    cp "$packages" "$list"
    # A synthetic future version tests solver preferences only. Never install it.
    printf '\nPackage: prism-fixture\nVersion: 1+prism1\nArchitecture: amd64\nDescription: test\n\n' >>"$list"
    printf 'Package: prismos-legacy-fixture\nVersion: 9+sysvoid1\nArchitecture: amd64\nDescription: test\n\n' >>"$list"
    sed 's/updates.sysvoid.com/other.invalid/g' "$dir/test.sources" > "$dir/foreign"
    printf '\n' >> "$dir/test.sources"
    cat "$dir/foreign" >> "$dir/test.sources"
    printf 'Package: prism-fixture\nVersion: 99+prism1\nArchitecture: amd64\nDescription: test\n\n' > "$dir/lists/other.invalid_prism_dists_$suite"_main_binary-amd64_Packages
    opts=(-o Dir::Etc::sourcelist="$dir/test.sources" -o Dir::Etc::sourceparts="$dir/empty" -o Dir::Etc::preferences="$apt/prismos.pref" -o Dir::Etc::preferencesparts="$dir/empty" -o Dir::State::lists="$dir/lists" -o Dir::State::status=/dev/null -o Dir::Cache::pkgcache="" -o Dir::Cache::srcpkgcache="")
    apt-cache "${opts[@]}" policy prismos-legacy-fixture prism-fixture | tee "$dir/result"
    grep -F 'Candidate: (none)' "$dir/result"
    grep -F 'Candidate: 1+prism1' "$dir/result"
done
