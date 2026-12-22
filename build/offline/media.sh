#!/bin/bash
# Prepare each edition from a complete staged standard root (already tested
# and with the current native packages) and the extracted hybrid ISO tree.
set -euo pipefail
cd "${1:?working directory}"
edition=${2:?standard or offline}
rev=${3:?release id}
[[ $rev =~ ^[a-f0-9]{8}$ && $edition =~ ^(standard|offline)$ ]]
dir=$PWD/$edition
suite=${5:-stable}
[[ $suite == stable || $suite == beta ]]
grep -Fxq "Suites: $suite" root/etc/apt/sources.list.d/prismos.sources
prefix=
if [[ $suite == beta ]]; then prefix=beta-; fi
name="prism-os-1.0-refraction-rc5.3-${prefix}$rev-$edition-amd64.iso"
case ${4:?prepare or pack} in
prepare)
    if [[ $suite == beta ]]; then
        chroot root dpkg-query -W -f='${Version}' mokutil | grep -Fxq '0.7.3-1~prism1'
        expected=$(awk '/^Version: / {print $2;exit}' /src/build/prism-next/package.sh)
        [[ $(chroot root dpkg-query -W -f='${Version}' prism-plasma68) == "$expected" ]]
        chroot root python3 -c "$(cat /src/build/offline/beta-refresh.py)" check - < /src/build/offline/beta-system.tsv
        python3 /src/build/offline/beta-refresh.py pool /src/build/offline/beta-gaming.tsv --pool extra/usr/share/prism-offline/repo
    fi
    test ! -e "$dir"
    test ! -e root/usr/share/prism-offline
    grep -Fxq 'Package: prismos-base' root/var/lib/dpkg/status
    python3 /src/tools/check-prism-namespace.py --image root tree/boot
    python3 /src/tools/check-prism-ui.py root/{opt/prism68/lib,usr/lib/x86_64-linux-gnu}/qt6/qml/PrismOS/UI
    # Incremental staging must preserve the Plasma 6.8 changes in shell.patch.
    tasks=root/opt/prism68/share/plasma/plasmoids/org.prismos.tasks/contents/ui
    test -s root/opt/prism68/lib/qt6/qml/Prism/Tasks/libprismtasks.so
    grep -qx 'import Prism.Tasks as TaskManagerApplet' "$tasks/main.qml" || {
        echo 'Missing Prism.Tasks shell patch in the staged taskbar' >&2
        exit 1
    }
    grep -q 'createComponent("Prism.Tasks", "SmartLauncherItem")' "$tasks/Task.qml"
    # An explicit ld.so --list bypasses the interpreter used by Start.
    for app in prismos-settings prismos-welcome; do
        exe="root/opt/prism68/bin/$app"
        test -x "$exe"
        LC_ALL=C readelf -lW "$exe" | grep -F '[Requesting program interpreter: /opt/prism68/lib/ld-linux-x86-64.so.2]' || {
            echo "Incorrect Prism runtime loader for $app" >&2
            exit 1
        }
    done
    # The Wi-Fi chooser must work before Steam or network access is available.
    test -x root/usr/bin/zenity
    test -s root/usr/libexec/prismos/prism_network.py
    test -s root/usr/libexec/prismos/prism_dns.py
    (cd root/usr/share/prism-ssh; sha256sum -c /src/build/prism-next/ssh.sha256)
    mkdir -p "$dir/LiveOS" "$dir/.disk"
    cp -a tree/{pool,live,boot,EFI} "$dir/"
    printf 'Prism OS 1.0 — Refraction (RC5.3 · %s · %s · %s) by sysVoid\n' "$rev" "$suite" "$edition" >"$dir/.disk/info"
    roots=(root)
    graphics=root/usr/share/prism-beta-graphics/linux.deb
    if [[ -f $graphics ]]; then
        [[ $suite == beta ]]
        test "$(dpkg-deb -f "$graphics" Package)" = prismos-linux74
        test "$(dpkg-deb -f "$graphics" Version)" = 7.4.0-2
        test -x root/usr/libexec/prismos-installer/graphics
        test -x root/usr/sbin/prism-enroll
        test -x root/usr/bin/sbsign
    fi
    if [[ $edition == offline || -f $graphics ]]; then
        base=extra/usr/share/prism-offline
        (cd "$base"; python3 -c 'import hashlib,json
pin=json.load(open("/src/packages/prismos-proton/data/pinned.json"))["runtime"]
with open(pin["file"],"rb") as f:
    if hashlib.file_digest(f,"sha256").hexdigest()!=pin["sha256"]:
        raise SystemExit("Incorrect Steam Linux Runtime archive")')
        test -s "$base/repo/InRelease"
        test -f "root/boot/vmlinuz-$(cat "$base/kernel")"
        sqv --keyring root/usr/share/keyrings/prism-archive.asc --cleartext --output "$dir/verified" "$base/repo/InRelease"
        diff -b "$dir/verified" "$base/repo/Release"
        mv "$dir/verified" verified-repo-release
        (cd "$base/repo";awk '/^SHA256:/{getline;print $1"  "$3}' Release|sha256sum -c -)
        # The two editions share the exact same system files.
        cp -al root "root-$edition"
        if [[ $edition == offline ]]; then
            cp -al "$base" root-offline/usr/share/
        else
            # Standard also needs a network-independent graphics installation.
            mkdir root-standard/usr/share/prism-offline
            cp -al "$base"/{apt.conf,offline.list,kernel,driver-version,nvidia,repo} root-standard/usr/share/prism-offline/
        fi
        roots=("root-$edition")
    fi
    mksquashfs "${roots[@]}" "$dir/LiveOS/squashfs.img" -no-progress -noappend -processors 8 -comp zstd -Xcompression-level 5 -b 1M \
      -wildcards -e 'proc/*' 'sys/*' 'dev/*' 'run/*' 'tmp/*'
    (cd "$dir";find LiveOS/squashfs.img live/vmlinuz live/initrd.img .disk/info pool -type f -print0 | LC_ALL=C sort -z |xargs -0 sha256sum >LiveOS/reset.sha256)
    cp "$dir/LiveOS/reset.sha256" "/out/${prefix}$edition-reset.sha256"
    ;;
pack)
    # A reused ISO tree may still display the previous release in footer.png.
    grep -Fxq "Prism OS 1.0 — Refraction (RC5.3 · $rev · $suite · $edition) by sysVoid" "$dir/.disk/info"
    bash /src/packages/prismos-branding/tools/grub-theme.sh usb "$dir/boot/grub/themes/prismos" \
        /src/branding/logo/prism-os-icon.svg "1.0 — Refraction (RC5.3)" /src/packages/prismos-live/files/languages
    test -s "$dir/boot/grub/themes/prismos/footer.png"
    cp "/out/${prefix}$edition-reset.sha256.sig" "$dir/LiveOS/reset.sha256.sig"
    sqv --keyring root/usr/share/keyrings/prism-archive.asc "$dir/LiveOS/reset.sha256.sig" "$dir/LiveOS/reset.sha256"
    (cd "$dir";sha256sum -c LiveOS/reset.sha256)
    test ! -e "/out/$name"
    xorriso -as mkisofs -o "$name" -V PRISMOS -iso-level 3 -r -J -partition_offset 16 \
        -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table \
        --grub2-boot-info --grub2-mbr /work/boottools/usr/lib/grub/i386-pc/boot_hybrid.img \
        -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot \
        -append_partition 2 0xef "$dir/boot/grub/efi.img" -appended_part_as_gpt "$dir"
    implantisomd5 --force "$name"
    checkisomd5 "$name" </dev/null
    sha256sum "$name" >"/out/$name.sha256"
    cp "$name" "/out/$name"
    (cd /out;sha256sum -c "$name.sha256")
    ;;
*) exit 2 ;;
esac
