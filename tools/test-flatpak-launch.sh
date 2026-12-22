#!/bin/bash
# Run with dbus-run-session in a disposable test account on Prism OS.
set -euo pipefail
test "$(uname -m)" = x86_64
# Use an isolated user installation and a local repository. Nothing is fetched.
test "$(id -u)" != 0
work=$(mktemp -d)
export HOME=$work
trap 'cd /; rm -rf -- "${work:?}"' EXIT
cd "$HOME"
export XDG_DATA_HOME=$HOME/data XDG_CACHE_HOME=$HOME/cache XDG_CONFIG_HOME=$HOME/config FLATPAK_USER_DIR=$HOME/data/flatpak
mkdir -p runtime/files runtime/export extra/export extra/usr app/usr
mkdir -p runtime/usr/{bin,lib,lib64,etc,share} app/files/{bin,extensions} app/export extra/files/{foo,bar}
cp /usr/bin/busybox runtime/usr/bin/
ln -s busybox runtime/usr/bin/sh
cp -L /lib/x86_64-linux-gnu/{libc,libresolv}.so.* runtime/usr/lib/
cp -L /lib64/ld-linux-x86-64.so.2 runtime/usr/lib64/
cat >runtime/metadata <<EOF
[Runtime]
name=org.prismos.TestRuntime
EOF
cat >app/metadata <<EOF
[Application]
name=org.prismos.TestLaunch
runtime=org.prismos.TestRuntime/x86_64/test
sdk=org.prismos.TestRuntime/x86_64/test
command=probe

[Extension org.prismos.TestLaunch.Addon]
directory=extensions
subdirectories=true
merge-dirs=assets;
version=test
EOF
cat >extra/metadata <<EOF
[Runtime]
name=org.prismos.TestLaunch.Addon.one
[ExtensionOf]
ref=app/org.prismos.TestLaunch/x86_64/test
EOF
ln -s foo/../bar extra/files/assets
echo TEST >extra/files/bar/check
printf '#!/bin/sh\ntest -e /app/extensions/assets/check && echo PASSED\n' >app/files/bin/probe;chmod +x app/files/bin/probe
flatpak build-export --runtime repo runtime test
flatpak build-export --runtime --files=files repo extra test
flatpak build-export repo app test
flatpak --user remote-add --no-gpg-verify test "$PWD/repo"
flatpak --user install -y --noninteractive test org.prismos.TestRuntime org.prismos.TestLaunch org.prismos.TestLaunch.Addon.one
touch race-a
(mv -f race-a race-b && while mv -f race-b race-a && mv -f race-a race-b; do :; done) &
racer=$!
trap 'kill "$racer" 2>/dev/null || :; wait "$racer" 2>/dev/null || :; cd /; rm -rf -- "${work:?}"' EXIT
for i in {1..15}; do
    timeout 15 flatpak --user run org.prismos.TestLaunch | grep -Fx PASSED
done
