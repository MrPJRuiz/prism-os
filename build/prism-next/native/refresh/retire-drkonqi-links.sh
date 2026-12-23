#!/bin/bash
# Plasma 6.8 ships these with plasma-core.target. Old enablement at login
# can put a unit both before and after timers.target or default.target.
set -euo pipefail
grep -Fxq 'Suites: beta' /etc/apt/sources.list.d/prismos.sources
[[ $(dpkg-query -W -f='${Version}' drkonqi) == 6.8.4-* ]]
for entry in default.target.wants/drkonqi-{coredump-cleanup.service,sentry-postman.path} \
             timers.target.wants/drkonqi-{coredump-cleanup,sentry-postman}.timer; do
    old=/etc/systemd/user/$entry
    [[ -L $old ]] || continue
    unit=/usr/lib/systemd/user/${entry##*/}
    replacement=/usr/lib/systemd/user/plasma-core.target.wants/${entry##*/}
    if [[ -f $unit && $old -ef $unit && $replacement -ef $unit ]]; then
        unlink "$old"
        echo "Retired $entry"
    else
        echo "Review local override $old" >&2
        exit 1
    fi
done

# systemd implicitly orders paths and timers before their respective
# targets. These two units explicitly start after those targets (directly
# or via default.target). Retain normal shutdown ordering and stop jobs.
for name in drkonqi-sentry-postman.path drkonqi-coredump-cleanup.timer; do
    dir=/etc/systemd/user/$name.d
    mkdir -p "$dir"
    file=$dir/90-prismos-order.conf
    config=$'[Unit]\nDefaultDependencies=no\nBefore=shutdown.target\nConflicts=shutdown.target'
    if [[ -e $file || -L $file ]]; then
        cmp "$file" - <<<"$config"
    else
        install -m 0644 /dev/stdin "$file" <<<"$config"
    fi
done
