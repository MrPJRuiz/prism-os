#!/bin/bash
# Debian creates tss during package installation. The TPM rules copied by
# dracut run before the real root's account database becomes available.
check() {
    getent passwd tss >/dev/null && getent group tss >/dev/null
}

depends() {
    echo systemd-sysusers
}

install() {
    local uid gid
    uid=$(id -u tss) || return 1
    gid=$(getent group tss | cut -d: -f3)
    [[ $uid =~ ^[1-9][0-9]*$ && $gid =~ ^[1-9][0-9]*$ ]] || return 1
    systemd-sysusers --root="$initdir" - <<EOF
g tss $gid
u tss $uid:$gid "TPM software stack" /var/lib/tpm /usr/sbin/nologin
EOF
}
