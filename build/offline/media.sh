#!/bin/bash
# Prepare one image per channel from a complete staged standard root (already tested
# and with the current native packages) and the extracted hybrid ISO tree.
set -euo pipefail
cd "${1:?working directory}"
edition=${2:?standard}
rev=${3:?release id}
[[ $rev =~ ^[a-f0-9]{8}$ && $edition == standard ]]
dir=$PWD/$edition
suite=${5:-stable}
[[ $suite == stable || $suite == beta ]]
grep -Fxq "Suites: $suite" root/etc/apt/sources.list.d/prismos.sources
name="prism-os-1.0-refraction-rc6-$suite-$rev-amd64.iso"
case ${4:?prepare or pack} in
prepare)
    native=false
    if [[ $suite == beta && ! -e root/opt/prism68 ]]; then
        native=true
        lab=/src/build/prism-next/native
        chroot root dpkg-query -W -f='${db:Status-Status} ${Package} ${Version} ${Architecture}\n' |
            grep '^installed ' | LC_ALL=C sort | diff -u "$lab/release/image.lock" -
        chroot root python3 - --native </src/tools/check-plasma63-retirement.py
        chroot root bash -e <"$lab/refresh/runtime-check.sh"
        python3 "$lab/check-qt6.py" root
        test -x root/usr/bin/prismos-taskmanager
        test -x root/usr/bin/prismos-screenshot
        test ! -e root/usr/bin/spectacle
        test ! -e root/usr/bin/plasma-systemmonitor
        chroot root dpkg-query -W -f='${Version}' mokutil | grep -Fxq '0.7.3-1~prism1'
    else
    {
        chroot root dpkg-query -W -f='${Version}' mokutil | grep -Fxq '0.7.3-1~prism1'
        expected=$(awk '/^Version: / {print $2;exit}' /src/build/prism-next/package.sh)
        [[ $(chroot root dpkg-query -W -f='${Version}' prism-plasma68) == "$expected" ]]
        if [[ $suite == beta ]]; then
            [[ $(chroot root dpkg-query -W -f='${Version}' ocean-sound-theme) == 6.8.4-1+prism1 ]]
            for app in spectacle plasma-systemmonitor; do
                test ! -e "root/usr/bin/$app"
            done
            for app in usr/bin/prismos-screenshot opt/prism68/bin/prismos-taskmanager; do
                chroot root test -x "/$app"
            done
        fi
        chroot root python3 -c "$(cat /src/build/offline/beta-refresh.py)" check - < /src/build/offline/rc6-system.tsv
    }
    fi
    python3 /src/build/offline/beta-refresh.py pool /src/build/offline/beta-gaming.tsv --pool extra/usr/share/prism-offline/repo
    test ! -e "$dir"
    # Never distribute the builder's identity or test credentials.
    test ! -s root/etc/machine-id
    test ! -e root/var/lib/systemd/random-seed
    test ! -e root/root/.ssh/authorized_keys
    ! compgen -G 'root/etc/ssh/ssh_host_*_key' >/dev/null || exit 1
    grep -Fxq 'BUILD_ID=1.0-rc6' root/usr/lib/os-release || grep -Fxq 'BUILD_ID=1.0-rc6' root/etc/os-release
    test ! -e root/usr/share/prism-offline
    grep -Fxq 'Package: prismos-base' root/var/lib/dpkg/status
    python3 /src/tools/check-prism-namespace.py --image root tree/boot
    prefix=root/opt/prism68
    lib=$prefix/lib
    interpreter=/opt/prism68/lib/ld-linux-x86-64.so.2
    if $native; then
        prefix=root/usr
        lib=$prefix/lib/x86_64-linux-gnu
        interpreter=/lib64/ld-linux-x86-64.so.2
        python3 /src/tools/check-prism-ui.py "$lib/qt6/qml/PrismOS/UI"
    else
        python3 /src/tools/check-prism-ui.py root/{opt/prism68/lib,usr/lib/x86_64-linux-gnu}/qt6/qml/PrismOS/UI
    fi
    # Incremental staging must preserve the Plasma 6.8 changes in shell.patch.
    tasks=$prefix/share/plasma/plasmoids/org.prismos.tasks/contents/ui
    test -s "$lib/qt6/qml/Prism/Tasks/libprismtasks.so"
    grep -qx 'import Prism.Tasks as TaskManagerApplet' "$tasks/main.qml" || {
        echo 'Missing Prism.Tasks shell patch in the staged taskbar' >&2
        exit 1
    }
    grep -q 'createComponent("Prism.Tasks", "SmartLauncherItem")' "$tasks/Task.qml"
    # An explicit ld.so --list bypasses the interpreter used by Start.
    for app in prismos-settings prismos-welcome; do
        exe="$prefix/bin/$app"
        test -x "$exe"
        LC_ALL=C readelf -lW "$exe" | grep -F "[Requesting program interpreter: $interpreter]" || {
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
    printf 'Prism OS 1.0 — Refraction (RC6 · %s · %s) by sysVoid\n' "$rev" "$suite" >"$dir/.disk/info"
    roots=(root)
    if [[ $suite == beta ]]; then
        bash /src/build/iso/beta/stage-kernel.sh root
        cmp root/boot/vmlinuz-7.4-amd64 tree/live/vmlinuz
    else
        graphics=root/usr/share/prism-beta-graphics/linux.deb
        test -s "$graphics"
        test "$(dpkg-deb -f "$graphics" Package)" = prismos-linux74
        test "$(dpkg-deb -f "$graphics" Version)" = 7.4.0-4
    fi
    {
        test -x root/usr/libexec/prismos-installer/graphics
        test -x root/usr/sbin/prism-enroll
        test -x root/usr/bin/sbsign
    }
    {
        base=extra/usr/share/prism-offline
        test -s "$base/repo/InRelease"
        test -f "root/boot/vmlinuz-$(cat "$base/kernel")"
        sqv --keyring root/usr/share/keyrings/prism-archive.asc --cleartext --output "$dir/verified" "$base/repo/InRelease"
        diff -b "$dir/verified" "$base/repo/Release"
        mv "$dir/verified" verified-repo-release
        (cd "$base/repo";awk '/^SHA256:/{getline;print $1"  "$3}' Release|sha256sum -c -)
        # Only cache drivers required during installation. Games and runtimes
        # download on demand. Use a new marker file in the staging copy.
        cp -al root root-standard
        touch root-standard/usr/share/prism-beta-graphics/rc6
        mkdir root-standard/usr/share/prism-offline
        payload=nvidia
        if [[ "$suite" == beta ]]; then
            payload=supported-gpus.json
            bash /src/build/offline/check-prebuilt.sh "$base" root/usr/share/keyrings/prism-archive.asc
            test ! -e "$base/nvidia"
            test -s "$base/repo/nvidia-driver_$(cat "$base/driver-version")-0prism1_amd64.deb"
        fi
        cp -al "$base"/{apt.conf,offline.list,kernel,driver-version,"$payload",repo} root-standard/usr/share/prism-offline/
        roots=(root-standard)
    }
    mksquashfs "${roots[@]}" "$dir/LiveOS/squashfs.img" -no-progress -noappend -processors 8 -comp zstd -Xcompression-level 5 -b 1M \
      -wildcards -e 'proc/*' 'sys/*' 'dev/*' 'run/*' 'tmp/*' 'var/tmp/*' 'var/cache/apt/archives/*.deb'
    (cd "$dir";find LiveOS/squashfs.img live/vmlinuz live/initrd.img .disk/info pool -type f -print0 | LC_ALL=C sort -z |xargs -0 sha256sum >LiveOS/reset.sha256)
    mkdir -p /out/rc6
    cp "$dir/LiveOS/reset.sha256" "/out/rc6/$suite-reset.sha256"
    ;;
pack)
    # A reused ISO tree may still display the previous release in footer.png.
    grep -Fxq "Prism OS 1.0 — Refraction (RC6 · $rev · $suite) by sysVoid" "$dir/.disk/info"
    bash /src/packages/prismos-branding/tools/grub-theme.sh usb "$dir/boot/grub/themes/prismos" \
        /src/branding/logo/prism-os-icon.svg "1.0 — Refraction (RC6)" /src/packages/prismos-live/files/languages
    test -s "$dir/boot/grub/themes/prismos/footer.png"
    cp "/out/rc6/$suite-reset.sha256.sig" "$dir/LiveOS/reset.sha256.sig"
    sqv --keyring root/usr/share/keyrings/prism-archive.asc "$dir/LiveOS/reset.sha256.sig" "$dir/LiveOS/reset.sha256"
    (cd "$dir";sha256sum -c LiveOS/reset.sha256)
    test ! -e "/out/$name"
    # Match make-iso.sh for Rufus direct writes.
    printf '%s\n' 'Prism OS' > "$dir/.miso"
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
