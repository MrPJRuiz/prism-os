#!/bin/bash
# Refresh the verified RC6 native and legacy sets using the native login SDK output.
# Run in a new directory in the release builder.
set -euo pipefail
here=$(dirname "$(realpath "$0")")
prev=/rc1700/packages
root=/rc1700/root
bin=${PRISM_LOGIN_BIN:-/out/wallet-bin}
src=/src/packages
ln -s "$prev/old" old
for kind in native full; do
    (cd "$prev/$kind/pkg/usr/share/prismos-flow3"; sha256sum --quiet -c SHA256SUMS)
    mkdir -p "$kind/debs"
    cp -al "$prev/$kind/debs/." "$kind/debs/"
done
for pkg in prismos-{settings,setup,proton,shell,store,system-dialogs,installs,branding,startup,recovery} plasma-workspace; do
    files=(full/debs/"${pkg}_"*.deb)
    work=$(mktemp -d)
    if [[ $pkg == prismos-system-dialogs ]]; then
        mkdir -p "$work/DEBIAN"
        info=$root/var/lib/dpkg/info
        chroot "$root" dpkg-query -s "$pkg" | sed -E '/^(Status|Conffiles|Config-Version|Triggers-Pending|Triggers-Awaited):/{:a;N;/\n /ba;s/.*\n//;}' > "$work/DEBIAN/control"
        while read -r path; do
            [[ -d $root$path && ! -L $root$path ]] && continue
            [[ -e $root$path || -L $root$path ]] || continue
            mkdir -p "$work$(dirname "$path")"
            cp -a "$root$path" "$work$path"
        done < "$info/$pkg.list"
        for name in postinst postrm preinst prerm conffiles; do cp -a "$info/$pkg.$name" "$work/DEBIAN/$name"; done
        file=${pkg}_amd64.deb
    else
        file=${files[0]##*/}
        dpkg-deb -R "${files[0]}" "$work"
    fi
    helpers=$work/usr/libexec/prismos
    case $pkg in
        prismos-settings)
            install -m755 "$bin/prismos-settings" "$work/usr/bin/"
            install -m755 "$src"/prismos-settings/data/{driver-check,settings-wifi-driver,graphics-driver-trial,settings-graphics-driver} "$helpers/"
            install -Dm644 "$bin/broadcom-sta-dkms.deb" "$work/usr/share/prism-offline/broadcom-sta-dkms.deb"
            install -Dm644 /src/build/iso/beta/broadcom-sta.conf "$work/etc/dkms/broadcom-sta.conf"
            echo /etc/dkms/broadcom-sta.conf >> "$work/DEBIAN/conffiles"
            ;;
        prismos-setup)
            install -m755 "$bin/prismos-setup-wallet" "$src"/prismos-setup/data/{prismos-wallet-login,prismos-setup-session} "$helpers/"
            install -m644 "$src/prismos-setup/data/prismos-setup-wallet.service" "$work/usr/lib/systemd/user/"
            ;;
        prismos-proton)
            install -Dm755 "$src/prismos-proton/data/prism-after-desktop" "$helpers/prism-after-desktop"
            for step in eac steam; do
                install -Dm644 "$src/prismos-proton/debian/prismos-proton.prism-first-$step.service" "$work/usr/lib/systemd/system/prism-first-$step.service"
            done
            install -Dm644 "$src/prismos-proton/debian/prismos-proton.prism-first-proton.user.service" "$work/usr/lib/systemd/user/prism-first-proton.service"
            install -Dm644 "$src/prismos-proton/data/prism-gaming-progress.service" "$work/usr/lib/systemd/user/prism-gaming-progress.service"
            ;;
        prismos-shell) install -Dm755 "$bin/prismos_lidtouchpad.so" "$work/usr/lib/x86_64-linux-gnu/qt6/plugins/kwin/plugins/prismos_lidtouchpad.so" ;;
        prismos-store|plasma-workspace)
            name=$pkg
            if [[ $pkg == plasma-workspace ]]; then name=plasma-shutdown; fi
            install -m755 "$bin/$name" "$work/usr/bin/" ;;
        prismos-system-dialogs) install -m755 "$bin/prismos-dialogs" "$helpers/" ;;
        prismos-branding|prismos-startup|prismos-recovery)
            sed -i -E 's@dracut --(force --regenerate-all|regenerate-all --force) >/dev/null 2>\&1@/usr/libexec/prismos/rebuild-startup all@g;s@dracut --force >/dev/null 2>\&1@/usr/libexec/prismos/rebuild-startup@g' "$work/DEBIAN/postinst"
            grep -q rebuild-startup "$work/DEBIAN/postinst" ;;
    esac
    sed -i -E '/^Version:/ {s/\+flow3\+r1700$//;s/$/+flow3+r1701/;}' "$work/DEBIAN/control"
    (cd "$work"; find usr -type f -print0 | sort -z | xargs -0 md5sum >DEBIAN/md5sums)
    dpkg-deb --root-owner-group -Zzstd -z6 -b "$work" "$file"
    for kind in native full; do ln -f "$file" "$kind/debs/$file"; done
    rm -rf -- "$work"
done
bash "$here/bundle.sh"
bash "$here/base.sh"
cp pool/*.deb /out/beta-1701/build/
